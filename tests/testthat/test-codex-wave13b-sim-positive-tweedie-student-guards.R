w13_file <- function(...) {
  path <- testthat::test_path('..', '..', 'inst', 'sim', ...)
  if (!file.exists(path)) path <- system.file('sim', ..., package = 'drmTMB', mustWork = TRUE)
  normalizePath(path, mustWork = TRUE)
}

w13 <- new.env(parent = environment())
for (file in c('sim_registry.R', 'sim_utils.R', 'sim_uncertainty.R', 'sim_bootstrap.R', 'phase18_wave13b_guards.R')) {
  sys.source(w13_file('R', file), envir = w13)
}
for (surface in c('positive_continuous_fixed_effect', 'tweedie_fixed_effect', 'student_shape')) {
  sys.source(w13_file('dgp', paste0('sim_dgp_', surface, '.R')), envir = w13)
  sys.source(w13_file('fit', paste0('sim_summarise_', surface, '.R')), envir = w13)
}

coef.wave13b_mock <- function(object, dpar, ...) object$coefs[[dpar]]
nobs.wave13b_mock <- function(object, ...) object$n
predict.wave13b_mock <- function(object, ...) {
  if (is.null(object$prediction)) stop('prediction unavailable')
  object$prediction
}
summary.wave13b_mock <- function(object, ...) {
  if (is.null(object$tab)) stop('summary unavailable')
  list(coefficients = object$tab)
}

w13_dgps <- list(w13$phase18_dgp_positive_continuous_fe, w13$phase18_dgp_tweedie_fe, w13$phase18_dgp_student_shape)
w13_conditions <- list(w13$phase18_positive_continuous_fe_conditions, w13$phase18_tweedie_fe_conditions, w13$phase18_student_shape_conditions)
w13_summaries <- list(w13$phase18_summarise_positive_continuous_fe_fit, w13$phase18_summarise_tweedie_fe_fit, w13$phase18_summarise_student_shape_fit)
w13_se <- list(w13$phase18_positive_continuous_fe_fixed_effect_se, w13$phase18_tweedie_fe_fixed_effect_se, w13$phase18_student_shape_fixed_effect_se)

w13_case <- function(i) {
  data <- w13_dgps[[i]](12L, seed = 143L)
  truth <- attr(data, 'truth')
  parts <- if (i == 1L) c('mu', 'sigma') else c('mu', 'sigma', 'nu')
  coefs <- stats::setNames(lapply(parts, function(p) truth[[paste0('beta_', p)]]), parts)
  pars <- unlist(lapply(parts, function(p) paste0(p, ':', names(coefs[[p]]))), use.names = FALSE)
  fit <- structure(list(opt = list(convergence = 0L), sdr = list(pdHess = TRUE), n = 12L,
    coefs = coefs, prediction = rep(1.3, 12L),
    tab = data.frame(std_error = rep(0.125, length(pars)), row.names = pars)), class = 'wave13b_mock')
  list(data = data, truth = truth, fit = fit, pars = pars, summarise = w13_summaries[[i]])
}

w13_bad_scalar <- list(NULL, numeric(), TRUE, '1', NA_real_, NaN, Inf, -Inf, matrix(1),
  structure(1, class = 'wave13b_number'), c(1, 2), 1+0i, factor('1'))
w13_bad_pair <- list(NULL, numeric(), 1:2, c(x = 1, x = 2), c('(Intercept)' = 0, other = 1),
  c('(Intercept)' = 0, x = NA_real_), c('(Intercept)' = NaN, x = 1), c('(Intercept)' = Inf, x = 1),
  structure(c(1, 2), names = c('(Intercept)', '')), structure(c(1, 2), names = c('(Intercept)', NA_character_)),
  structure(c('(Intercept)' = 0, x = 1), class = 'bad'), matrix(c(1, 2)), c('(Intercept)' = '0', x = '1'))

w13_call <- function(fun, args, name, value) {
  args[name] <- list(value)
  do.call(fun, args)
}

