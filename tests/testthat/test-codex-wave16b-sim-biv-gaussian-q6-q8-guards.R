wave16b_modules <- function(q) {
  env <- new.env(parent = asNamespace('drmTMB'))
  surface <- if (q == 6L) 'biv_gaussian_q6_location' else 'biv_gaussian_q8_endpoint'
  source_module <- function(file) {
    path <- testthat::test_path('..', '..', 'inst', 'sim', file)
    if (!file.exists(path)) path <- system.file('sim', file, package = 'drmTMB', mustWork = TRUE)
    source(path, local = env)
  }
  source_module('R/sim_registry.R')
  source_module('R/sim_utils.R')
  source_module(paste0('dgp/sim_dgp_', surface, '.R'))
  source_module(paste0('fit/sim_summarise_', surface, '.R'))
  # Private S3 methods exercise the real extraction code without fitting a model.
  env$coef.wave16b_mock <- function(object, dpar, ...) {
    if (isTRUE(object$fail_coef)) stop('mock coefficient failure')
    object$fixed[[dpar]]
  }
  env$nobs.wave16b_mock <- function(object, ...) {
    if (isTRUE(object$fail_nobs)) stop('mock nobs failure')
    object$n
  }
  env$summary.wave16b_mock <- function(object, ...) {
    if (isTRUE(object$fail_summary)) stop('mock summary failure')
    list(coefficients = object$se_table)
  }
  env$rho12 <- function(object, ...) {
    if (isTRUE(object$fail_rho)) stop('mock rho failure')
    object$rho
  }
  list(
    env = env, q = q, surface = surface,
    conditions = env[[paste0('phase18_', surface, '_conditions')]],
    draw = env[[paste0('phase18_dgp_', surface)]],
    summarise = env[[paste0('phase18_summarise_', surface, '_fit')]],
    se = env[[paste0('phase18_', surface, '_std_error')]],
    matrix = env[[paste0('phase18_', surface, '_cor_matrix')]],
    cor_names = env[[paste0('phase18_', surface, '_cor_names')]],
    pd = env[[paste0('phase18_q', q, '_check_pd')]],
    cor_field = if (q == 6L) 'cor_mu' else 'cor_re_cov',
    rows = if (q == 6L) 30L else 45L
  )
}

wave16b_fixture <- function(q) {
  m <- wave16b_modules(q)
  dat <- m$draw(4L, 3L, seed = 241L)
  truth <- attr(dat, 'truth')
  if (q == 6L) {
    fixed <- list(mu1 = truth$beta_mu1, mu2 = truth$beta_mu2,
                  sigma1 = log(truth$sigma[1L]), sigma2 = log(truth$sigma[2L]))
    parameter <- c(paste0('mu1:', names(truth$beta_mu1)),
                   paste0('mu2:', names(truth$beta_mu2)), 'sigma1', 'sigma2',
                   paste0('sd:mu:', names(truth$sd_mu)),
                   paste0('cor:re_cov:', names(truth$cor_mu)), 'rho12')
    classes <- c(rep('fixed_mu1', 3L), rep('fixed_mu2', 3L),
                 rep('residual_sigma', 2L), rep('random_sd', 6L),
                 rep('derived_random_correlation', 15L), 'residual_rho12')
  } else {
    fixed <- list(mu1 = truth$beta_mu1, mu2 = truth$beta_mu2,
                  sigma1 = truth$beta_sigma1, sigma2 = truth$beta_sigma2)
    parameter <- c(paste0('mu1:', names(truth$beta_mu1)),
                   paste0('mu2:', names(truth$beta_mu2)),
                   paste0('sigma1:', names(truth$beta_sigma1)),
                   paste0('sigma2:', names(truth$beta_sigma2)),
                   paste0('sd:mu:', names(truth$sd_mu)),
                   paste0('sd:sigma:', names(truth$sd_sigma)),
                   paste0('cor:re_cov:', names(truth$cor_re_cov)), 'rho12')
    classes <- c(rep('fixed_mu1', 2L), rep('fixed_mu2', 2L),
                 rep('fixed_sigma1', 2L), rep('fixed_sigma2', 2L),
                 rep('random_sd', 8L), rep('derived_random_correlation', 28L),
                 'residual_rho12')
  }
  fit <- structure(list(
    fixed = fixed, sdpars = list(mu = truth$sd_mu, sigma = truth[['sd_sigma']]),
    corpars = list(re_cov = truth[[m$cor_field]]), rho = truth$residual_rho,
    opt = list(convergence = 0L), sdr = list(pdHess = TRUE), n = nrow(dat),
    se_table = data.frame(std_error = seq_along(parameter) / 100, row.names = parameter)
  ), class = c('wave16b_mock', 'drmTMB'))
  c(m, list(dat = dat, truth = truth, fit = fit, parameter = parameter, classes = classes))
}

