wave12b_source <- function() {
  env <- new.env(parent = environment(wave12b_source))
  paths <- c(
    'sim/R/sim_registry.R', 'sim/R/sim_utils.R', 'sim/R/sim_runner.R',
    'sim/R/sim_aggregate.R', 'sim/R/sim_uncertainty.R', 'sim/R/sim_bootstrap.R',
    'sim/dgp/sim_dgp_proportion_fixed_effect.R',
    'sim/fit/sim_summarise_proportion_fixed_effect.R',
    'sim/dgp/sim_dgp_zero_one_beta_fixed_effect.R',
    'sim/fit/sim_summarise_zero_one_beta_fixed_effect.R',
    'sim/dgp/sim_dgp_skew_normal_fixed_effect.R',
    'sim/fit/sim_summarise_skew_normal_fixed_effect.R'
  )
  for (path in paths) {
    source(system.file(path, package = 'drmTMB', mustWork = TRUE), local = env)
  }
  env
}

wave12b_env <- wave12b_source()

# Register a dedicated first-dispatch class. No real drmTMB method is needed.
wave12b_register <- function() {
  methods <- list(
    coef = function(object, dpar = 'mu', ...) object$blocks[[dpar]],
    AIC = function(object, ..., k = 2) -2 * object$ll + k * object$df,
    BIC = function(object, ...) -2 * object$ll + log(object$size) * object$df,
    logLik = function(object, ...) structure(object$ll, df = object$df, nobs = object$size, class = 'logLik'),
    nobs = function(object, ...) object$size,
    vcov = function(object, ...) object$covariance,
    summary = function(object, ...) {
      if (isTRUE(object$summary_error)) stop('Unavailable coefficient table')
      list(coefficients = object$table)
    }
  )
  for (generic in names(methods)) {
    ns <- if (generic == 'summary') baseenv() else asNamespace('stats')
    registerS3method(generic, 'wave12b_mock_fit', methods[[generic]], envir = ns)
  }
}
wave12b_register()

wave12b_fit <- function(dat) {
  truth <- attr(dat, 'truth', exact = TRUE)
  keys <- grep('^beta_', names(truth), value = TRUE)
  blocks <- truth[keys]
  names(blocks) <- sub('^beta_', '', keys)
  blocks <- lapply(blocks, function(b) b + 0.125)
  parameters <- unlist(lapply(names(blocks), function(key) {
    paste0(key, ':', names(blocks[[key]]))
  }), use.names = FALSE)
  covariance <- diag(0.04, length(parameters))
  dimnames(covariance) <- list(parameters, parameters)
  structure(list(
    blocks = blocks, opt = list(convergence = 0L), sdr = list(pdHess = TRUE),
    size = nrow(dat), ll = -10, df = length(parameters), covariance = covariance,
    table = data.frame(std_error = rep(0.2, length(parameters)), row.names = parameters)
  ), class = c('wave12b_mock_fit', 'drmTMB'))
}

wave12b_cases <- function() {
  e <- wave12b_env
  list(
    list(dgp = e$phase18_dgp_proportion_fe, conditions = e$phase18_proportion_fe_conditions,
         summarise = e$phase18_summarise_proportion_fe_fit,
         se = e$phase18_proportion_fe_fixed_effect_se, rho = 'rho_xz', rows = 4L),
    list(dgp = e$phase18_dgp_zero_one_beta_fe, conditions = e$phase18_zero_one_beta_fe_conditions,
         summarise = e$phase18_summarise_zero_one_beta_fe_fit,
         se = e$phase18_zero_one_beta_fe_fixed_effect_se, rho = 'rho_xz', rows = 8L),
    list(dgp = e$phase18_dgp_skew_normal_fe, conditions = e$phase18_skew_normal_fe_conditions,
         summarise = e$phase18_summarise_skew_normal_fe_fit,
         se = e$phase18_skew_normal_fe_fixed_effect_se, rho = 'rho_xw', rows = 6L)
  )
}

