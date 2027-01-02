wave15b_find_sim_file <- function(path) {
  candidates <- file.path(c('.', '..', '../..'), 'inst', 'sim', path)
  found <- candidates[file.exists(candidates)]
  if (length(found)) return(normalizePath(found[[1L]], mustWork = TRUE))
  system.file(file.path('sim', path), package = 'drmTMB', mustWork = TRUE)
}

wave15b_sim_env <- function() {
  env <- new.env(parent = environment(wave15b_sim_env))
  paths <- c('R/sim_registry.R', 'R/sim_utils.R')
  for (surface in c('phylo', 'relmat', 'spatial')) {
    paths <- c(
      paths,
      paste0('dgp/sim_dgp_', surface, '_mu_slope.R'),
      paste0('fit/sim_summarise_', surface, '_mu_slope.R')
    )
  }
  for (path in paths) {
    sys.source(wave15b_find_sim_file(path), envir = env)
  }
  env$coef.wave15b_mock <- function(object, dpar, ...) {
    if (isTRUE(object[['fail_coef']])) {
      warning('mock coefficient warning')
      stop('mock coefficient failure')
    }
    object[['coefficients']][[dpar]]
  }
  env$summary.wave15b_mock <- function(object, ...) {
    if (isTRUE(object[['fail_summary']])) {
      warning('mock summary warning')
      stop('mock summary failure')
    }
    list(coefficients = object[['table']])
  }
  env$nobs.wave15b_mock <- function(object, ...) {
    if (isTRUE(object[['fail_nobs']])) {
      warning('mock nobs warning')
      stop('mock nobs failure')
    }
    object[['observations']]
  }
  env
}

wave15b_cases <- function(env) {
  surfaces <- c('phylo', 'relmat', 'spatial')
  sizes <- c(phylo = 'n_tip', relmat = 'n_id', spatial = 'n_site')
  groups <- c(phylo = 'species', relmat = 'id', spatial = 'site')
  lapply(surfaces, function(surface) {
    key <- paste0(surface, '_mu_slope')
    args <- stats::setNames(list(8L, 3L), c(sizes[[surface]], 'n_each'))
    sd_names <- c(
      paste0(surface, '(1 | ', groups[[surface]], ')'),
      paste0(surface, '(0 + x | ', groups[[surface]], ')')
    )
    truth <- list(
      surface = key,
      beta_mu = c('(Intercept)' = 0.4, x = -0.25),
      sigma = 0.22,
      sd = stats::setNames(c(0.55, 0.32), sd_names)
    )
    list(
      surface = surface,
      size = sizes[[surface]],
      args = args,
      dgp = env[[paste0('phase18_dgp_', key)]],
      conditions = env[[paste0('phase18_', key, '_conditions')]],
      cell = env[[paste0('phase18_dgp_', key, '_cell')]],
      summarise = env[[paste0('phase18_summarise_', key, '_fit')]],
      se = env[[paste0('phase18_', key, '_std_error')]],
      truth = truth,
      parameter = c('mu:(Intercept)', 'mu:x', 'sigma', paste0('sd:mu:', sd_names))
    )
  })
}

wave15b_mock <- function(case) {
  structure(
    list(
      coefficients = list(
        mu = c('(Intercept)' = 0.5, x = -0.2),
        sigma = c('(Intercept)' = log(0.25))
      ),
      sdpars = list(mu = stats::setNames(c(0.6, 0.3), names(case$truth$sd))),
      opt = list(convergence = 0L),
      sdr = list(pdHess = TRUE),
      observations = 24L,
      table = data.frame(
        std_error = seq_len(5L) / 100,
        row.names = case$parameter
      )
    ),
    class = 'wave15b_mock'
  )
}

wave15b_bad_argument <- function(fun, args, name, values) {
  for (value in values) {
    current <- args
    current[name] <- list(value)
    expect_error(do.call(fun, current), regexp = name)
  }
}