testthat::test_that('wave13b guard loaders preserve caller bindings and load into the source environment', {
  for (surface in c('positive_continuous_fixed_effect', 'tweedie_fixed_effect', 'student_shape')) {
    for (kind in c('dgp', 'fit')) {
      prefix <- if (kind == 'dgp') 'sim_dgp_' else 'sim_summarise_'
      path <- w13_file(kind, paste0(prefix, surface, '.R'))
      env <- new.env(parent = baseenv())
      env$local_path <- 'original local_path'
      env$paths <- c('original', 'paths')
      lockBinding('local_path', env)
      lockBinding('paths', env)
      sys.source(path, envir = env)
      testthat::expect_true(exists('phase18_w13_num', envir = env, mode = 'function', inherits = FALSE))
      testthat::expect_identical(environment(env$phase18_w13_num), env)
      testthat::expect_identical(env$local_path, 'original local_path')
      testthat::expect_identical(env$paths, c('original', 'paths'))
      testthat::expect_false(any(c('target_env', 'guard', 'found') %in% ls(env, all.names = TRUE)))
      child <- new.env(parent = env)
      sys.source(path, envir = child)
      testthat::expect_false(any(c('phase18_w13_num', 'local_path', 'paths', 'target_env', 'guard', 'found') %in% ls(child, all.names = TRUE)))
    }
  }
})

testthat::test_that('wave13b metadata requires a positive seed before drawing', {
  testthat::expect_error(w13$phase18_w13_metadata(NA_character_, NA_integer_, seed = 0L), 'seed.*positive')
  testthat::expect_invisible(w13$phase18_w13_metadata(NA_character_, NA_integer_, seed = 1L))
  testthat::expect_invisible(w13$phase18_w13_metadata(NA_character_, NA_integer_, seed = NULL))
})

testthat::test_that('wave13b condition grids preserve sizes, columns and valid inputs', {
  testthat::expect_identical(vapply(w13_conditions, function(f) nrow(f()), integer(1)), c(32L, 8L, 32L))
  testthat::expect_identical(names(w13_conditions[[1]]()), c('family', 'n', 'beta_mu_intercept', 'beta_mu_x', 'beta_sigma_intercept', 'beta_sigma_z', 'rho_xz'))
  testthat::expect_identical(names(w13_conditions[[2]]()), c('n', 'zero_regime', 'target_zero_fraction', 'beta_mu_intercept', 'beta_mu_x', 'beta_sigma_intercept', 'beta_sigma_z', 'power', 'rho_xz'))
  testthat::expect_identical(names(w13_conditions[[3]]()), c('n', 'nu_intercept', 'nu_slope', 'sigma_slope', 'rho_xw', 'beta_mu_intercept', 'beta_mu_x', 'beta_sigma_intercept'))
  for (f in w13_conditions) {
    testthat::expect_true(all(f(n = 1)$n == 1L))
    testthat::expect_type(f(n = 2)$n, 'integer')
    for (bad in c(w13_bad_scalar[-11L], list(0, -1, 1.2, 2^31, c(1, Inf), c(2, 0)))) {
      testthat::expect_error(f(n = bad), 'n')
    }
  }
  for (i in 1:3) {
    f <- w13_conditions[[i]]
    rho <- if (i == 3L) 'rho_xw' else 'rho_xz'
    for (bad in list(1.01, -1.01, c(0, NA_real_), numeric(), NaN, matrix(0), '0', structure(0, class = 'bad'))) {
      testthat::expect_error(w13_call(f, list(), rho, bad), rho)
    }
  }
  for (i in c(1L, 3L)) {
    for (nm in c('beta_mu_intercept', 'beta_mu_x')) {
      for (bad in w13_bad_scalar) testthat::expect_error(w13_call(w13_conditions[[i]], list(), nm, bad), nm)
    }
  }
  for (nm in c('beta_sigma_intercept', 'beta_sigma_z')) {
    for (bad in list(numeric(), NA_real_, Inf, c(0, NaN), matrix(1), FALSE)) testthat::expect_error(w13_call(w13_conditions[[1]], list(), nm, bad), nm)
  }
  for (nm in c('nu_intercept', 'nu_slope', 'sigma_slope', 'beta_sigma_intercept')) {
    for (bad in list(numeric(), NA_real_, Inf, c(0, NaN), matrix(1), FALSE)) testthat::expect_error(w13_call(w13_conditions[[3]], list(), nm, bad), nm)
  }
  testthat::expect_error(w13_conditions[[3]](beta_sigma_intercept = 1:2), 'beta_sigma_intercept')
})