test_that('wave12b condition grids preserve ordering, expansion and integer counts', {
  e <- wave12b_env
  p <- e$phase18_proportion_fe_conditions()
  z <- e$phase18_zero_one_beta_fe_conditions()
  s <- e$phase18_skew_normal_fe_conditions()
  expect_equal(nrow(p), 48L)
  expect_equal(nrow(z), 32L)
  expect_equal(nrow(s), 32L)
  expect_identical(names(p), c('family', 'n', 'trial_min', 'trial_max',
    'beta_mu_intercept', 'beta_mu_x', 'beta_sigma_intercept', 'beta_sigma_z', 'rho_xz'))
  expect_true(all(is.na(p$trial_min[p$family == 'beta'])))
  expect_true(all(p$trial_max[p$family == 'beta_binomial'] >= p$trial_min[p$family == 'beta_binomial']))
  expect_equal(unique(z$beta_coi_v), -0.35)
  expect_equal(unique(s$beta_sigma_intercept), log(0.7))
  for (case in wave12b_cases()) {
    expect_type(case$conditions()$n, 'integer')
    for (bad in list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, 0, -1, 1.25,
                     TRUE, '3', matrix(3), .Machine$integer.max + 1)) {
      expect_error(case$conditions(n = bad), 'n')
    }
    for (bad in list(NA_real_, NaN, Inf, 1.1, -1.1, TRUE, '0', numeric(), matrix(0))) {
      expect_error(do.call(case$conditions, setNames(list(bad), case$rho)), case$rho)
    }
    expect_error(case$conditions(beta_mu_intercept = 1:2), 'beta_mu_intercept')
    expect_error(case$conditions(beta_mu_x = FALSE), 'beta_mu_x')
    expect_error(case$conditions(beta_sigma_intercept = Inf), 'beta_sigma_intercept')
  }
  expect_error(e$phase18_proportion_fe_conditions(beta_sigma_z = matrix(0)), 'beta_sigma_z')
  expect_error(e$phase18_zero_one_beta_fe_conditions(beta_sigma_z = NaN), 'beta_sigma_z')
  expect_error(e$phase18_zero_one_beta_fe_conditions(beta_zoi_intercept = character()), 'beta_zoi_intercept')
  expect_error(e$phase18_zero_one_beta_fe_conditions(beta_zoi_w = 1:2), 'beta_zoi_w')
  expect_error(e$phase18_zero_one_beta_fe_conditions(beta_coi_intercept = NA_real_), 'beta_coi_intercept')
  expect_error(e$phase18_zero_one_beta_fe_conditions(beta_coi_v = TRUE), 'beta_coi_v')
  expect_error(e$phase18_skew_normal_fe_conditions(nu_intercept = numeric()), 'nu_intercept')
  expect_error(e$phase18_skew_normal_fe_conditions(nu_slope = '0'), 'nu_slope')
  expect_error(e$phase18_skew_normal_fe_conditions(sigma_slope = Inf), 'sigma_slope')
  expect_error(e$phase18_skew_normal_fe_conditions(beta_sigma_intercept = 1000), 'sigma')
})

test_that('wave12b family and paired trial guards reject coercion and singleton sampling errors', {
  e <- wave12b_env
  family <- e$phase18_proportion_fe_family
  trials <- e$phase18_assert_trial_range
  grid <- e$phase18_proportion_fe_conditions
  dgp <- e$phase18_dgp_proportion_fe
  expect_identical(family(c('beta', 'beta'), TRUE), 'beta')
  expect_identical(family(c('beta_binomial', 'beta'), TRUE), c('beta_binomial', 'beta'))
  for (bad in list(NULL, 1, TRUE, character(), '', NA_character_, 'binomial',
                   matrix('beta'), c('beta', 'beta_binomial'))) {
    expect_error(family(bad), 'family')
  }
  for (bad in list(NA, 1, 'yes', c(TRUE, FALSE), matrix(TRUE))) {
    expect_error(family('beta', bad), 'several.ok')
  }
  expect_error(grid(trial_min = 1L, trial_max = 1:2), 'same length')
  expect_error(grid(trial_min = 5, trial_max = 4), 'positive integer ranges')
  expect_error(trials(4, 3), 'one positive integer range')
  expect_true(trials(1, 1))
  for (bad in list(NA_integer_, NaN, Inf, -Inf, 0, -1, 1.2, TRUE, '2', matrix(2),
                   numeric(), .Machine$integer.max + 1)) {
    expect_error(trials(bad, 10), 'trial_min')
    expect_error(trials(1, bad), 'trial_max')
    expect_error(grid(trial_min = bad, trial_max = bad), 'positive integer ranges')
  }
  expect_error(trials(1:2, 3), 'one positive integer range')
  expect_error(dgp(5, 'beta_binomial', trial_min = 1.5), 'trial_min')
  expect_error(dgp(5, 'beta', trial_min = NA_integer_), 'trial_min')
  fixed <- dgp(30, 'beta_binomial', trial_min = 9L, trial_max = 9L, seed = 11L)
  expect_identical(fixed$trials, rep(9L, 30))
  expect_equal(fixed$success + fixed$failure, fixed$trials)
  expect_equal(fixed$observed_prop, fixed$success / fixed$trials)
  expect_true(all(fixed$latent_p >= 0 & fixed$latent_p <= 1))
  continuous <- dgp(8, 'beta', trial_min = NA_integer_, trial_max = NA_integer_, seed = 12L)
  expect_identical(continuous, dgp(8, seed = 12L))
  expect_identical(attr(continuous, 'truth')$family, 'beta')
  expect_error(dgp(8, family = c('beta', 'beta_binomial')), 'family')
})

