wave16b_biv_modules <- function() {
  env <- new.env(parent = parent.frame())
  utils_path <- testthat::test_path('..', '..', 'inst', 'sim', 'R', 'sim_utils.R')
  if (!file.exists(utils_path)) {
    utils_path <- system.file('sim', 'R', 'sim_utils.R', package = 'drmTMB', mustWork = TRUE)
  }
  source(file.path(dirname(utils_path), 'sim_registry.R'), local = env)
  source(utils_path, local = env)
  if (!exists('phase18_with_seed', envir = env, inherits = FALSE) &&
      exists('phase18_with_seed', envir = env, mode = 'function', inherits = TRUE)) {
    seeded <- get('phase18_with_seed', envir = env, mode = 'function', inherits = TRUE)
    environment(seeded) <- env
    env$phase18_with_seed <- seeded
  }
  files <- c(
    'dgp/sim_dgp_biv_gaussian_q2_scale_slope.R',
    'fit/sim_summarise_biv_gaussian_q2_scale_slope.R',
    'dgp/sim_dgp_biv_gaussian_q4_location.R',
    'fit/sim_summarise_biv_gaussian_q4_location.R'
  )
  for (file in files) {
    path <- testthat::test_path('..', '..', 'inst', 'sim', file)
    if (!file.exists(path)) {
      path <- system.file('sim', file, package = 'drmTMB', mustWork = TRUE)
    }
    source(path, local = env)
  }
  env
}

wave16b_biv_cases <- function(env) {
  list(
    q2 = list(
      conditions = env$phase18_biv_gaussian_q2_scale_slope_conditions,
      dgp = env$phase18_dgp_biv_gaussian_q2_scale_slope,
      summarise = env$phase18_summarise_biv_gaussian_q2_scale_slope_fit,
      se = env$phase18_biv_gaussian_q2_scale_slope_std_error,
      surface = 'biv_gaussian_q2_scale_slope', size = 12L,
      sd = 'sd_sigma', cor = 'cor_sigma',
      sd_slot = 'sigma', cor_slot = 'sigma',
      blocks = c('beta_mu1', 'beta_mu2', 'beta_sigma1', 'beta_sigma2',
                 'sd_sigma', 'cor_sigma', 'residual_rho')
    ),
    q4 = list(
      conditions = env$phase18_biv_gaussian_q4_location_conditions,
      dgp = env$phase18_dgp_biv_gaussian_q4_location,
      summarise = env$phase18_summarise_biv_gaussian_q4_location_fit,
      se = env$phase18_biv_gaussian_q4_location_std_error,
      surface = 'biv_gaussian_q4_location', size = 17L,
      sd = 'sd_mu', cor = 'cor_mu',
      sd_slot = 'mu', cor_slot = 're_cov',
      blocks = c('beta_mu1', 'beta_mu2', 'sigma', 'sd_mu', 'cor_mu', 'residual_rho')
    )
  )
}

wave16b_biv_schema <- c(
  'surface', 'cell_id', 'replicate', 'parameter', 'parameter_class',
  'truth', 'estimate', 'std.error', 'error', 'converged', 'pdHess',
  'nobs', 'elapsed', 'warning_count', 'warnings'
)

wave16b_biv_parameter <- function(case, truth) {
  fixed <- c('mu1:(Intercept)', 'mu1:x', 'mu2:(Intercept)', 'mu2:x')
  if (case$size == 12L) {
    c(fixed, 'sigma1:(Intercept)', 'sigma1:x', 'sigma2:(Intercept)', 'sigma2:x',
      paste0('sd:sigma:', names(truth$sd_sigma)),
      paste0('cor:sigma:', names(truth$cor_sigma)), 'rho12')
  } else {
    c(fixed, 'sigma1', 'sigma2', paste0('sd:mu:', names(truth$sd_mu)),
      paste0('cor:re_cov:', names(truth$cor_mu)), 'rho12')
  }
}