testthat::test_that('wave13b family and regime choices reject malformed values and preserve order', {
  for (i in 1:2) {
    fun <- if (i == 1L) w13$phase18_positive_continuous_fe_family else w13$phase18_tweedie_fe_zero_regime
    choices <- if (i == 1L) c('gamma', 'lognormal') else c('high', 'low')
    testthat::expect_identical(fun(c(choices, choices), TRUE), choices)
    testthat::expect_identical(fun(choices[1]), choices[1])
    for (bad in list(NULL, character(), '', ' ', NA_character_, 'unknown', 1, choices, factor(choices[1]), matrix(choices[1]), structure(choices[1], class = 'bad'))) testthat::expect_error(fun(bad))
    for (bad in list(NA, 1, NULL, c(TRUE, FALSE), matrix(TRUE))) testthat::expect_error(fun(choices[1], bad), 'several.ok')
  }
  testthat::expect_identical(w13$phase18_tweedie_fe_regime_table()$target_zero_fraction, c(0.03, 0.25))
})

testthat::test_that('wave13b seeded draws are reproducible, finite and respect model links', {
  set.seed(812L)
  before <- .Random.seed
  for (i in 1:3) {
    f <- w13_dgps[[i]]
    a <- f(15L, seed = 13L, cell_id = 'cell', replicate = 2L)
    b <- f(15L, seed = 13L, cell_id = 'cell', replicate = 2L)
    testthat::expect_identical(a, b)
    testthat::expect_identical(.Random.seed, before)
    testthat::expect_equal(nrow(a), 15L)
    testthat::expect_true(all(is.finite(a$y) & a$sigma > 0))
    testthat::expect_true(all(a$cell_id == 'cell' & a$replicate == 2L))
    testthat::expect_equal(nrow(f(1L, seed = 2L)), 1L)
    testthat::expect_equal(attr(a, 'truth')$n, 15L)
  }
  for (family in c('gamma', 'lognormal')) {
    a <- w13_dgps[[1]](10, family, seed = 15)
    testthat::expect_true(all(a$y > 0))
    testthat::expect_equal(a$sigma, exp(a$eta_sigma))
    testthat::expect_equal(a$response_mean, if (family == 'gamma') exp(a$eta_mu) else exp(a$eta_mu + a$sigma^2 / 2))
  }
  a <- w13_dgps[[2]](12L, power = 1.5, zero_regime = 'high', target_zero_fraction = 0.25, seed = 19)
  testthat::expect_true(all(a$y >= 0))
  testthat::expect_equal(a$phi, a$sigma^2)
  testthat::expect_equal(a$mu, exp(a$eta_mu))
  testthat::expect_equal(a$observed_zero_fraction, rep(mean(a$y == 0), 12))
  testthat::expect_equal(unname(attr(a, 'truth')$beta_nu), 0)
  a <- w13_dgps[[3]](10, seed = 8)
  testthat::expect_equal(a$nu, 2 + exp(a$eta_nu))
  testthat::expect_true(all(a$nu > 2))
  testthat::expect_equal(a$mu, 0.25 + 0.55 * a$x)
  testthat::expect_equal(a$sigma, exp(log(0.65) + 0.25 * a$z))
})