test_that('wave12b DGP inputs are validated before simulation and seeds are reproducible', {
  for (case in wave12b_cases()) {
    dgp <- case$dgp
    expect_error(dgp(), 'n')
    for (bad in list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, 0, -2, 2.1, TRUE,
                     '5', matrix(5), 1:2, .Machine$integer.max + 1)) {
      expect_error(dgp(bad), 'n')
    }
    for (bad in list(NA_real_, NaN, Inf, -Inf, -1, 2.5, TRUE, '2', 1:2, matrix(2),
                     .Machine$integer.max + 1)) {
      expect_error(dgp(5, seed = bad), 'seed')
    }
    for (bad in list(FALSE, '1', 0, -1, 1.5, Inf, NaN, 1:2, matrix(1))) {
      expect_error(dgp(5, replicate = bad), 'replicate')
    }
    for (bad in list(1, FALSE, '', ' ', c('a', 'b'), matrix('a'))) {
      expect_error(dgp(5, cell_id = bad), 'cell_id')
    }
    for (bad in list(NA_real_, NaN, Inf, -Inf, 1.2, TRUE, '0', c(0, 0.1), matrix(0))) {
      expect_error(do.call(dgp, c(list(n = 5), setNames(list(bad), case$rho))), case$rho)
    }
    for (bad in list(c(1, NA_real_), c(1, Inf), c(TRUE, FALSE), c('1', '2'),
                     matrix(1:2), 1, 1:3, c(a = 1, x = 2), c(x = 1, x = 2))) {
      expect_error(dgp(5, beta_mu = bad), 'beta_mu')
    }
    expect_error(dgp(5, beta_sigma = c('(Intercept)' = 0, z = NaN)), 'beta_sigma')
    expect_error(dgp(5, beta_sigma = c('(Intercept)' = 1000, z = 0), seed = 20L), 'sigma')
    expect_error(dgp(5, beta_sigma = c('(Intercept)' = -1000, z = 0), seed = 20L), 'sigma')
    a <- dgp(24L, seed = 33L, cell_id = 'cell-A', replicate = 2L)
    b <- dgp(24L, seed = 33L, cell_id = 'cell-A', replicate = 2L)
    expect_identical(a, b)
    expect_equal(nrow(a), 24L)
    expect_identical(unique(a$cell_id), 'cell-A')
    expect_identical(unique(a$replicate), 2L)
    expect_equal(attr(a, 'truth')$n, 24L)
    expect_true(all(is.finite(a$sigma) & a$sigma > 0))
  }
})