wave16b_biv_mock <- function(case, truth) {
  parameter <- wave16b_biv_parameter(case, truth)
  # Keep nobs.lm lightweight and supply the named parameter blocks expected
  # by coef.drmTMB, with scale slopes only for the q2 fit.
  fixed <- c('(Intercept)' = 0.25, x = -0.125)
  scale <- if (case$size == 12L) fixed else fixed['(Intercept)']
  structure(list(
    coefficients = list(
      mu1 = fixed, mu2 = fixed, sigma1 = scale, sigma2 = scale,
      rho12 = c('(Intercept)' = atanh(0.15))
    ),
    residuals = rep(0, 6L),
    sdpars = stats::setNames(list(truth[[case$sd]] + 0.01), case$sd_slot),
    corpars = stats::setNames(list(truth[[case$cor]] - 0.01), case$cor_slot),
    rho = 0.15, opt = list(convergence = 0L), sdr = list(pdHess = TRUE),
    mock_summary = list(coefficients = data.frame(
      std_error = seq_along(parameter) / 100, row.names = parameter
    ))
  ), class = c('lm', 'drmTMB'))
}

wave16b_biv_mock_methods <- function(env) {
  env$rho12 <- function(fit) {
    if (isTRUE(fit$rho_error)) stop('rho extraction failed')
    fit$rho
  }
  env$summary <- function(object, ...) {
    if (isTRUE(object$summary_error)) stop('summary extraction failed')
    object$mock_summary
  }
  invisible(env)
}

wave16b_biv_expect_failed <- function(out, case, truth) {
  expect_s3_class(out, 'data.frame')
  expect_named(out, wave16b_biv_schema)
  expect_identical(nrow(out), case$size)
  expect_identical(out$parameter, wave16b_biv_parameter(case, truth))
  expect_equal(out$truth, unname(do.call(c, unname(truth[case$blocks]))))
  expect_identical(out$estimate, rep(NA_real_, case$size))
  expect_identical(out$error, rep(NA_real_, case$size))
  expect_identical(out$std.error, rep(NA_real_, case$size))
  expect_identical(out$converged, rep(FALSE, case$size))
  expect_identical(out$pdHess, rep(FALSE, case$size))
  expect_true(all(is.na(out$nobs)))
}

test_that('wave16b condition grids preserve defaults, order and compatible recycling', {
  env <- wave16b_biv_modules()
  for (case in wave16b_biv_cases(env)) {
    builder <- case$conditions
    defaults <- builder()
    expect_identical(nrow(defaults), 1L)
    expect_named(defaults, names(formals(builder)))
    expect_type(defaults$n_id, 'integer')
    expect_type(defaults$n_each, 'integer')
    expect_true(all(vapply(defaults, function(x) all(is.finite(x)), logical(1L))))
    grid <- builder(n_id = c(2, 3), n_each = c(2L, 4L),
                    sigma1 = c(0.2, 0.4), residual_rho = c(-0.9, 0, 0.5, 0.9))
    expect_identical(grid$n_id, c(2L, 3L, 2L, 3L))
    expect_identical(grid$n_each, c(2L, 2L, 4L, 4L))
    expect_equal(grid$sigma1, c(0.2, 0.4, 0.2, 0.4))
    expect_equal(grid$residual_rho, c(-0.9, 0, 0.5, 0.9))
    expect_error(builder(n_id = 2:3, sigma1 = 1:3), 'sigma1')
    expect_error(builder(n_id = 2:3, sigma1 = c(0.2, Inf)), 'sigma1')
  }
})

test_that('wave16b every condition field rejects malformed numeric inputs', {
  env <- wave16b_biv_modules()
  invalid <- list(NULL, numeric(), '1', TRUE, NA_real_, NaN, Inf, -Inf, matrix(1))
  for (case in wave16b_biv_cases(env)) {
    builder <- case$conditions
    fields <- names(formals(builder))
    for (field in fields) {
      for (bad in invalid) {
        expect_error(do.call(builder, stats::setNames(list(bad), field)), field)
      }
    }
    for (field in c('n_id', 'n_each')) {
      for (bad in list(-2L, 0, 1L, 2.3, 2^31, c(2, 1), c(2, NA_real_))) {
        expect_error(do.call(builder, stats::setNames(list(bad), field)), field)
      }
    }
    for (field in grep('^sd_|^sigma[12]$', fields, value = TRUE)) {
      for (bad in c(-1, 0)) {
        expect_error(do.call(builder, stats::setNames(list(bad), field)), field)
      }
    }
    for (field in grep('^cor_|^residual_rho$', fields, value = TRUE)) {
      for (bad in c(-1.1, -1, 1, 1.1)) {
        expect_error(do.call(builder, stats::setNames(list(bad), field)), field)
      }
    }
  }
})