test_that('wave15b structured DGP sizes and grid sizes are validated before coercion', {
  env <- wave15b_sim_env()
  bad <- list(0, -1, 2.5, NA_real_, NaN, Inf, -Inf, TRUE, '8',
              numeric(), matrix(8), .Machine$integer.max + 1)
  for (case in wave15b_cases(env)) {
    for (name in c(case$size, 'n_each')) {
      wave15b_bad_argument(case$dgp, case$args, name, c(bad, list(c(8, 8))))
      wave15b_bad_argument(case$conditions, case$args, name,
                           c(bad, list(c(8, NA_real_), c(8, 2.5))))
    }
    wave15b_bad_argument(case$dgp, case$args, case$size, list(1L))
    wave15b_bad_argument(case$conditions, case$args, case$size, list(1L))
    if (case$surface != 'spatial') {
      wave15b_bad_argument(case$dgp, case$args, 'n_each', list(1L))
      wave15b_bad_argument(case$conditions, case$args, 'n_each', list(1L))
    }
    grid <- case$conditions()
    expect_equal(nrow(grid), 4L)
    expect_type(grid[[case$size]], 'integer')
    expect_type(grid[['n_each']], 'integer')
  }
  expect_error(env$phase18_dgp_phylo_mu_slope(6L, 3L), 'power of two')
  expect_error(env$phase18_phylo_mu_slope_conditions(c(4L, 6L)), 'power of two')
  expect_error(env$phase18_phylo_mu_slope_tree(1L), 'power of two and at least 2')
  expect_error(env$phase18_phylo_mu_slope_tree(3L), 'power of two')
  for (x in bad) {
    expect_error(env$phase18_phylo_mu_slope_tree(x))
  }
  expect_s3_class(env$phase18_phylo_mu_slope_tree(4L), 'phylo')
})

test_that('wave15b structured DGP numerical parameters reject malformed inputs', {
  env <- wave15b_sim_env()
  bad_scalar <- list(NA_real_, NaN, Inf, -Inf, TRUE, '1', numeric(),
                     c(1, 2), matrix(1))
  bad_positive <- c(bad_scalar, list(0, -1))
  bad_pair <- list(
    NULL, numeric(), 1, 1:3, c(TRUE, FALSE), c('1', '2'),
    c('(Intercept)' = Inf, x = 1), c('(Intercept)' = 1, x = NaN),
    c('(Intercept)' = NA_real_, x = 1), matrix(c(1, 2), ncol = 1L)
  )
  for (case in wave15b_cases(env)) {
    wave15b_bad_argument(case$dgp, case$args, 'sigma', bad_positive)
    wave15b_bad_argument(case$dgp, case$args, 'beta_mu', bad_pair)
    wave15b_bad_argument(case$dgp, case$args, 'sd', bad_pair)
    for (sd in list(c('(Intercept)' = 0, x = 1),
                    c('(Intercept)' = 1, x = -1))) {
      expect_error(do.call(case$dgp, c(case$args, list(sd = sd))),
                   'sd.*values must be positive')
    }
    for (name in c('beta_mu_intercept', 'beta_mu_x')) {
      wave15b_bad_argument(case$conditions, case$args, name, bad_scalar)
    }
    for (name in c('sd_intercept', 'sd_slope', 'sigma')) {
      wave15b_bad_argument(case$conditions, case$args, name, bad_positive)
    }
    grid <- do.call(case$conditions, c(case$args, list(
      beta_mu_intercept = 0, beta_mu_x = -1
    )))
    expect_equal(grid$beta_mu_x, -1)
    expect_equal(grid$beta_mu_intercept, 0)
  }
})

test_that('wave15b DGP seeds and metadata cannot silently recycle or coerce', {
  env <- wave15b_sim_env()
  bad_seed <- list(TRUE, '1', NaN, Inf, -Inf, NA_integer_, 1.2,
                   numeric(), c(1, 2), matrix(1), .Machine$integer.max + 1,
                   -.Machine$integer.max - 1)
  for (case in wave15b_cases(env)) {
    wave15b_bad_argument(case$dgp, case$args, 'seed', bad_seed)
    wave15b_bad_argument(case$dgp, case$args, 'cell_id',
                         list(TRUE, 1, '', '  ', character(), c('a', 'b'), matrix('a')))
    wave15b_bad_argument(case$dgp, case$args, 'replicate',
                         list(0, -1, 1.5, TRUE, '1', Inf, NaN, 1:2, matrix(1)))
  }
})