test_that('wave12b beta means, precision, shapes and boundary mixture retain their formulas', {
  e <- wave12b_env
  for (dgp in list(e$phase18_dgp_proportion_fe, e$phase18_dgp_zero_one_beta_fe)) {
    dat <- dgp(100, seed = 42L)
    expect_equal(dat$mu, stats::plogis(dat$eta_mu))
    expect_equal(dat$sigma, exp(dat$eta_sigma))
    expect_equal(dat$phi, 1 / dat$sigma^2)
    expect_equal(dat$alpha, dat$mu * dat$phi)
    expect_equal(dat$beta_shape, (1 - dat$mu) * dat$phi)
    expect_true(all(dat$prop >= 0 & dat$prop <= 1))
    expect_error(dgp(5, beta_mu = c('(Intercept)' = 1000, x = 0), seed = 2L), 'beta_mu')
    expect_error(dgp(5, beta_sigma = c('(Intercept)' = 400, z = 0), seed = 2L), 'precision')
    expect_error(dgp(5, beta_mu = c('(Intercept)' = -700, x = 0),
                     beta_sigma = c('(Intercept)' = 100, z = 0), seed = 2L), 'shape')
  }
  zob <- e$phase18_dgp_zero_one_beta_fe
  dat <- zob(200, seed = 7L)
  expect_equal(dat$response_mean, (1 - dat$zoi) * dat$mu + dat$zoi * dat$coi)
  expect_equal(dat$zoi, stats::plogis(dat$eta_zoi))
  expect_equal(dat$coi, stats::plogis(dat$eta_coi))
  expect_true(any(dat$prop == 0))
  expect_true(any(dat$prop == 1))
  expect_true(any(dat$prop > 0 & dat$prop < 1))
  expect_error(zob(8, beta_zoi = c('(Intercept)' = 0, w = Inf)), 'beta_zoi')
  expect_error(zob(8, beta_coi = matrix(c(0, 1))), 'beta_coi')
  expect_error(zob(8, beta_zoi = c('(Intercept)' = 1, v = 2)), 'beta_zoi')
  expect_error(zob(8, beta_coi = c('(Intercept)' = 1, w = 2)), 'beta_coi')
  expect_error(zob(100, beta_zoi = c('(Intercept)' = 1e308, w = 1e308), seed = 7L), 'beta_zoi')
  expect_error(zob(100, beta_coi = c('(Intercept)' = 1e308, v = 1e308), seed = 7L), 'beta_coi')
})

test_that('wave12b skew conversion validates inputs and recovers public moments', {
  e <- wave12b_env
  native <- e$phase18_skew_normal_fe_public_to_native
  normal <- native(0, 2, 0)
  expect_equal(normal, list(xi = 0, omega = 2, delta = 0))
  expect_equal(native(0, 1, c(-1e300, 1e300))$delta, c(-1, 1))
  expect_equal(length(native(1:3, 1, 0)$xi), 3L)
  expect_error(native(1:2, 1:3, 0), 'equal lengths')
  expect_error(native(0, 0, 0), 'sigma')
  expect_error(native(0, -1, 0), 'sigma')
  expect_error(native(0, .Machine$double.xmax, 10), 'native')
  expect_error(native(0, 1), 'nu')
  for (bad in list(NA_real_, NaN, Inf, -Inf, '1', TRUE, numeric(), matrix(1))) {
    expect_error(native(bad, 1, 0), 'mu')
    expect_error(native(0, bad, 0), 'sigma')
    expect_error(native(0, 1, bad), 'nu')
  }
  expect_error(e$phase18_dgp_skew_normal_fe(10, beta_nu = c('(Intercept)' = 0, w = Inf)), 'beta_nu')
  dat <- e$phase18_dgp_skew_normal_fe(60L, seed = 20260617L)
  expect_equal(dat$native_xi + dat$native_omega * dat$native_delta * sqrt(2 / pi), dat$mu, tolerance = 1e-12)
  expect_equal(dat$native_omega * sqrt(1 - 2 * dat$native_delta^2 / pi), dat$sigma, tolerance = 1e-12)
  expect_equal(dat$nu, dat$eta_nu)
  expect_true(all(is.finite(dat$y)))
})

test_that('wave12b mock generics dispatch independently of drmTMB internals', {
  fit <- wave12b_fit(wave12b_env$phase18_dgp_proportion_fe(12L, seed = 1L))
  expect_identical(class(fit)[1], 'wave12b_mock_fit')
  expect_equal(stats::coef(fit, dpar = 'mu'), fit$blocks$mu)
  expect_equal(stats::AIC(fit), 28)
  expect_equal(stats::BIC(fit), 20 + 4 * log(12))
  expect_equal(as.numeric(stats::logLik(fit)), -10)
  expect_equal(stats::nobs(fit), 12L)
  expect_equal(stats::vcov(fit), fit$covariance)
  expect_identical(summary(fit)$coefficients, fit$table)
})