wave16b_schema <- c('surface', 'cell_id', 'replicate', 'parameter', 'parameter_class',
                    'truth', 'estimate', 'std.error', 'error', 'converged', 'pdHess',
                    'nobs', 'elapsed', 'warning_count', 'warnings')

wave16b_expect_failed <- function(out, m) {
  expect_s3_class(out, 'data.frame')
  expect_named(out, wave16b_schema)
  expect_identical(nrow(out), m$rows)
  expect_identical(out$parameter, m$parameter)
  expect_identical(out$parameter_class, m$classes)
  expect_true(all(out$surface == m$surface))
  expect_true(all(is.finite(out$truth)))
  for (field in c('estimate', 'std.error', 'error')) {
    expect_identical(out[[field]], rep(NA_real_, m$rows))
  }
  expect_identical(out$converged, rep(FALSE, m$rows))
  expect_identical(out$pdHess, rep(FALSE, m$rows))
  expect_true(all(is.na(out$nobs)))
}

wave16b_call <- function(fun, field, value, args = list()) {
  args[field] <- list(value)
  do.call(fun, args)
}

test_that('q6 and q8 condition grids preserve defaults, order and recycling', {
  for (q in c(6L, 8L)) {
    m <- wave16b_modules(q)
    defaults <- m$conditions()
    expect_named(defaults, names(formals(m$conditions)))
    expect_identical(nrow(defaults), 1L)
    expect_identical(defaults$n_id, if (q == 6L) 72L else 48L)
    expect_identical(defaults$n_each, if (q == 6L) 5L else 10L)
    grid <- m$conditions(n_id = c(2, 4), n_each = c(2, 3), beta_mu1_x = c(-1, 1))
    expect_equal(grid$n_id, c(2L, 4L, 2L, 4L))
    expect_equal(grid$n_each, c(2L, 2L, 3L, 3L))
    expect_equal(grid$beta_mu1_x, c(-1, 1, -1, 1))
    expect_type(grid$n_id, 'integer')
    expect_type(grid$n_each, 'integer')
    expect_error(m$conditions(n_id = 2:3, sigma1 = 1:3), 'sigma1')
    expect_error(m$conditions(n_id = 2:3, residual_rho = c(0, 1)), 'residual_rho')
    expect_silent(m$conditions(n_id = 2, n_each = 2, residual_rho = -0.999))
  }
})

test_that('every condition field rejects malformed numeric input before coercion', {
  for (q in c(6L, 8L)) {
    m <- wave16b_modules(q)
    fields <- names(formals(m$conditions))
    for (field in fields) {
      for (bad in list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, '1', TRUE, list(1), matrix(1))) {
        expect_error(wave16b_call(m$conditions, field, bad), field)
      }
    }
    for (field in c('n_id', 'n_each')) {
      for (bad in list(-1, 0, 1, 2.1, c(2, 1), c(2, NA), 2^31)) {
        expect_error(wave16b_call(m$conditions, field, bad), field)
      }
    }
    for (field in grep('^sd_|^sigma[12]$', fields, value = TRUE)) {
      for (bad in c(0, -1)) expect_error(wave16b_call(m$conditions, field, bad), field)
    }
    for (field in grep('^cor_|^residual_rho$', fields, value = TRUE)) {
      for (bad in c(-1.01, -1, 1, 1.01)) {
        expect_error(wave16b_call(m$conditions, field, bad), field)
      }
    }
    expect_error(m$conditions(n_id = 2^30, n_each = 3), 'size')
    expect_error(m$conditions(sd_mu1_x = 1e200), 'positive-definite')
    expect_error(m$conditions(sd_mu1_x = 1e-200), 'positive-definite')
  }
})