test_that('wave15b valid seeded simulations retain their schema and RNG behaviour', {
  env <- wave15b_sim_env()
  withr::local_seed(190L)
  for (case in wave15b_cases(env)) {
    args <- c(case$args, list(seed = 244L, cell_id = 'guard', replicate = 1L))
    before <- .Random.seed
    dat <- do.call(case$dgp, args)
    expect_identical(.Random.seed, before)
    expect_identical(dat, do.call(case$dgp, args))
    expect_equal(nrow(dat), 24L)
    expect_true(all(is.finite(dat$y)))
    expect_true(all(is.finite(dat$mu)))
    expect_identical(attr(dat, 'truth')$surface, case$truth$surface)
    expect_named(attr(dat, 'truth')$sd, names(case$truth$sd))
    expect_true(all(dat$cell_id == 'guard'))
    expect_true(all(dat$replicate == 1L))
    expect_equal(nrow(case$summarise(NULL, dat)), 5L)
    unseeded <- do.call(case$dgp, c(case$args, list(seed = NULL)))
    expect_equal(nrow(unseeded), 24L)
    expect_false(identical(.Random.seed, before))
  }
})

test_that('wave15b relationship matrix decay and nugget enforce their domains', {
  env <- wave15b_sim_env()
  args <- list(n_id = 4L, n_each = 3L)
  invalid <- list(NA_real_, NaN, Inf, -Inf, TRUE, '0.2', numeric(),
                  c(0.1, 0.2), matrix(0.2))
  for (fun in list(env$phase18_relmat_mu_slope_conditions,
                   env$phase18_dgp_relmat_mu_slope)) {
    wave15b_bad_argument(fun, args, 'matrix_decay', c(invalid, list(-0.1, 1, 1.1)))
    wave15b_bad_argument(fun, args, 'matrix_nugget', c(invalid, list(0, -1)))
  }
  check <- env$phase18_assert_relmat_mu_slope_matrix_inputs
  expect_error(check(1, 0.1), 'matrix_decay')
  expect_error(check(0.5, 0), 'matrix_nugget')
  expect_true(check(0, 0.1))
  expect_true(check(0.999, 0.1))
  dat <- env$phase18_dgp_relmat_mu_slope(4L, 3L, matrix_decay = 0, seed = 12L)
  truth <- attr(dat, 'truth')
  expect_equal(unname(truth$K), diag(1.15, 4L))
  expect_equal(unname(truth$K %*% truth$Q), diag(4L), tolerance = 1e-12)
})

test_that('wave15b structured cell wrappers reject malformed rows and columns', {
  env <- wave15b_sim_env()
  for (case in wave15b_cases(env)) {
    if (is.null(case$cell)) next
    grid <- do.call(case$conditions, case$args)
    run <- function(cell) case$cell(cell, seed = 11L, cell_id = 'guard', replicate = 1L)
    expect_error(run(NULL), 'cell')
    expect_error(run(as.list(grid)), 'cell')
    expect_error(run(grid[FALSE, , drop = FALSE]), 'cell')
    expect_error(run(rbind(grid, grid)), 'cell')
    for (name in names(grid)) {
      bad <- grid
      bad[[name]] <- NULL
      expect_error(run(bad), 'cell.*must contain')
      bad <- grid
      bad[[name]] <- NA_real_
      expect_error(run(bad), name)
      bad[[name]] <- TRUE
      expect_error(run(bad), name)
      bad[[name]] <- I(list(c(1, 2)))
      expect_error(run(bad), name)
    }
    duplicate <- grid
    duplicate$extra <- 1
    names(duplicate)[ncol(duplicate)] <- names(duplicate)[1L]
    expect_error(run(duplicate), 'unique')
    bad <- grid
    bad$sd_slope <- 0
    expect_error(run(bad), 'sd')
    bad <- grid
    bad$n_each <- 2.5
    expect_error(run(bad), 'n_each')
    expect_error(case$cell(grid, 1.5, 'guard', 1L), 'seed')
    expect_error(case$cell(grid, 11L, '', 1L), 'cell_id')
    expect_error(case$cell(grid, 11L, 'guard', 0L), 'replicate')
    expected <- do.call(case$dgp, c(case$args, list(
      seed = 11L, cell_id = 'guard', replicate = 1L
    )))
    expect_identical(run(grid), expected)
  }
})