test_that('wave16b random-effect matrices are strictly positive definite before drawing', {
  env <- wave16b_biv_modules()
  cases <- wave16b_biv_cases(env)
  q2 <- cases$q2
  q4 <- cases$q4
  expect_error(q2$conditions(sd_sigma1 = 1e200), 'finite|positive-definite')
  expect_error(q2$conditions(sd_sigma2 = 1e-200), 'positive-definite')
  expect_error(q2$dgp(2, 2, sd_sigma = c(1e200, 0.1)), 'finite|positive-definite')
  expect_error(q2$dgp(2, 2, sd_sigma = c(0.1, 1e-200)), 'positive-definite')
  expect_error(q4$conditions(sd_mu1_x = 1e200), 'finite|positive-definite')
  expect_error(q4$conditions(sd_mu2_x = 1e-200), 'positive-definite')
  expect_error(q4$dgp(2, 2, sd_mu = c(0.1, 0.2, 0.3, 1e200)), 'finite|positive-definite')
  expect_error(q4$dgp(2, 2, sd_mu = c(0.1, 0.2, 0.3, 1e-200)), 'positive-definite')
  indefinite <- c(0.9, 0.9, 0, -0.9, 0, 0)
  expect_error(q4$dgp(2, 2, cor_mu = indefinite), 'positive-definite')
  expect_error(q4$conditions(
    cor_mu1_intercept_mu1_x = 0.9,
    cor_mu1_intercept_mu2_intercept = 0.9,
    cor_mu1_x_mu2_intercept = -0.9
  ), 'positive-definite')
  expect_error(q4$conditions(
    n_id = 2:3, cor_mu1_intercept_mu1_x = c(0, 0.9),
    cor_mu1_intercept_mu2_intercept = c(0, 0.9),
    cor_mu1_x_mu2_intercept = c(0, -0.9)
  ), 'positive-definite')
  corr <- env$phase18_biv_gaussian_q4_location_cor_matrix(rep(0, 6L))
  expect_equal(corr, diag(4L))
  expect_true(isSymmetric(corr))
  expect_true(min(eigen(corr, symmetric = TRUE, only.values = TRUE)$values) > 0)
  expect_error(env$phase18_biv_gaussian_q4_location_check_chol(
    matrix(c(1, 0, 0.1, 1), 2), 'test'), 'symmetric')
  expect_error(env$phase18_biv_gaussian_q4_location_check_chol(
    matrix(c(1, 1, 1, 1), 2), 'test'), 'positive-definite')
})

test_that('wave16b generators preserve seeded draws, truth and data schemas', {
  env <- wave16b_biv_modules()
  for (case in wave16b_biv_cases(env)) {
    dgp <- case$dgp
    dat <- dgp(2L, 3L, seed = 241L, cell_id = 'cell', replicate = 1L)
    again <- dgp(2L, 3L, seed = 241L, cell_id = 'cell', replicate = 1L)
    expect_identical(dat, again)
    expect_false(identical(dat$y1, dgp(2L, 3L, seed = 242L)$y1))
    expect_named(dat, c('y1', 'y2', 'x', 'id', 'mu1', 'mu2', 'sigma1', 'sigma2',
                        'cell_id', 'replicate'))
    expect_identical(nrow(dat), 6L)
    expect_identical(dat$x, rep(c(-1, 0, 1), 2L))
    expect_identical(as.integer(dat$id), rep(1:2, each = 3L))
    expect_true(all(dat$cell_id == 'cell'))
    expect_true(all(dat$replicate == 1L))
    expect_true(all(dat$sigma1 > 0 & dat$sigma2 > 0))
    expect_true(all(is.finite(as.matrix(dat[c('y1', 'y2', 'x', 'mu1', 'mu2',
                                               'sigma1', 'sigma2')]))))
    truth <- attr(dat, 'truth', exact = TRUE)
    expect_identical(truth$surface, case$surface)
    expect_named(truth, c('surface', case$blocks, 'n_id', 'n_each'))
    expect_named(truth$residual_rho, 'rho12')
    expect_named(truth$beta_mu1, c('(Intercept)', 'x'))
    expect_identical(nrow(dgp(2, 2, seed = NULL)), 4L)
    expect_identical(nrow(dgp(2, 2, seed = 0L, residual_rho = -0.999)), 4L)
    expect_identical(nrow(dgp(2, 2, seed = 10, residual_rho = 0.999)), 4L)
    expect_named(attr(dgp(2, 2, seed = 10, residual_rho = c(r = 0.2)), 'truth')$residual_rho,
                 'rho12')
    reversed <- list(n_id = 2L, n_each = 3L, seed = 241L, cell_id = 'cell', replicate = 1L)
    for (field in setdiff(case$blocks, 'residual_rho')) {
      reversed[[field]] <- rev(truth[[field]])
    }
    expect_equal(do.call(dgp, reversed), dat)
  }
})