test_that('wave12b summaries preserve parameter ordering and valid failure diagnostics', {
  for (case in wave12b_cases()) {
    dat <- case$dgp(24L, seed = 8L)
    fit <- wave12b_fit(dat)
    truth <- attr(dat, 'truth')
    out <- case$summarise(fit, dat, cell_id = 'abc', replicate = 3L,
                          elapsed = 0.25, warnings = c('first', 'second'))
    expect_equal(nrow(out), case$rows)
    expect_identical(out$parameter, row.names(fit$table))
    expect_equal(out$error, rep(0.125, case$rows))
    expect_equal(out$estimate, out$truth + 0.125)
    expect_equal(out$std.error, rep(0.2, case$rows))
    expect_true(all(out$converged & out$pdHess))
    expect_equal(unique(out$nobs), 24L)
    expect_identical(unique(out$cell_id), 'abc')
    expect_identical(unique(out$replicate), 3L)
    expect_identical(unique(out$warning_count), 2L)
    expect_identical(unique(out$warnings), 'first | second')
    expect_equal(unique(out$elapsed), 0.25)
    direct <- case$summarise(fit, truth)
    expect_identical(direct$parameter, out$parameter)
    expect_true(all(is.na(direct$elapsed)))
    expect_true(all(is.na(direct$cell_id)))
    expect_true(all(direct$warnings == ''))
    fit$opt$convergence <- 1L
    fit$sdr$pdHess <- FALSE
    fit$summary_error <- TRUE
    failed <- case$summarise(fit, dat)
    expect_false(any(failed$converged))
    expect_false(any(failed$pdHess))
    expect_true(all(is.na(failed$std.error)))
    expect_equal(nrow(failed), case$rows)
    fit$summary_error <- FALSE
    fit$blocks <- lapply(fit$blocks, rev)
    expect_equal(case$summarise(fit, dat)$estimate, out$estimate)
  }
  e <- wave12b_env
  binomial <- e$phase18_dgp_proportion_fe(20L, 'beta_binomial', seed = 9L)
  expect_identical(unique(e$phase18_summarise_proportion_fe_fit(wave12b_fit(binomial), binomial)$family), 'beta_binomial')
})

test_that('wave12b failed-fit summaries distinguish unavailable and malformed Hessian metadata', {
  for (case in wave12b_cases()) {
    dat <- case$dgp(20L, seed = 3L)
    fit <- wave12b_fit(dat)
    fit$opt$convergence <- 1L
    fit$summary_error <- TRUE
    for (sdr in list(NULL, list(), list(pdHess = NULL), list(pdHess = NA))) {
      failed <- fit
      failed['sdr'] <- list(sdr)
      out <- case$summarise(failed, dat)
      expect_identical(out$pdHess, rep(FALSE, case$rows))
      expect_identical(out$converged, rep(FALSE, case$rows))
      expect_equal(out$estimate, out$truth + 0.125)
      expect_true(all(is.na(out$std.error)))
    }
    failed <- fit
    failed$sdr <- NULL
    expect_identical(case$summarise(failed, dat)$pdHess, rep(FALSE, case$rows))
    for (bad in list(1, 'invalid', data.frame(pdHess = TRUE))) {
      broken <- fit
      broken$sdr <- bad
      expect_error(case$summarise(broken, dat), 'sdr')
    }
    broken <- fit
    broken$extra <- list(pdHess = FALSE)
    names(broken)[names(broken) == 'extra'] <- 'sdr'
    expect_error(case$summarise(broken, dat), 'sdr')
    broken <- fit
    broken$sdr <- list(pdHess = NULL, pdHess = TRUE)
    expect_error(case$summarise(broken, dat), 'pdHess')
    for (bad in list(1, NA_real_, 'TRUE', logical(), c(TRUE, FALSE), matrix(TRUE))) {
      broken <- fit
      broken$sdr <- list(pdHess = bad)
      expect_error(case$summarise(broken, dat), 'pdHess')
    }
  }
})