testthat::test_that('wave13b DGP arguments reject unsafe coercions, bad metadata and invalid links', {
  for (i in 1:3) {
    f <- w13_dgps[[i]]
    rho <- if (i == 3L) 'rho_xw' else 'rho_xz'
    for (bad in c(w13_bad_scalar, list(0, -1, 1.2, 2^31))) testthat::expect_error(f(bad), 'n')
    for (bad in c(w13_bad_scalar, list(-1.01, 1.01))) testthat::expect_error(w13_call(f, list(n = 4L), rho, bad), rho)
    for (bad in w13_bad_pair) testthat::expect_error(f(4L, beta_mu = bad), 'beta_mu')
    for (bad in list(c(z = 1, z = 2), c('(Intercept)' = Inf, z = 0), 1:2, matrix(1:2))) testthat::expect_error(f(4L, beta_sigma = bad), 'beta_sigma')
    for (bad in list(0, -1, 1.1, 2^31, Inf, NA_integer_, NaN, matrix(2), TRUE, c(1, 2))) testthat::expect_error(f(4L, seed = bad), 'seed')
    for (bad in list('', ' ', 1, character(), c('a', 'b'), factor('a'), matrix('a'))) testthat::expect_error(f(4L, cell_id = bad), 'cell_id')
    for (bad in list(0, -1, 1.1, 2^31, Inf, NaN, TRUE, '1', matrix(1), 1:2)) testthat::expect_error(f(4L, replicate = bad), 'replicate')
    for (v in c(-1000, 1000)) testthat::expect_error(f(4L, beta_sigma = c('(Intercept)' = v, z = 0), seed = 1L), 'sigma')
  }
  for (bad in list(1, 2, 0, 2.1, NA_real_, NaN, Inf, matrix(1.5), c(1.2, 1.3), structure(1.5, class = 'bad'))) testthat::expect_error(w13_dgps[[2]](4, power = bad), 'power')
  for (v in c(1 + 1e-8, 2 - 1e-8)) testthat::expect_equal(w13$phase18_assert_tweedie_power(v, 'power'), v)
  for (bad in list(-0.01, 1.01, Inf, NaN, '0', matrix(0), c(0, 1))) testthat::expect_error(w13_dgps[[2]](4, target_zero_fraction = bad), 'target_zero_fraction')
  for (v in c(0, 1)) testthat::expect_true(all(w13_dgps[[2]](4, target_zero_fraction = v, seed = 8)$target_zero_fraction == v))
  for (bad in list('bad', '', c('high', 'low'), factor('low'), matrix('low'))) testthat::expect_error(w13_dgps[[2]](4, zero_regime = bad), 'zero_regime')
  for (bad in list(1:2, c(w = 1, w = 2), c('(Intercept)' = 1, w = NaN))) testthat::expect_error(w13_dgps[[3]](4, beta_nu = bad), 'beta_nu')
  for (v in c(-1000, 1000)) testthat::expect_error(w13_dgps[[3]](4, beta_nu = c('(Intercept)' = v, w = 0), seed = 2), 'nu')
  testthat::expect_error(w13_dgps[[1]](4, family = 'gamma', beta_mu = c('(Intercept)' = 1000, x = 0), seed = 3), 'mu')
})

testthat::test_that('wave13b summaries preserve coefficient alignment and metadata', {
  for (i in 1:3) {
    a <- w13_case(i)
    a$fit$coefs$mu <- rev(a$fit$coefs$mu)
    out <- a$summarise(a$fit, a$data, cell_id = 'A', replicate = 1L, elapsed = 0, warnings = c('one', 'two'))
    testthat::expect_identical(out$parameter, a$pars)
    testthat::expect_equal(out$estimate, out$truth)
    testthat::expect_equal(out$error, rep(0, length(a$pars)))
    testthat::expect_equal(out$std.error, rep(0.125, length(a$pars)))
    testthat::expect_true(all(out$converged & out$pdHess & out$nobs == 12L))
    testthat::expect_true(all(out$warnings == 'one | two' & out$warning_count == 2L))
    testthat::expect_true(all(out$cell_id == 'A' & out$replicate == 1L & out$elapsed == 0))
    direct <- a$summarise(a$fit, a$truth)
    testthat::expect_identical(direct$parameter, a$pars)
    if (i == 1L) testthat::expect_true(all(out$family == 'lognormal'))
    if (i == 2L) {
      testthat::expect_true(all(out$power_estimate == 1.3))
      testthat::expect_true(all(out$observed_zero_fraction == mean(a$data$y == 0)))
      testthat::expect_true(all(is.na(direct$observed_zero_fraction)))
      testthat::expect_identical(out$dpar, c('mu', 'mu', 'sigma', 'sigma', 'nu'))
      testthat::expect_identical(out$term, c('(Intercept)', 'x', '(Intercept)', 'z', '(Intercept)'))
    }
    if (i == 3L) testthat::expect_true(all(c('fit_diagnostic_status', 'student_nu_status', 'student_nu_message') %in% names(out)))
  }
})