test_that('positive definiteness is checked on every condition row and matrix', {
  a <- wave16b_modules(6L)
  b <- wave16b_modules(8L)
  expect_error(a$conditions(n_id = 2:3, cor_mu1_intercept_mu1_x = c(0, 0.9),
                            cor_mu1_intercept_mu1_z = c(0, 0.9),
                            cor_mu1_x_mu1_z = c(0, -0.9)), 'positive-definite')
  expect_error(b$conditions(n_each = 2:3, cor_base = c(0.02, -0.9)), 'positive-definite')
  for (m in list(a, b)) {
    q <- m$q
    k <- q * (q - 1L) / 2L
    expect_equal(m$matrix(rep(0, k)), diag(q))
    expect_error(m$matrix(rep(-0.9, k)), 'positive-definite')
    expect_error(m$matrix(rep(1, k)), m$cor_field)
    expect_error(m$matrix(rep(-1, k)), m$cor_field)
    expect_error(m$matrix(rep(0, k - 1L)), 'length')
    expect_error(m$matrix(rep(NA_real_, k)), 'finite')
    expect_error(m$matrix(stats::setNames(rep(0, k), rep('bad', k))), 'named')
    x <- stats::setNames(seq_len(k) / 1000, m$cor_names())
    expect_equal(m$matrix(rev(x)), m$matrix(x))
    expect_equal(m$matrix(x)[lower.tri(diag(q))], unname(x))
    expect_equal(m$pd(diag(q), 'test'), diag(q))
    bad <- diag(q)
    bad[1L, 2L] <- 0.1
    expect_error(m$pd(bad, 'test'), 'positive-definite')
    bad[1L, 2L] <- Inf
    expect_error(m$pd(bad, 'test'), 'positive-definite')
    expect_error(m$pd(diag(q - 1L), 'test'), 'positive-definite')
    expect_error(m$pd(matrix(1, q, q), 'test'), 'positive-definite')
  }
})

test_that('q8 correlation labels and overrides preserve pair ordering', {
  m <- wave16b_modules(8L)
  fun <- m$env$phase18_biv_gaussian_q8_endpoint_correlations
  x <- fun()
  expect_length(x, 28L)
  expect_named(x, m$cor_names())
  expect_equal(x[['cor(mu1:(Intercept),mu2:(Intercept) | p | id)']], 0.12)
  expect_equal(x[['cor(mu1:x,mu2:x | p | id)']], 0.10)
  expect_equal(x[['cor(sigma1:(Intercept),sigma2:(Intercept) | p | id)']], 0.09)
  expect_equal(x[['cor(sigma1:x,sigma2:x | p | id)']], 0.08)
  expect_equal(x[['cor(mu1:(Intercept),sigma1:(Intercept) | p | id)']], -0.06)
  expect_equal(x[['cor(mu1:x,sigma1:x | p | id)']], 0.05)
  expect_equal(sum(x == 0.02), 22L)
  for (field in names(formals(fun))) {
    for (bad in list(NULL, numeric(), c(0, 0), NA_real_, Inf, '0', -1, 1)) {
      expect_error(wave16b_call(fun, field, bad), field)
    }
  }
})

test_that('q6 and q8 generators are reproducible, finite and preserve schemas', {
  for (q in c(6L, 8L)) {
    m <- wave16b_modules(q)
    args <- list(n_id = 4L, n_each = 3L, seed = 103L, cell_id = 'cell', replicate = 2L)
    set.seed(123)
    state <- .Random.seed
    dat <- do.call(m$draw, args)
    expect_identical(.Random.seed, state)
    expect_identical(dat, do.call(m$draw, args))
    expect_identical(nrow(dat), 12L)
    expect_named(dat, c('y1', 'y2', 'x', if (q == 6L) 'z', 'id', 'mu1', 'mu2',
                        'sigma1', 'sigma2', 'cell_id', 'replicate'))
    expect_true(is.factor(dat$id))
    expect_identical(nlevels(dat$id), 4L)
    expect_true(all(dat$cell_id == 'cell'))
    expect_true(all(dat$replicate == 2L))
    expect_true(all(dat$sigma1 > 0 & dat$sigma2 > 0))
    expect_true(all(vapply(dat[vapply(dat, is.numeric, logical(1L))],
                           function(x) all(is.finite(x)), logical(1L))))
    expect_equal(dat$x, rep(c(-1, 0, 1), 4L))
    if (q == 6L) expect_equal(dat$z, rep(c(1, 0, 1) - 2 / 3, 4L))
    truth <- attr(dat, 'truth')
    expect_identical(truth$surface, m$surface)
    expect_named(truth[[m$cor_field]], m$cor_names())
    expect_named(truth$residual_rho, 'rho12')
    expect_identical(nrow(m$draw(2, 2, seed = NULL)), 4L)
    expect_identical(nrow(m$draw(2, 2, residual_rho = 0.999, seed = 12)), 4L)
    expect_identical(nrow(m$draw(2, 2, residual_rho = -0.999, seed = 12)), 4L)
    # Reordered named vectors and positional vectors produce the same draw.
    vector_fields <- setdiff(names(truth), c('surface', 'residual_rho', 'n_id', 'n_each'))
    reordered <- lapply(truth[vector_fields], rev)
    positional <- lapply(truth[vector_fields], unname)
    expect_equal(do.call(m$draw, c(args, reordered)), dat)
    expect_equal(do.call(m$draw, c(args, positional)), dat)
  }
})