test_that('wave12b failed-fit summaries retain finite coefficients in every distributional block', {
  for (case in wave12b_cases()) {
    dat <- case$dgp(20L, seed = 3L)
    fit <- wave12b_fit(dat)
    baseline <- case$summarise(fit, dat)
    fit$opt$convergence <- 1L
    fit['sdr'] <- list(NULL)
    for (dpar in names(fit$blocks)) {
      for (term in names(fit$blocks[[dpar]])) {
        affected <- baseline$parameter == paste0(dpar, ':', term)
        expect_equal(sum(affected), 1L)
        for (value in c(NA_real_, NaN, Inf, -Inf)) {
          failed <- fit
          failed$blocks[[dpar]][term] <- value
          out <- case$summarise(failed, dat)
          expect_identical(out$parameter, baseline$parameter)
          expect_identical(out$pdHess, rep(FALSE, case$rows))
          expect_identical(out$estimate[affected], NA_real_)
          expect_identical(out$error[affected], NA_real_)
          expect_identical(out$estimate[!affected], baseline$estimate[!affected])
          expect_identical(out$error[!affected], baseline$error[!affected])
        }
      }
      b <- fit$blocks[[dpar]]
      for (bad in list(NULL, unname(b), b[-1L], c(b, b[1L]),
                       structure(b, class = 'invalid'), matrix(b), as.character(b))) {
        broken <- fit
        broken$blocks[[dpar]] <- bad
        expect_error(case$summarise(broken, dat), dpar)
      }
    }
    truth <- attr(dat, 'truth')
    truth$beta_mu['x'] <- -.Machine$double.xmax
    fit$blocks$mu['x'] <- .Machine$double.xmax
    out <- case$summarise(fit, truth)
    expect_identical(out$estimate[out$parameter == 'mu:x'], .Machine$double.xmax)
    expect_identical(out$error[out$parameter == 'mu:x'], NA_real_)
  }
})

test_that('wave12b summaries reject bad truth, fit records and non-scalar metadata', {
  for (case in wave12b_cases()) {
    dat <- case$dgp(20L, seed = 3L)
    truth <- attr(dat, 'truth')
    fit <- wave12b_fit(dat)
    summarise <- case$summarise
    expect_error(summarise(fit), 'truth')
    expect_error(summarise(truth = truth), 'fit')
    for (bad in list(NULL, FALSE, 'truth', list(), list(surface = 'other'), data.frame(x = 1))) {
      expect_error(summarise(fit, bad), 'truth')
    }
    expect_error(summarise(fit, dat[FALSE, , drop = FALSE]), 'truth')
    for (bad in list(NULL, FALSE, 1, list(), data.frame(x = 1))) {
      expect_error(summarise(bad, truth), 'fit')
    }
    for (bad in list(NULL, c(1, 2), c(a = 0, x = 1), c('(Intercept)' = Inf, x = 1),
                     c('(Intercept)' = TRUE, x = FALSE), matrix(1:2))) {
      broken <- truth
      broken$beta_mu <- bad
      expect_error(summarise(fit, broken), 'beta_mu')
    }
    broken <- truth
    broken$n <- 0L
    expect_error(summarise(fit, broken), 'n')
    broken <- truth
    broken[[case$rho]] <- 1.5
    expect_error(summarise(fit, broken), case$rho)
    for (bad in list(TRUE, -1, NaN, Inf, '1', 1:2, matrix(1))) {
      expect_error(summarise(fit, truth, elapsed = bad), 'elapsed')
    }
    for (bad in list(NA_character_, 1, list('w'), matrix('w'))) {
      expect_error(summarise(fit, truth, warnings = bad), 'warnings')
    }
    expect_error(summarise(fit, truth, cell_id = 3), 'cell_id')
    expect_error(summarise(fit, truth, replicate = 1.5), 'replicate')
    broken <- fit
    broken$opt <- 'invalid'
    expect_error(summarise(broken, truth), 'opt')
    broken <- fit
    broken$sdr <- 1
    expect_error(summarise(broken, truth), 'sdr')
    for (bad in list(NULL, TRUE, 0.5, Inf, NA_real_, matrix(0))) {
      broken <- fit
      broken$opt$convergence <- bad
      expect_error(summarise(broken, truth), 'convergence')
    }
    for (bad in list(1, 'TRUE', c(TRUE, TRUE), matrix(TRUE))) {
      broken <- fit
      broken$sdr$pdHess <- bad
      expect_error(summarise(broken, truth), 'pdHess')
    }
    for (bad in list(0, -1, 1.5, TRUE, Inf, NA_real_, matrix(5))) {
      broken <- fit
      broken$size <- bad
      expect_error(summarise(broken, truth), 'nobs')
    }
    for (bad in list(NULL, c(1, 2), c(a = 1, x = 2), c(x = 1, x = 2),
                     matrix(1:2), c('(Intercept)' = '1', x = '2'))) {
      broken <- fit
      broken$blocks$mu <- bad
      expect_error(summarise(broken, truth), 'mu')
    }
  }
})