testthat::test_that('wave13b failed fits permit absent Hessians and normalize every non-finite coefficient', {
  for (i in 1:3) {
    a <- w13_case(i)
    fit <- a$fit
    fit$opt$convergence <- 1L
    fit$tab <- NULL
    for (sdr in list(NULL, list(), list(pdHess = NULL), list(pdHess = NA), list(pdHess = FALSE))) {
      fit['sdr'] <- list(sdr)
      out <- a$summarise(fit, a$truth)
      testthat::expect_identical(out$pdHess, rep(FALSE, length(a$pars)))
      testthat::expect_true(all(!out$converged))
      testthat::expect_identical(out$std.error, rep(NA_real_, length(a$pars)))
    }
    fit$sdr <- NULL
    testthat::expect_true(all(!a$summarise(fit, a$data)$pdHess))
    for (bad in list(NA_real_, NaN, Inf, -Inf)) {
      failed <- fit
      for (p in names(failed$coefs)) failed$coefs[[p]][] <- bad
      out <- a$summarise(failed, a$truth)
      testthat::expect_identical(out$estimate, rep(NA_real_, length(a$pars)))
      testthat::expect_identical(out$error, rep(NA_real_, length(a$pars)))
      testthat::expect_false(any(is.nan(out$error) | is.infinite(out$error)))
    }
    fit$coefs$mu['x'] <- Inf
    out <- a$summarise(fit, a$data)
    testthat::expect_identical(out$estimate[2], NA_real_)
    testthat::expect_identical(out$error[2], NA_real_)
    testthat::expect_equal(out$error[-2], rep(0, length(a$pars) - 1L))
  }
})

testthat::test_that('wave13b malformed fits, Hessians and coefficient structures fail explicitly', {
  for (i in 1:3) {
    a <- w13_case(i)
    for (bad in list(NULL, 1, data.frame(a = 1), matrix(list(1)))) testthat::expect_error(a$summarise(bad, a$truth), 'fit')
    for (bad in list(1, TRUE, 'bad', data.frame(pdHess = TRUE), matrix(list(TRUE)), list(pdHess = TRUE, pdHess = FALSE))) {
      fit <- a$fit
      fit$sdr <- bad
      testthat::expect_error(a$summarise(fit, a$truth), 'sdr')
    }
    for (bad in list(0, 1, NA_real_, NaN, 'TRUE', logical(), c(TRUE, FALSE), matrix(TRUE), structure(TRUE, class = 'bad'))) {
      fit <- a$fit
      fit$sdr$pdHess <- bad
      testthat::expect_error(a$summarise(fit, a$truth), 'pdHess')
    }
    for (bad in c(w13_bad_scalar, list(0.5))) {
      fit <- a$fit
      fit$opt$convergence <- bad
      testthat::expect_error(a$summarise(fit, a$truth), 'convergence')
    }
    for (bad in c(w13_bad_scalar, list(0, -1, 0.5))) {
      fit <- a$fit
      fit$n <- bad
      testthat::expect_error(a$summarise(fit, a$truth))
    }
    for (bad in list(NULL, numeric(), 1:2, c(x = 1), c('(Intercept)' = 1, y = 2),
        c('(Intercept)' = 1, x = 2, x = 3), c('(Intercept)' = TRUE, x = FALSE),
        c('(Intercept)' = '0', x = '1'), structure(c(1, 2), names = c('', 'x')),
        structure(c(1, 2), names = c(NA_character_, 'x')), matrix(1:2),
        structure(c('(Intercept)' = 1, x = 2), class = 'bad'))) {
      fit <- a$fit
      fit$coefs['mu'] <- list(bad)
      testthat::expect_error(a$summarise(fit, a$truth), 'coef')
    }
    for (p in names(a$fit$coefs)) {
      fit <- a$fit
      fit$coefs[[p]] <- NULL
      testthat::expect_error(a$summarise(fit, a$truth), 'coef')
    }
  }
})