test_that('wave16b generators reject invalid dimensions, seeds and scalar metadata', {
  env <- wave16b_biv_modules()
  for (case in wave16b_biv_cases(env)) {
    dgp <- case$dgp
    expect_error(dgp(), 'n_id')
    expect_error(dgp(2L), 'n_each')
    for (bad in list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, '3', TRUE,
                     0L, -1L, 1L, 2.5, 2^31, 2:3, matrix(3), list(3), data.frame(n = 3))) {
      expect_error(dgp(bad, 2L), 'n_id')
      expect_error(dgp(2L, bad), 'n_each')
    }
    for (bad in list(numeric(), NA_integer_, NaN, Inf, -Inf, '1', TRUE,
                     0.1, 2^31, -2^31, 1:2, matrix(1))) {
      expect_error(dgp(2L, 2L, seed = bad), 'seed')
    }
    for (bad in list(NULL, numeric(), c(-0.1, 0.1), -1, 1, 2, -2, '0', TRUE,
                     NA_real_, NaN, Inf, matrix(0))) {
      expect_error(dgp(2L, 2L, residual_rho = bad), 'residual_rho')
    }
    for (bad in list(NULL, character(), c('a', 'b'), 1, TRUE, matrix('a'))) {
      expect_error(dgp(2, 2, cell_id = bad), 'cell_id')
    }
    for (bad in list(NULL, numeric(), 1:2, 1.2, Inf, NaN, '1', TRUE, matrix(1))) {
      expect_error(dgp(2, 2, replicate = bad), 'replicate')
    }
  }
})

test_that('wave16b coefficient blocks, scales, correlations and simulated overflow are guarded', {
  env <- wave16b_biv_modules()
  cases <- wave16b_biv_cases(env)
  for (case in cases) {
    dgp <- case$dgp
    truth <- attr(dgp(2, 2, seed = 5L), 'truth')
    for (field in setdiff(case$blocks, 'residual_rho')) {
      good <- truth[[field]]
      bad_values <- list(NULL, numeric(), rep('1', length(good)),
                         rep(TRUE, length(good)), c(good, 1),
                         replace(good, 1L, NA_real_), replace(good, 1L, NaN),
                         replace(good, 1L, Inf), matrix(good, ncol = 1L),
                         stats::setNames(good, rep('wrong', length(good))))
      for (bad in bad_values) {
        args <- c(list(n_id = 2L, n_each = 2L), stats::setNames(list(bad), field))
        expect_error(do.call(dgp, args), field)
      }
    }
    for (bad in c(0, -1)) {
      sd <- truth[[case$sd]]
      sd[[1L]] <- bad
      args <- c(list(n_id = 2, n_each = 2), stats::setNames(list(sd), case$sd))
      expect_error(do.call(dgp, args), case$sd)
    }
    for (bad in c(-1, 1, -1.1, 1.1)) {
      cor <- truth[[case$cor]]
      cor[[1L]] <- bad
      args <- c(list(n_id = 2, n_each = 2), stats::setNames(list(cor), case$cor))
      expect_error(do.call(dgp, args), case$cor)
    }
    expect_error(dgp(2, 2, beta_mu1 = c(1e308, 1e308), seed = 1L), 'finite')
  }
  expect_error(cases$q2$dgp(2, 2, beta_sigma1 = c(1000, 0), seed = 1L), 'sigma')
  expect_error(cases$q2$dgp(2, 2, beta_sigma2 = c(-1000, 0), seed = 1L), 'sigma')
  expect_error(cases$q4$dgp(2, 2, sigma = c(0, 1)), 'sigma')
  expect_error(cases$q4$dgp(2, 2, sigma = c(1, -1)), 'sigma')
  expect_error(cases$q4$dgp(2, 2, cor_mu = c(0, 0)), 'cor_mu')
  expect_error(cases$q4$dgp(2, 2, sd_mu = c(a = 1, 1, 1, 1)), 'sd_mu')
})