test_that('generator scalar guards reject bad sizes, seed, metadata and rho', {
  for (q in c(6L, 8L)) {
    m <- wave16b_modules(q)
    args <- list(n_id = 2L, n_each = 2L)
    expect_error(m$draw(), 'n_id')
    expect_error(m$draw(2L), 'n_each')
    for (field in c('n_id', 'n_each')) {
      for (bad in list(NULL, numeric(), 0, -1, 1, 2.5, 2:3, TRUE, '2', NA, Inf, NaN,
                       matrix(2), 2^31, list(n_id = 2), data.frame(n_id = 2))) {
        expect_error(wave16b_call(m$draw, field, bad, args), field)
      }
    }
    for (bad in list(numeric(), 1:2, -1L, 0L, 1.5, NA, NaN, Inf, -Inf, '1', TRUE, 2^31, -2^31, matrix(1))) {
      expect_error(wave16b_call(m$draw, 'seed', bad, args), 'seed')
    }
    for (bad in list(NULL, numeric(), c(0, 0), NA, NaN, Inf, -1, 1, 1.1, '0', TRUE)) {
      expect_error(wave16b_call(m$draw, 'residual_rho', bad, args), 'residual_rho')
    }
    for (bad in list(NULL, character(), c('a', 'b'), 1, TRUE, matrix('x'))) {
      expect_error(wave16b_call(m$draw, 'cell_id', bad, args), 'cell_id')
    }
    for (bad in list(NULL, numeric(), 1:2, 0.5, Inf, NaN, '1', TRUE, 2^31)) {
      expect_error(wave16b_call(m$draw, 'replicate', bad, args), 'replicate')
    }
    expect_error(m$draw(2^30, 3L), 'size')
  }
})

test_that('generator vectors reject malformed names, values, lengths and covariance', {
  for (q in c(6L, 8L)) {
    m <- wave16b_fixture(q)
    args <- list(n_id = 2L, n_each = 2L, seed = 11L)
    fields <- setdiff(names(m$truth), c('surface', 'residual_rho', 'n_id', 'n_each'))
    for (field in fields) {
      x <- m$truth[[field]]
      wrong <- x
      names(wrong)[1L] <- 'wrong'
      partial <- x
      names(partial)[1L] <- ''
      duplicate <- x
      names(duplicate)[1L] <- names(duplicate)[2L]
      missing_name <- x
      names(missing_name)[1L] <- NA_character_
      for (bad in list(NULL, numeric(), x[-1L], c(x, 0), as.character(x), matrix(x),
                       replace(x, 1L, NA_real_), replace(x, 1L, NaN),
                       replace(x, 1L, Inf), replace(x, 1L, -Inf),
                       wrong, partial, duplicate, missing_name)) {
        expect_error(wave16b_call(m$draw, field, bad, args), field)
      }
      if (startsWith(field, 'sd_') || field == 'sigma') {
        for (bad in c(0, -1)) {
          expect_error(wave16b_call(m$draw, field, replace(x, 1L, bad), args), field)
        }
      }
    }
    cor <- m$truth[[m$cor_field]]
    for (bad in c(-1, 1, 1.1)) {
      expect_error(wave16b_call(m$draw, m$cor_field, replace(cor, 1L, bad), args), m$cor_field)
    }
    expect_error(wave16b_call(m$draw, m$cor_field, rep(-0.9, length(cor)), args), 'positive-definite')
    for (bad in c(1e200, 1e-200)) {
      expect_error(m$draw(2, 2, sd_mu = replace(m$truth$sd_mu, 1L, bad)), 'positive-definite')
    }
  }
})