testthat::test_that('wave13b truth and summary metadata are validated before recycling', {
  for (i in 1:3) {
    a <- w13_case(i)
    for (bad in list(NULL, list(), list(surface = 'other'), data.frame(x = 1), 1)) testthat::expect_error(a$summarise(a$fit, bad), 'truth')
    for (bad in w13_bad_pair) {
      truth <- a$truth
      truth['beta_mu'] <- list(bad)
      testthat::expect_error(a$summarise(a$fit, truth), 'beta_mu')
    }
    truth <- c(a$truth, a$truth['beta_sigma'])
    testthat::expect_error(a$summarise(a$fit, truth), 'truth')
    for (bad in list(-1, NaN, Inf, c(1, 2), matrix(1), '1', TRUE)) testthat::expect_error(a$summarise(a$fit, a$truth, elapsed = bad), 'elapsed')
    for (bad in list(1, NA_character_, c('ok', NA_character_), matrix('a'), factor('a'), list('a'))) testthat::expect_error(a$summarise(a$fit, a$truth, warnings = bad), 'warnings')
    testthat::expect_error(a$summarise(a$fit, a$truth, cell_id = c('a', 'b')), 'cell_id')
    testthat::expect_error(a$summarise(a$fit, a$truth, replicate = 0), 'replicate')
    truth <- a$truth
    truth$n <- 0
    testthat::expect_error(a$summarise(a$fit, truth), 'n')
  }
  a <- w13_case(1L)
  a$truth$family <- 'normal'
  testthat::expect_error(a$summarise(a$fit, a$truth), 'family')
  a <- w13_case(2L)
  for (nm in c('power', 'n', 'sigma_baseline', 'rho_xz', 'target_zero_fraction', 'zero_regime', 'beta_nu')) {
    truth <- a$truth
    truth[[nm]] <- NULL
    testthat::expect_error(a$summarise(a$fit, truth))
  }
  for (bad in list(-1, Inf, NA_real_, NaN)) {
    data <- a$data
    data$y[1] <- bad
    testthat::expect_error(a$summarise(a$fit, data), 'y')
  }
  for (bad in list(NULL, 1, 2, NaN, Inf, c(1.3, 1.4), matrix(1.3), '1.3')) {
    fit <- a$fit
    fit$prediction <- bad
    testthat::expect_identical(a$summarise(fit, a$truth)$power_estimate, rep(NA_real_, 5L))
  }
})

testthat::test_that('wave13b SE extraction handles absent, partial and malformed summaries', {
  for (i in 1:3) {
    a <- w13_case(i)
    fun <- w13_se[[i]]
    fit <- a$fit
    fit$tab <- data.frame(std_error = c(0.2, Inf, -1, NaN), row.names = rev(a$pars[1:4]))
    se <- fun(fit, a$pars)
    testthat::expect_identical(names(se), a$pars)
    testthat::expect_equal(unname(se[4]), 0.2)
    testthat::expect_true(all(is.na(se[-4]) & !is.nan(se[-4])))
    for (bad in list(NULL, data.frame(other = 1), data.frame(std_error = 'bad'), data.frame(std_error = factor('0.2')), matrix(1))) {
      fit$tab <- bad
      testthat::expect_identical(unname(fun(fit, a$pars)), rep(NA_real_, length(a$pars)))
    }
    for (bad in list(NA_character_, '', 1, c('mu:x', 'mu:x'), matrix('mu:x'))) testthat::expect_error(fun(fit, bad), 'parameter')
  }
})

testthat::test_that('wave13b Student grid truth and bootstrap helpers enforce dimensions and domains', {
  a <- w13_case(3L)
  grid <- data.frame(x = c(-1, 0, 1), z = c(0, 1, 2), w = c(1, 0, -1))
  g <- w13$phase18_student_shape_grid_truth(a$truth, grid)
  testthat::expect_equal(g$mu, 0.25 + 0.55 * grid$x)
  testthat::expect_equal(g$sigma, exp(log(0.65) + 0.25 * grid$z))
  testthat::expect_equal(g$nu, 2 + exp(log(6) + 0.35 * grid$w))
  for (bad in list(NULL, grid[0, ], grid['x'], as.matrix(grid), cbind(grid, nu = 1))) testthat::expect_error(w13$phase18_student_shape_grid_truth(a$truth, bad), 'grid')
  for (nm in names(grid)) {
    bad <- grid
    bad[[nm]][1] <- Inf
    testthat::expect_error(w13$phase18_student_shape_grid_truth(a$truth, bad), 'grid')
  }
  bad <- grid
  names(bad)[3] <- 'x'
  testthat::expect_error(w13$phase18_student_shape_grid_truth(a$truth, bad), 'grid')
  bad <- grid
  bad$w <- -1e5
  testthat::expect_error(w13$phase18_student_shape_grid_truth(a$truth, bad), 'nu')
  stat <- w13$phase18_student_shape_bootstrap_statistic(a$fit)
  testthat::expect_identical(names(stat), a$pars)
  a$fit$coefs$nu['w'] <- -Inf
  testthat::expect_identical(unname(w13$phase18_student_shape_bootstrap_statistic(a$fit)['nu:w']), NA_real_)
  refit <- w13$phase18_student_shape_bootstrap_refit(a$data)
  testthat::expect_error(refit(a$fit, list(sim_1 = 1), 1L), 'simulated response')
  testthat::expect_error(refit(a$fit, list(sim_1 = rep(Inf, 12)), 1L), 'simulated response')
  testthat::expect_error(refit(a$fit, list(sim_1 = 1:12), 0L), 'index')
  testthat::expect_error(refit(a$fit, list(sim_1 = 1:12, sim_1 = 1:12), 1L), 'simulations')
})