test_that('wave16b valid mock fits preserve exact summary rows and metadata', {
  env <- wave16b_biv_modules()
  wave16b_biv_mock_methods(env)
  for (case in wave16b_biv_cases(env)) {
    dat <- case$dgp(2L, 3L, seed = 102L)
    truth <- attr(dat, 'truth')
    fit <- wave16b_biv_mock(case, truth)
    out <- case$summarise(fit, dat, cell_id = 'cell-1', replicate = 2L,
                          elapsed = 0.25, warnings = c('first', 'second'))
    expect_named(out, wave16b_biv_schema)
    expect_identical(nrow(out), case$size)
    expect_identical(out$surface, rep(case$surface, case$size))
    expect_identical(out$parameter, wave16b_biv_parameter(case, truth))
    expected_class <- if (case$size == 12L) {
      rep(c('fixed_mu1', 'fixed_mu2', 'fixed_sigma1', 'fixed_sigma2',
            'random_sd', 'derived_random_correlation', 'residual_rho12'),
          c(2, 2, 2, 2, 2, 1, 1))
    } else {
      rep(c('fixed_mu1', 'fixed_mu2', 'residual_sigma', 'random_sd',
            'derived_random_correlation', 'residual_rho12'), c(2, 2, 2, 4, 6, 1))
    }
    expect_identical(out$parameter_class, expected_class)
    expect_equal(out$truth, unname(do.call(c, unname(truth[case$blocks]))))
    fixed <- rep(c(0.25, -0.125), if (case$size == 12L) 4L else 2L)
    if (case$size == 17L) fixed <- c(fixed, rep(exp(0.25), 2L))
    expected <- c(fixed, unname(truth[[case$sd]] + 0.01),
                  unname(truth[[case$cor]] - 0.01), 0.15)
    expect_equal(out$estimate, expected)
    expect_equal(out$error, expected - out$truth)
    expect_equal(out$std.error, seq_len(case$size) / 100)
    expect_true(all(out$converged))
    expect_true(all(out$pdHess))
    expect_true(all(out$nobs == 6L))
    expect_true(all(out$cell_id == 'cell-1' & out$replicate == 2L))
    expect_true(all(out$elapsed == 0.25))
    expect_true(all(out$warning_count == 2L & out$warnings == 'first | second'))
    expect_equal(case$summarise(fit, truth), case$summarise(fit, dat))
    fit$opt$convergence <- 1L
    nonconverged <- case$summarise(fit, truth)
    expect_false(any(nonconverged$converged))
    expect_equal(nonconverged$estimate, expected)
    expect_true(all(nonconverged$pdHess))
  }
})

test_that('wave16b malformed truth is rejected before fit extraction', {
  env <- wave16b_biv_modules()
  for (case in wave16b_biv_cases(env)) {
    summarise <- case$summarise
    dat <- case$dgp(2L, 3L, seed = 1L)
    truth <- attr(dat, 'truth')
    wrong <- truth
    wrong$surface <- 'wrong_surface'
    for (bad in list(NULL, 1, 'invalid', list(), data.frame(x = 1), wrong,
                     list(surface = case$surface), c(truth, truth['surface']))) {
      expect_error(summarise(NULL, bad), 'truth')
    }
    for (field in case$blocks) {
      good <- truth[[field]]
      for (bad in list(NULL, numeric(), unname(good), as.character(good),
                       replace(good, 1L, NA_real_), replace(good, 1L, NaN),
                       replace(good, 1L, Inf), replace(good, 1L, -Inf),
                       stats::setNames(good, rep('wrong', length(good))),
                       matrix(good), c(good, extra = 1))) {
        malformed <- truth
        malformed[[field]] <- bad
        expect_error(summarise(NULL, malformed), field)
      }
    }
    attr(dat, 'truth') <- wrong
    expect_error(summarise(NULL, dat), 'truth')
  }
})