test_that('non-finite simulated means and endpoint scales cannot escape', {
  a <- wave16b_modules(6L)
  b <- wave16b_modules(8L)
  huge <- .Machine$double.xmax
  expect_error(a$draw(2, 2, beta_mu1 = c(huge, huge, 0), seed = 1L), 'Non-finite')
  expect_error(b$draw(2, 2, beta_mu2 = c(huge, huge), seed = 1L), 'Non-finite')
  for (bad in c(-1000, 1000)) {
    expect_error(b$draw(2, 2, beta_sigma1 = c(bad, 0), seed = 1L), 'sigma')
    expect_error(b$draw(2, 2, beta_sigma2 = c(0, bad), seed = 1L), 'sigma')
  }
})

test_that('mock converged fits retain parameter order, transformation and metadata', {
  for (q in c(6L, 8L)) {
    m <- wave16b_fixture(q)
    out <- m$summarise(m$fit, m$dat, cell_id = 'a', replicate = 2,
                       elapsed = 0.125, warnings = c('first', 'second'))
    expect_named(out, wave16b_schema)
    expect_identical(nrow(out), m$rows)
    expect_identical(out$parameter, m$parameter)
    expect_identical(out$parameter_class, m$classes)
    expect_true(all(out$converged & out$pdHess))
    expect_true(all(out$surface == m$surface))
    expect_true(all(out$nobs == 12L))
    expect_true(all(out$cell_id == 'a'))
    expect_identical(out$replicate, rep(2L, m$rows))
    expect_true(all(out$elapsed == 0.125))
    expect_true(all(out$warning_count == 2L))
    expect_true(all(out$warnings == 'first | second'))
    expect_equal(out$estimate, out$truth, tolerance = 1e-14)
    expect_equal(out$error, rep(0, m$rows), tolerance = 1e-14)
    expect_equal(out$std.error, seq_len(m$rows) / 100)
    expect_equal(m$summarise(m$fit, m$truth), m$summarise(m$fit, m$dat))
    shuffled <- m$truth
    for (field in setdiff(names(shuffled), c('surface', 'n_id', 'n_each'))) {
      shuffled[[field]] <- rev(shuffled[[field]])
    }
    expect_equal(m$summarise(m$fit, shuffled), m$summarise(m$fit, m$truth))
    fit <- m$fit
    fit$fixed$mu1 <- rev(fit$fixed$mu1)
    fit$sdpars$mu <- rev(fit$sdpars$mu)
    fit$corpars$re_cov <- rev(fit$corpars$re_cov)
    expect_equal(m$summarise(fit, m$truth), m$summarise(m$fit, m$truth))
    fit$fixed$mu1[['x']] <- fit$fixed$mu1[['x']] + 0.25
    changed <- m$summarise(fit, m$truth)
    expect_equal(changed$error[changed$parameter == 'mu1:x'], 0.25)
    fit$opt$convergence <- 1L
    expect_false(any(m$summarise(fit, m$truth)$converged))
  }
})

test_that('truth validation is independent of fit success', {
  for (q in c(6L, 8L)) {
    m <- wave16b_fixture(q)
    expect_error(m$summarise(NULL), 'truth')
    for (bad in list(NULL, list(), 1, TRUE, data.frame(x = 1),
                     list(surface = 'wrong'), list(surface = m$surface),
                     c(m$truth, list(surface = m$surface)))) {
      expect_error(m$summarise(NULL, bad), 'truth')
    }
    bad <- m$truth
    bad$surface <- if (q == 6L) 'biv_gaussian_q8_endpoint' else 'biv_gaussian_q6_location'
    expect_error(m$summarise(m$fit, bad), 'truth')
    fields <- setdiff(names(m$truth), c('surface', 'n_id', 'n_each'))
    for (field in fields) {
      x <- m$truth[[field]]
      wrong <- x
      names(wrong)[1L] <- 'wrong'
      unnamed <- x
      names(unnamed)[1L] <- ''
      na_name <- x
      names(na_name)[1L] <- NA_character_
      bad_values <- list(NULL, numeric(), x[-1L], c(x, 0), unname(x), wrong, unnamed,
                         na_name, as.character(x), matrix(x), replace(x, 1L, NA_real_),
                         replace(x, 1L, Inf), replace(x, 1L, -Inf), replace(x, 1L, NaN))
      if (length(x) > 1L) {
        dup <- x
        names(dup)[1L] <- names(dup)[2L]
        bad_values <- c(bad_values, list(dup))
      }
      for (value in bad_values) {
        bad <- m$truth
        bad[field] <- list(value)
        expect_error(m$summarise(NULL, bad), field)
      }
    }
  }
})