test_that('wave12b unavailable and malformed SEs remain named numeric missing values', {
  for (case in wave12b_cases()) {
    fit <- wave12b_fit(case$dgp(15L, seed = 4L))
    se <- case$se
    wanted <- c('mu:x', 'mu:(Intercept)', 'unknown')
    expect_identical(se(fit, wanted), setNames(c(0.2, 0.2, NA_real_), wanted))
    expect_error(se(NULL, wanted), 'fit')
    expect_error(se(fit), 'parameter')
    for (bad in list(NULL, character(), NA_character_, '', ' ', TRUE, 1, matrix('mu:x'))) {
      expect_error(se(fit, bad), 'parameter')
    }
    for (bad in list(NULL, data.frame(), data.frame(other = 1),
                     data.frame(std_error = 'bad', row.names = 'mu:x'),
                     data.frame(std_error = TRUE, row.names = 'mu:x'))) {
      broken <- fit
      broken$table <- bad
      expect_identical(se(broken, wanted), setNames(rep(NA_real_, 3), wanted))
    }
    for (bad in list(NA_real_, NaN, Inf, -Inf, -0.1)) {
      broken <- fit
      broken$table['mu:x', 'std_error'] <- bad
      expect_identical(se(broken, wanted), setNames(c(NA_real_, 0.2, NA_real_), wanted))
    }
    fit$table['mu:x', 'std_error'] <- 0
    expect_identical(unname(se(fit, 'mu:x')), 0)
    fit$summary_error <- TRUE
    expect_true(all(is.na(se(fit, wanted))))
  }
})

test_that('wave12b surface-specific truth fields are checked exactly', {
  e <- wave12b_env
  p <- e$phase18_dgp_proportion_fe(20L, 'beta_binomial', seed = 6L)
  fit <- wave12b_fit(p)
  truth <- attr(p, 'truth')
  truth$family <- 'invalid'
  expect_error(e$phase18_summarise_proportion_fe_fit(fit, truth), 'family')
  truth <- attr(p, 'truth')
  truth$trial_max <- 1L
  expect_error(e$phase18_summarise_proportion_fe_fit(fit, truth), 'trial_max')
  z <- e$phase18_dgp_zero_one_beta_fe(20L, seed = 6L)
  fit <- wave12b_fit(z)
  for (key in c('beta_sigma', 'beta_zoi', 'beta_coi')) {
    truth <- attr(z, 'truth')
    truth[[key]] <- NULL
    expect_error(e$phase18_summarise_zero_one_beta_fe_fit(fit, truth), key)
  }
  s <- e$phase18_dgp_skew_normal_fe(20L, seed = 6L)
  fit <- wave12b_fit(s)
  for (key in c('beta_nu', 'beta_sigma', 'sigma_baseline', 'nu_baseline', 'rho_xw', 'n')) {
    truth <- attr(s, 'truth')
    truth[[key]] <- NULL
    expect_error(e$phase18_summarise_skew_normal_fe_fit(fit, truth), key)
  }
  truth <- attr(s, 'truth')
  truth$sigma_baseline <- 0
  expect_error(e$phase18_summarise_skew_normal_fe_fit(fit, truth), 'sigma_baseline')
})

test_that('wave12b skew grid handles registry duplication without accepting ambiguous predictors', {
  e <- wave12b_env
  dat <- e$phase18_dgp_skew_normal_fe(15L, seed = 5L)
  truth <- attr(dat, 'truth')
  grid_truth <- e$phase18_skew_normal_fe_grid_truth
  grid <- data.frame(x = c(-1, 0, 1), z = c(1, 0, -1), w = c(-1, 1, 0),
                     cell_id = 'a', cell_id = 'b', check.names = FALSE)
  out <- grid_truth(truth, grid)
  expect_equal(nrow(out), 3L)
  expect_equal(out$mu, 0.2 + 0.4 * grid$x)
  expect_equal(out$sigma, exp(log(0.7) + 0.2 * grid$z))
  expect_equal(out$nu, 1.2 + 0.35 * grid$w)
  expect_error(grid_truth(NULL, grid), 'skew-normal fixed-effect truth object')
  expect_error(grid_truth(truth, list(x = 1, z = 1, w = 1)), 'grid')
  expect_error(grid_truth(truth, data.frame(x = 1)), 'must contain z, w')
  expect_error(grid_truth(truth, grid[FALSE, ]), 'row')
  ambiguous <- grid
  names(ambiguous)[4] <- 'x'
  expect_error(grid_truth(truth, ambiguous), 'exactly one x')
  for (key in c('x', 'z', 'w')) {
    for (bad in list(c(1, NA, 1), c(1, Inf, 1), rep(TRUE, 3), rep('1', 3), matrix(1:3))) {
      broken <- grid
      broken[[key]] <- bad
      expect_error(grid_truth(truth, broken), key)
    }
  }
  broken <- grid
  broken$z <- rep(1e10, 3)
  expect_error(grid_truth(truth, broken), 'sigma')
})