test_that('wave16b summary metadata guards are independent of fit availability', {
  env <- wave16b_biv_modules()
  for (case in wave16b_biv_cases(env)) {
    truth <- attr(case$dgp(2L, 2L, seed = 3L), 'truth')
    summarise <- case$summarise
    for (bad in list(NULL, character(), c('a', 'b'), 1, TRUE, list('a'), matrix('a'))) {
      expect_error(summarise(NULL, truth, cell_id = bad), 'cell_id')
    }
    for (bad in list(NULL, numeric(), c(1, 2), 1.5, Inf, -Inf, NaN, '1', TRUE,
                     matrix(1), 2^31)) {
      expect_error(summarise(NULL, truth, replicate = bad), 'replicate')
    }
    for (bad in list(NULL, numeric(), c(1, 2), '1', TRUE, list(1), matrix(1))) {
      expect_error(summarise(NULL, truth, elapsed = bad), 'elapsed')
    }
    for (bad in list(1, TRUE, list('warning'), factor('warning'), matrix('warning'))) {
      expect_error(summarise(NULL, truth, warnings = bad), 'warnings')
    }
    for (value in list(NA, NA_real_, NaN, Inf, -Inf)) {
      out <- summarise(NULL, truth, cell_id = NA, replicate = NA,
                       elapsed = value, warnings = NULL)
      expect_identical(out$elapsed, rep(NA_real_, case$size))
      expect_identical(out$cell_id, rep(NA_character_, case$size))
      expect_identical(out$replicate, rep(NA_integer_, case$size))
      expect_true(all(out$warning_count == 0L & out$warnings == ''))
    }
    out <- summarise(NULL, truth, cell_id = 'a', replicate = 3,
                     elapsed = 0, warnings = c('one', 'two'))
    expect_true(all(out$replicate == 3 & out$elapsed == 0))
    expect_true(all(out$warnings == 'one | two' & out$warning_count == 2L))
  }
})

test_that('wave16b failed and partial fits retain the full truth-driven schema', {
  env <- wave16b_biv_modules()
  wave16b_biv_mock_methods(env)
  for (case in wave16b_biv_cases(env)) {
    dat <- case$dgp(2L, 3L, seed = 10L)
    truth <- attr(dat, 'truth')
    fit <- wave16b_biv_mock(case, truth)
    malformed <- list(NULL, structure('failed', class = 'try-error'), 1, 'bad',
                      list(), unclass(fit), structure(list(), class = 'drmTMB'))
    for (field in c('coefficients', 'sdpars', 'corpars', 'rho', 'opt')) {
      partial <- fit
      partial[[field]] <- NULL
      malformed[[length(malformed) + 1L]] <- partial
    }
    partial <- fit
    partial$coefficients <- c('(Intercept)' = 0.1)
    malformed[[length(malformed) + 1L]] <- partial
    partial <- fit
    partial$sdpars[[case$sd_slot]] <- unname(partial$sdpars[[case$sd_slot]])
    malformed[[length(malformed) + 1L]] <- partial
    partial <- fit
    partial$corpars[[case$cor_slot]] <- 'bad'
    malformed[[length(malformed) + 1L]] <- partial
    partial <- fit
    partial$rho_error <- TRUE
    malformed[[length(malformed) + 1L]] <- partial
    partial <- fit
    partial$opt$convergence <- NA_integer_
    malformed[[length(malformed) + 1L]] <- partial
    for (bad in malformed) {
      out <- case$summarise(bad, dat, cell_id = 'failed', replicate = 7L,
                            elapsed = 0.1, warnings = 'fit failed')
      wave16b_biv_expect_failed(out, case, truth)
      expect_true(all(out$cell_id == 'failed' & out$replicate == 7L))
      expect_true(all(out$elapsed == 0.1 & out$warning_count == 1L))
      expect_true(all(out$warnings == 'fit failed'))
    }
  }
})