test_that('wave15b failed fits produce quiet complete five-parameter summaries', {
  env <- wave15b_sim_env()
  withr::local_options(list(warnPartialMatchDollar = TRUE))
  failed <- list(NULL, structure('failed', class = 'try-error'),
                 simpleError('failed'), FALSE, 1, 'failed', list(),
                 data.frame(bad = 1), list(opt = 1, sdr = 'bad', sdpars = FALSE),
                 list(optimal = list(convergence = 0L),
                      sdr_extra = list(pdHess = TRUE)))
  expected_names <- c(
    'surface', 'cell_id', 'replicate', 'parameter', 'parameter_class',
    'truth', 'estimate', 'std.error', 'error', 'converged', 'pdHess',
    'nobs', 'elapsed', 'warning_count', 'warnings'
  )
  for (case in wave15b_cases(env)) {
    for (fit in failed) {
      expect_silent(out <- case$summarise(fit, case$truth))
      expect_named(out, expected_names)
      expect_equal(nrow(out), 5L)
      expect_identical(out$parameter, case$parameter)
      expect_identical(out$parameter_class, c(
        'fixed_mu', 'fixed_mu', 'residual_sigma', rep(paste0(case$surface, '_sd'), 2L)
      ))
      expect_true(all(is.finite(out$truth)))
      expect_identical(out$estimate, rep(NA_real_, 5L))
      expect_identical(out$std.error, rep(NA_real_, 5L))
      expect_identical(out$error, rep(NA_real_, 5L))
      expect_identical(out$converged, rep(FALSE, 5L))
      expect_identical(out$pdHess, rep(FALSE, 5L))
      expect_true(all(is.na(out$nobs)))
    }
    expect_silent(missing_fit <- case$summarise(truth = case$truth))
    expect_true(all(is.na(missing_fit$estimate)))
    expect_silent(se <- case$se(NULL, case$parameter))
    expect_identical(se, stats::setNames(rep(NA_real_, 5L), case$parameter))
  }
})

test_that('wave15b valid mock fits retain estimates, standard errors and diagnostics', {
  env <- wave15b_sim_env()
  for (case in wave15b_cases(env)) {
    fit <- wave15b_mock(case)
    expect_silent(out <- case$summarise(
      fit, case$truth, cell_id = 'guard', replicate = 2L,
      elapsed = 0.125, warnings = c('first', 'second')
    ))
    expect_identical(out$parameter, case$parameter)
    expect_equal(out$estimate, c(0.5, -0.2, 0.25, 0.6, 0.3))
    expect_equal(out$truth, c(0.4, -0.25, 0.22, 0.55, 0.32))
    expect_equal(out$error, out$estimate - out$truth)
    expect_equal(out$std.error, seq_len(5L) / 100)
    expect_true(all(out$converged))
    expect_true(all(out$pdHess))
    expect_identical(out$nobs, rep(24L, 5L))
    expect_identical(out$replicate, rep(2L, 5L))
    expect_identical(out$warning_count, rep(2L, 5L))
    expect_true(all(out$warnings == 'first | second'))
    expect_true(all(out$elapsed == 0.125))
    dat <- data.frame(y = 1)
    attr(dat, 'truth') <- case$truth
    expect_identical(case$summarise(fit, dat), case$summarise(fit, case$truth))
    expect_identical(case$summarise(fit, case$truth, warnings = NULL)$warning_count,
                     rep(0L, 5L))
    fit$table <- fit$table[5:1, , drop = FALSE]
    expect_equal(case$summarise(fit, case$truth)$std.error, seq_len(5L) / 100)
    fit$coefficients$mu <- rev(fit$coefficients$mu)
    fit$sdpars$mu <- rev(fit$sdpars$mu)
    expect_equal(case$summarise(fit, case$truth)$estimate, out$estimate)
  }
})