test_that('summary metadata rejects malformed values and normalizes missing values', {
  for (q in c(6L, 8L)) {
    m <- wave16b_fixture(q)
    args <- list(fit = NULL, truth = m$truth)
    invalid <- list(
      cell_id = list(NULL, character(), c('a', 'b'), 1, TRUE, factor('a'), matrix('a')),
      replicate = list(NULL, numeric(), 1:2, 1.25, Inf, -Inf, NaN, '1', TRUE, 2^31, matrix(1)),
      elapsed = list(NULL, numeric(), 1:2, '1', TRUE, list(1), matrix(1)),
      warnings = list(1, TRUE, list('a'), factor('a'), matrix('a'))
    )
    for (field in names(invalid)) {
      for (value in invalid[[field]]) {
        expect_error(wave16b_call(m$summarise, field, value, args), field)
      }
    }
    for (elapsed in list(NA, NA_real_, NaN, Inf, -Inf)) {
      out <- m$summarise(NULL, m$truth, cell_id = NA, replicate = NA,
                         elapsed = elapsed, warnings = NULL)
      expect_identical(out$elapsed, rep(NA_real_, m$rows))
      expect_identical(out$cell_id, rep(NA_character_, m$rows))
      expect_identical(out$replicate, rep(NA_integer_, m$rows))
      expect_identical(out$warning_count, rep(0L, m$rows))
      expect_identical(out$warnings, rep('', m$rows))
    }
    out <- m$summarise(NULL, m$truth, replicate = -1L, elapsed = 0, warnings = 'warning')
    expect_true(all(out$replicate == -1L & out$elapsed == 0 & out$warning_count == 1L))
  }
})

test_that('failed, non-model and partial fits return complete NA schemas', {
  for (q in c(6L, 8L)) {
    m <- wave16b_fixture(q)
    failures <- list(NULL, structure('failure', class = 'try-error'), 1, TRUE, 'not a fit',
                     list(), unclass(m$fit), structure(list(), class = 'drmTMB'),
                     structure(1, class = 'drmTMB'), simpleError('failure'))
    for (field in c('opt', 'fixed', 'sdpars', 'corpars', 'rho', 'n')) {
      fit <- m$fit
      fit[[field]] <- NULL
      failures <- c(failures, list(fit))
    }
    for (field in c('fail_coef', 'fail_nobs', 'fail_rho')) {
      fit <- m$fit
      fit[[field]] <- TRUE
      failures <- c(failures, list(fit))
    }
    for (bad in list(NA_real_, Inf, numeric(), 1:2, '0')) {
      fit <- m$fit
      fit$opt$convergence <- bad
      failures <- c(failures, list(fit))
    }
    for (bad in list(NA_real_, Inf, -1, 1.5, 1:2, '12')) {
      fit <- m$fit
      fit$n <- bad
      failures <- c(failures, list(fit))
    }
    fit <- m$fit
    fit$fixed$mu1 <- fit$fixed$mu1[-1L]
    failures <- c(failures, list(fit))
    fit <- m$fit
    fit$fixed$sigma1 <- numeric()
    failures <- c(failures, list(fit))
    fit <- m$fit
    fit$sdpars$mu <- unname(fit$sdpars$mu)
    failures <- c(failures, list(fit))
    fit <- m$fit
    fit$corpars$re_cov <- fit$corpars$re_cov[-1L]
    failures <- c(failures, list(fit))
    if (q == 8L) {
      fit <- m$fit
      fit$sdpars$sigma <- NULL
      failures <- c(failures, list(fit))
    }
    for (fit in failures) {
      out <- m$summarise(fit, m$truth, cell_id = 'failed', replicate = 7L,
                         elapsed = 0.5, warnings = c('a', 'b'))
      wave16b_expect_failed(out, m)
      expect_true(all(out$cell_id == 'failed' & out$replicate == 7L))
      expect_true(all(out$warnings == 'a | b' & out$warning_count == 2L))
      expect_true(all(out$elapsed == 0.5))
    }
    wave16b_expect_failed(m$summarise(truth = m$truth), m)
  }
})