test_that('wave12b skew bootstrap and profile controls fail before any expensive work', {
  e <- wave12b_env
  dat <- e$phase18_dgp_skew_normal_fe(12L, seed = 4L)
  fit <- wave12b_fit(dat)
  summarise <- e$phase18_summarise_skew_normal_fe_fit
  statistic <- e$phase18_skew_normal_fe_bootstrap_statistic
  refit <- e$phase18_skew_normal_fe_bootstrap_refit
  stats <- statistic(fit)
  expect_identical(names(stats), row.names(fit$table))
  expect_equal(unname(stats), summarise(fit, dat)$estimate)
  expect_error(statistic(NULL), 'fit')
  broken <- fit
  broken$blocks$nu[1] <- Inf
  expect_error(statistic(broken), 'nu')
  for (bad in list(0, 1, -1, 1.1, NA_real_, NaN, Inf, TRUE, '0.9', matrix(0.9), c(0.8, 0.9))) {
    expect_error(summarise(fit, dat, profile_level = bad), 'profile_level')
    expect_error(summarise(fit, dat, bootstrap_level = bad), 'bootstrap_level')
  }
  for (bad in list(-1, 1.5, TRUE, '1', Inf, NaN, NA_real_, matrix(1), 1:2)) {
    expect_error(summarise(fit, dat, bootstrap_nsim = bad), 'bootstrap_nsim')
    expect_error(summarise(fit, dat, bootstrap_cores = bad), 'bootstrap_cores')
    expect_error(summarise(fit, dat, bootstrap_seed = bad), 'bootstrap_seed')
  }
  expect_error(summarise(fit, dat, bootstrap_cores = 0), 'bootstrap_cores')
  for (bad in list('invalid', '', NA_character_, TRUE, matrix('none'), c('none', 'snow'))) {
    expect_error(summarise(fit, dat, bootstrap_backend = bad), 'bootstrap_backend')
  }
  for (bad in list('other', NA_character_, c('mu:x', 'mu:x'), 1, matrix('mu:x'))) {
    expect_error(summarise(fit, dat, profile_parameters = bad), 'profile_parameters')
  }
  for (bad in list(1, list(1), data.frame(a = 1), list(a = 1, a = 2), list(ystep = 0),
                   list(ystep = NA_real_), list(ystep = TRUE))) {
    expect_error(summarise(fit, dat, profile_args = bad), 'profile_args')
  }
  expect_error(summarise(fit, attr(dat, 'truth'), bootstrap_nsim = 2L), 'data')
  expect_error(refit(NULL), 'data')
  expect_error(refit(dat[FALSE, ]), 'row')
  expect_error(refit(dat[c('x', 'z', 'w')]), 'y')
  broken <- dat
  broken$w[1] <- Inf
  expect_error(refit(broken), 'w')
  registry <- data.frame(dat, cell_id = 'registry', check.names = FALSE)
  callback <- refit(registry)
  expect_true(is.function(callback))
  for (bad in list(0, -1, 1.5, TRUE, NA_real_, Inf, matrix(1))) {
    expect_error(callback(fit, list(), bad), 'index')
  }
  expect_error(callback(fit, list(), 1), 'sim_1')
  expect_error(callback(fit, list(sim_1 = 1, sim_1 = 2), 1), 'sim_1')
  expect_error(callback(fit, list(sim_1 = rep(NA_real_, 12)), 1), 'sim_1')
  expect_error(callback(fit, list(sim_1 = matrix(1:12)), 1), 'sim_1')
  expect_error(callback(fit, list(sim_1 = 1:2), 1), 'one value per data row')
  expect_error(callback(NULL, list(sim_1 = 1:12), 1), 'fit')
})