test_that('wave15b missing Hessians and malformed diagnostics never propagate NA flags', {
  env <- wave15b_sim_env()
  for (case in wave15b_cases(env)) {
    for (sdr in list(NULL, list(), list(pdHess = NULL), list(pdHess = NA),
                     list(pdHess = NA_real_), list(pdHess = c(TRUE, FALSE)),
                     list(pdHess = 1), list(pdHessian = TRUE), FALSE)) {
      fit <- wave15b_mock(case)
      fit['sdr'] <- list(sdr)
      expect_silent(out <- case$summarise(fit, case$truth))
      expect_identical(out$pdHess, rep(FALSE, 5L))
      expect_true(all(out$converged))
      expect_true(all(is.finite(out$estimate)))
    }
    for (code in list(NULL, NA_integer_, Inf, NaN, 1L, FALSE, '0', c(0, 0))) {
      fit <- wave15b_mock(case)
      fit$opt <- list(convergence = code)
      expect_silent(out <- case$summarise(fit, case$truth))
      expect_identical(out$converged, rep(FALSE, 5L))
    }
    for (n in list(NULL, Inf, NaN, -1L, 1.5, TRUE, '24', c(24, 25))) {
      fit <- wave15b_mock(case)
      fit['observations'] <- list(n)
      expect_silent(out <- case$summarise(fit, case$truth))
      expect_true(all(is.na(out$nobs)))
    }
    fit <- wave15b_mock(case)
    fit$fail_nobs <- TRUE
    fit$fail_coef <- TRUE
    fit$fail_summary <- TRUE
    expect_silent(out <- case$summarise(fit, case$truth))
    expect_true(all(is.na(out$nobs)))
    expect_true(all(is.na(out$estimate[1:3])))
    expect_equal(out$estimate[4:5], c(0.6, 0.3))
    expect_true(all(is.na(out$std.error)))
  }
})

test_that('wave15b partial fits and non-finite estimates and SEs use typed missing values', {
  env <- wave15b_sim_env()
  for (case in wave15b_cases(env)) {
    fit <- wave15b_mock(case)
    fit$coefficients$mu[] <- c(Inf, NaN)
    fit$coefficients$sigma <- -Inf
    fit$sdpars$mu[] <- c(-Inf, NA_real_)
    fit$table$std_error <- c(Inf, -Inf, NaN, NA_real_, 0.1)
    expect_silent(out <- case$summarise(fit, case$truth))
    expect_identical(out$estimate, rep(NA_real_, 5L))
    expect_identical(out$error, rep(NA_real_, 5L))
    expect_identical(out$std.error, c(rep(NA_real_, 4L), 0.1))
    for (bad_sigma in list(NULL, numeric(), 1000, Inf, NaN, 'bad', TRUE, list(1))) {
      fit <- wave15b_mock(case)
      fit$coefficients['sigma'] <- list(bad_sigma)
      expect_silent(out <- case$summarise(fit, case$truth))
      expect_identical(out$estimate[[3L]], NA_real_)
      expect_true(all(is.finite(out$estimate[-3L])))
    }
    fit <- wave15b_mock(case)
    fit$coefficients$mu <- c(x = -0.2)
    fit$sdpars <- NULL
    fit$table <- fit$table[c(2L, 4L), , drop = FALSE]
    expect_silent(out <- case$summarise(fit, case$truth))
    expect_identical(out$parameter, case$parameter)
    expect_equal(out$estimate, c(NA_real_, -0.2, 0.25, NA_real_, NA_real_))
    expect_equal(out$std.error, c(NA_real_, 0.02, NA_real_, 0.04, NA_real_))
    fit$coefficients$mu <- c(x = 1, x = 2)
    expect_true(all(is.na(case$summarise(fit, case$truth)$estimate[1:2])))
    for (table in list(NULL, list(), 1, data.frame(other = 1),
                       data.frame(std_error = 'bad'),
                       data.frame(std_error = I(list(0.1))))) {
      fit <- wave15b_mock(case)
      fit['table'] <- list(table)
      expect_silent(se <- case$se(fit, case$parameter))
      expect_identical(se, stats::setNames(rep(NA_real_, 5L), case$parameter))
    }
    fit <- wave15b_mock(case)
    truth <- case$truth
    truth$beta_mu[[1L]] <- -.Machine$double.xmax
    fit$coefficients$mu[[1L]] <- .Machine$double.xmax
    expect_identical(case$summarise(fit, truth)$error[[1L]], NA_real_)
  }
})