test_that('wave16b missing Hessian diagnostics never corrupt valid estimates', {
  env <- wave16b_biv_modules()
  wave16b_biv_mock_methods(env)
  for (case in wave16b_biv_cases(env)) {
    truth <- attr(case$dgp(2L, 3L, seed = 10L), 'truth')
    fit <- wave16b_biv_mock(case, truth)
    baseline <- case$summarise(fit, truth)
    for (sdr in list(NULL, list(), list(pdHess = NULL), list(pdHess = NA),
                     list(pdHess = NA_real_), list(pdHess = FALSE),
                     list(pdHess = c(TRUE, TRUE)), 1)) {
      partial <- fit
      partial$sdr <- sdr
      out <- case$summarise(partial, truth)
      expect_identical(out$pdHess, rep(FALSE, case$size))
      expect_true(all(out$converged))
      expect_equal(out$estimate, baseline$estimate)
      expect_equal(out$error, baseline$error)
    }
  }
})

test_that('wave16b non-finite estimates are normalized without losing unaffected rows', {
  env <- wave16b_biv_modules()
  wave16b_biv_mock_methods(env)
  for (case in wave16b_biv_cases(env)) {
    truth <- attr(case$dgp(2L, 3L, seed = 11L), 'truth')
    fit <- wave16b_biv_mock(case, truth)
    baseline <- case$summarise(fit, truth)
    for (bad in c(Inf, -Inf, NaN, NA_real_)) {
      partial <- fit
      for (dpar in c('mu1', 'mu2', 'sigma1', 'sigma2')) {
        partial$coefficients[[dpar]][[1L]] <- bad
      }
      partial$sdpars[[case$sd_slot]][[1L]] <- bad
      partial$corpars[[case$cor_slot]][[1L]] <- bad
      partial$rho <- bad
      out <- case$summarise(partial, truth)
      affected <- if (case$size == 12L) c(1L, 3L, 5L, 7L, 9L, 11L, 12L) else
        c(1L, 3L, 5L, 6L, 7L, 11L, 17L)
      expect_identical(out$estimate[affected], rep(NA_real_, length(affected)))
      expect_identical(out$error[affected], rep(NA_real_, length(affected)))
      expect_equal(out$estimate[-affected], baseline$estimate[-affected])
      expect_equal(out$error[-affected], baseline$error[-affected])
      expect_false(any(is.nan(out$estimate) | is.infinite(out$estimate)))
      expect_false(any(is.nan(out$error) | is.infinite(out$error)))
    }
    if (case$size == 17L) {
      for (dpar in c('mu1', 'mu2', 'sigma1', 'sigma2')) {
        fit$coefficients[[dpar]][[1L]] <- 1000
      }
      out <- case$summarise(fit, truth)
      expect_identical(out$estimate[5:6], c(NA_real_, NA_real_))
      expect_equal(out$estimate[c(1L, 3L)], c(1000, 1000))
    }
  }
})

test_that('wave16b optional standard-error extraction is safe and aligned by names', {
  env <- wave16b_biv_modules()
  wave16b_biv_mock_methods(env)
  for (case in wave16b_biv_cases(env)) {
    truth <- attr(case$dgp(2L, 3L, seed = 12L), 'truth')
    fit <- wave16b_biv_mock(case, truth)
    parameter <- wave16b_biv_parameter(case, truth)
    baseline <- case$summarise(fit, truth)
    for (bad in list(NULL, list(), list(coefficients = data.frame(x = 1)),
                     list(coefficients = data.frame(std_error = 'bad')),
                     list(coefficients = 1))) {
      partial <- fit
      partial$mock_summary <- bad
      out <- case$summarise(partial, truth)
      expect_identical(out$std.error, rep(NA_real_, case$size))
      expect_equal(out$estimate, baseline$estimate)
    }
    partial <- fit
    partial$summary_error <- TRUE
    expect_identical(case$summarise(partial, truth)$std.error, rep(NA_real_, case$size))
    partial <- fit
    partial$mock_summary$coefficients <- data.frame(
      std_error = c(0.5, Inf, NaN, -Inf), row.names = parameter[c(4, 3, 2, 1)]
    )
    se <- case$se(partial, parameter)
    expect_named(se, parameter)
    expect_equal(unname(se[[4L]]), 0.5)
    expect_identical(unname(se[-4L]), rep(NA_real_, case$size - 1L))
    expect_equal(case$summarise(partial, truth)$std.error, unname(se))
  }
})