test_that('missing or unusable Hessian status is always scalar FALSE without losing estimates', {
  for (q in c(6L, 8L)) {
    m <- wave16b_fixture(q)
    for (sdr in list(NULL, list(), list(pdHess = NULL), list(pdHess = NA),
                     list(pdHess = NA_real_), list(pdHess = FALSE),
                     list(pdHess = c(TRUE, FALSE)), list(pdHess = matrix(TRUE)), 1)) {
      fit <- m$fit
      fit$sdr <- sdr
      out <- m$summarise(fit, m$truth)
      expect_identical(out$pdHess, rep(FALSE, m$rows))
      expect_true(all(out$converged))
      expect_true(all(is.finite(out$estimate)))
      expect_equal(out$estimate, out$truth, tolerance = 1e-14)
    }
  }
})

test_that('non-finite extracted estimates are isolated before errors or transformations', {
  for (q in c(6L, 8L)) {
    m <- wave16b_fixture(q)
    for (bad in c(NA_real_, NaN, Inf, -Inf)) {
      fit <- m$fit
      fit$fixed$mu1[1L] <- bad
      fit$fixed$mu2[2L] <- bad
      fit$fixed$sigma1[1L] <- bad
      fit$sdpars$mu[1L] <- bad
      fit$corpars$re_cov[1L] <- bad
      fit$rho[1L] <- bad
      if (q == 8L) fit$sdpars$sigma[1L] <- bad
      out <- m$summarise(fit, m$truth)
      affected <- c('mu1:(Intercept)', 'mu2:x',
                    if (q == 6L) 'sigma1' else 'sigma1:(Intercept)',
                    paste0('sd:mu:', names(m$truth$sd_mu)[1L]),
                    if (q == 8L) paste0('sd:sigma:', names(m$truth$sd_sigma)[1L]),
                    paste0('cor:re_cov:', names(m$truth[[m$cor_field]])[1L]), 'rho12')
      idx <- out$parameter %in% affected
      expect_identical(is.na(out$estimate), idx)
      expect_identical(is.na(out$error), idx)
      expect_identical(is.na(out$std.error), idx)
      expect_false(any(is.nan(out$estimate)))
      expect_false(any(is.infinite(out$error)))
      expect_true(all(out$converged & out$pdHess))
      expect_equal(out$estimate[!idx], out$truth[!idx], tolerance = 1e-14)
    }
    if (q == 6L) {
      fit <- m$fit
      fit$fixed$sigma2 <- 1000
      out <- m$summarise(fit, m$truth)
      expect_identical(out$estimate[out$parameter == 'sigma2'], NA_real_)
      expect_identical(out$error[out$parameter == 'sigma2'], NA_real_)
    }
    fit <- m$fit
    truth <- m$truth
    truth$beta_mu1[1L] <- -.Machine$double.xmax
    fit$fixed$mu1[1L] <- .Machine$double.xmax
    out <- m$summarise(fit, truth)
    expect_identical(out$error[1L], NA_real_)
  }
})

test_that('standard-error extraction tolerates missing summaries and matches rows by name', {
  for (q in c(6L, 8L)) {
    m <- wave16b_fixture(q)
    empty <- stats::setNames(rep(NA_real_, m$rows), m$parameter)
    expect_identical(m$se(NULL, m$parameter), empty)
    expect_identical(m$se(structure('error', class = 'try-error'), m$parameter), empty)
    for (table in list(NULL, list(), data.frame(other = 1),
                       data.frame(std_error = 'bad'), matrix(1, 2, 2))) {
      fit <- m$fit
      fit$se_table <- table
      expect_identical(m$se(fit, m$parameter), empty)
      out <- m$summarise(fit, m$truth)
      expect_true(all(is.na(out$std.error)))
      expect_true(all(is.finite(out$estimate)))
    }
    fit <- m$fit
    fit$fail_summary <- TRUE
    expect_identical(m$se(fit, m$parameter), empty)
    expect_true(all(m$summarise(fit, m$truth)$converged))
    fit <- m$fit
    fit$se_table <- fit$se_table[c(4L, 2L, 1L, 3L), , drop = FALSE]
    fit$se_table$std_error[1:3] <- c(Inf, NaN, -Inf)
    se <- m$se(fit, m$parameter)
    expect_named(se, m$parameter)
    expect_equal(unname(se[3L]), 0.03)
    expect_true(all(is.na(se[-3L])))
    expect_false(any(is.nan(se)))
  }
})