test_that('wave15b summarisers reject malformed truth and metadata without fitting', {
  env <- wave15b_sim_env()
  for (case in wave15b_cases(env)) {
    args <- list(fit = NULL, truth = case$truth)
    message <- paste0('truth.*must be a ', case$surface, ' mu slope truth object')
    for (truth in list(NULL, NA, 1, list(), data.frame(y = 1),
                       list(surface = 'wrong'), list(surface = case$truth$surface))) {
      expect_error(case$summarise(NULL, truth), message)
    }
    for (name in c('surface', 'beta_mu', 'sd', 'sigma')) {
      truth <- case$truth
      truth[[name]] <- NULL
      expect_error(case$summarise(NULL, truth), message)
    }
    for (name in c('beta_mu', 'sd')) {
      for (bad in list(1, 1:3, c(1, 2), c(a = 1, b = 2),
                       c(TRUE, FALSE), matrix(c(1, 2)), list(1, 2))) {
        truth <- case$truth
        truth[[name]] <- bad
        expect_error(case$summarise(NULL, truth), message)
      }
      for (bad in c(NA_real_, NaN, Inf, -Inf)) {
        truth <- case$truth
        truth[[name]][[1L]] <- bad
        expect_error(case$summarise(NULL, truth), message)
      }
      truth <- case$truth
      names(truth[[name]])[2L] <- names(truth[[name]])[1L]
      expect_error(case$summarise(NULL, truth), message)
    }
    for (bad in list(0, -1, Inf, NaN, NA_real_, TRUE, '1', numeric(), 1:2, matrix(1))) {
      truth <- case$truth
      truth$sigma <- bad
      expect_error(case$summarise(NULL, truth), message)
    }
    for (bad in c(0, -1)) {
      truth <- case$truth
      truth$sd[[2L]] <- bad
      expect_error(case$summarise(NULL, truth), message)
    }
    truth <- c(case$truth, list(sigma = 1))
    expect_error(case$summarise(NULL, truth), message)
    dat <- data.frame(y = 1)
    attr(dat, 'truth_extra') <- case$truth
    expect_error(case$summarise(NULL, dat), message)
    wave15b_bad_argument(case$summarise, args, 'cell_id',
                         list('', ' ', 1, TRUE, character(), c('a', 'b'), matrix('a')))
    wave15b_bad_argument(case$summarise, args, 'replicate',
                         list(0, -1, 1.5, Inf, NaN, TRUE, '1', 1:2, matrix(1)))
    wave15b_bad_argument(case$summarise, args, 'elapsed',
                         list(-1, Inf, NaN, TRUE, '1', numeric(), 1:2, matrix(1)))
    wave15b_bad_argument(case$summarise, args, 'warnings',
                         list(TRUE, 1, NA_character_, list('w'), matrix('w')))
    for (parameter in list(1, TRUE, NA_character_, '', ' ', matrix('a'))) {
      expect_error(case$se(NULL, parameter), 'parameter')
    }
    expect_silent(out <- case$summarise(NULL, case$truth, elapsed = 0))
    expect_true(all(out$elapsed == 0))
  }
})