testthat::test_that('wave13b Student interval controls and diagnostics are guarded', {
  a <- w13_case(3L)
  args <- list(fit = a$fit, truth = a$data)
  for (nm in c('profile_level', 'bootstrap_level')) {
    for (bad in c(w13_bad_scalar, list(0, 1, -1, 1.1))) testthat::expect_error(w13_call(a$summarise, args, nm, bad), nm)
  }
  for (nm in c('bootstrap_nsim', 'bootstrap_cores', 'bootstrap_seed')) {
    for (bad in list(-1, 0.5, Inf, NaN, 2^31, matrix(2), '1', TRUE)) testthat::expect_error(w13_call(a$summarise, args, nm, bad), nm)
  }
  testthat::expect_error(a$summarise(a$fit, a$data, bootstrap_cores = 0), 'bootstrap_cores')
  testthat::expect_error(a$summarise(a$fit, a$data, bootstrap_backend = 'invalid'), 'bootstrap_backend')
  for (bad in list('unknown', c('mu:x', 'mu:x'), NA_character_, matrix('mu:x'), 1)) testthat::expect_error(a$summarise(a$fit, a$data, profile_parameters = bad), 'profile_parameters')
  for (bad in list(1, list(1), data.frame(ystep = 1), list(ystep = 0), list(ystep = Inf), list(ystep = 1, ystep = 2))) testthat::expect_error(a$summarise(a$fit, a$data, profile_args = bad), 'profile_args')
  roll <- w13$phase18_student_shape_diagnostic_rollup
  testthat::expect_identical(roll(character()), 'unavailable')
  testthat::expect_identical(roll(NA_character_), 'unavailable')
  testthat::expect_identical(roll(c('ok', 'note', 'warning', 'error')), 'error')
  testthat::expect_identical(roll(c('ok', 'note', 'warning')), 'warning')
  testthat::expect_identical(roll(c('ok', 'note')), 'note')
  testthat::expect_identical(roll('ok'), 'ok')
  d <- data.frame(check = c('student_nu', 'positive_scale'), status = c('warning', 'ok'), message = c('near boundary', 'fine'), value = c(2.1, 1))
  testthat::expect_identical(w13$phase18_student_shape_diagnostic_row(d, 'student_nu')$value, '2.1')
  testthat::expect_identical(w13$phase18_student_shape_diagnostic_row(d, 'other')$status, 'missing')
  testthat::expect_identical(w13$phase18_student_shape_diagnostic_message(d), 'student_nu: near boundary')
  testthat::expect_error(w13$phase18_student_shape_diagnostic_row(data.frame(x = 1), 'student_nu'), 'diagnostics')
  env <- new.env(parent = w13)
  attach_status <- w13$phase18_student_shape_attach_status
  environment(attach_status) <- env
  env$check_drm <- function(fit) d
  out <- attach_status(data.frame(parameter = 'nu:w'), a$fit)
  testthat::expect_identical(out$student_nu_status, 'warning')
  testthat::expect_identical(out$fit_diagnostic_status, 'warning')
  env$check_drm <- function(fit) stop('unavailable')
  out <- attach_status(data.frame(parameter = 'nu:w'), a$fit)
  testthat::expect_identical(out$fit_diagnostic_status, 'unavailable')
  testthat::expect_identical(out$student_nu_message, NA_character_)
})
