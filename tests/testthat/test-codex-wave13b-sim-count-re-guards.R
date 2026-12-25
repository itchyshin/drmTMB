wave13b <- new.env(parent = environment())
wave13b_source <- function(folder, file) {
  path <- testthat::test_path('..', '..', 'inst', 'sim', folder, file)
  if (!file.exists(path)) path <- system.file('sim', folder, file, package = 'drmTMB', mustWork = TRUE)
  sys.source(path, envir = wave13b)
}
for (file in c('sim_registry.R', 'sim_utils.R', 'sim_uncertainty.R', 'sim_bootstrap.R')) wave13b_source('R', file)
wave13b_models <- c('poisson_mu', 'nbinom2_mu', 'nbinom2_sigma')
for (model in wave13b_models) {
  wave13b_source('dgp', paste0('sim_dgp_', model, '_random_effect.R'))
  wave13b_source('fit', paste0('sim_summarise_', model, '_random_effect.R'))
}

wave13b$coef.wv13b_ft <- function(object, dpar, ...) object[[dpar]]
wave13b$nobs.wv13b_ft <- function(object, ...) object$n
wave13b$summary.wv13b_ft <- function(object, ...) {
  if (is.null(object$tab)) stop('No uncertainty')
  list(coefficients = object$tab)
}
wave13b$confint.wv13b_ft <- function(object, ...) {
  if (is.null(object$ci)) stop('Profile failed')
  object$ci
}
wave13b$profile_targets <- function(fit) fit$targets
wave13b$check_drm <- function(fit) fit$diagnostics

wave13b_case <- function(model) {
  dgp <- wave13b[[paste0('phase18_dgp_', model, '_re')]]
  conditions <- wave13b[[paste0('phase18_', model, '_re_conditions')]]
  summarise <- wave13b[[paste0('phase18_summarise_', model, '_re_fit')]]
  se <- wave13b[[paste0('phase18_', model, '_re_std_error')]]
  dat <- dgp(3L, 4L, seed = 42L)
  truth <- attr(dat, 'truth')
  part <- if (model == 'nbinom2_sigma') 'sigma' else 'mu'
  fit <- structure(list(mu = truth$beta_mu, sigma = truth$beta_sigma, sdpars = stats::setNames(list(truth$sd), part), opt = list(convergence = 0L), sdr = list(pdHess = TRUE), n = nrow(dat), tab = data.frame(std_error = c(0.1, 0.2), row.names = c('mu:x', 'mu:(Intercept)'))), class = c('wv13b_ft', 'drmTMB'))
  run <- function(f = fit, t = truth, ...) {
    args <- list(...)
    if (part == 'mu' && !'profile_random_sd' %in% names(args)) args$profile_random_sd <- FALSE
    do.call(summarise, c(list(fit = f, truth = t), args))
  }
  list(dgp = dgp, conditions = conditions, dat = dat, truth = truth, fit = fit, part = part, run = run, se = se)
}

wave13b_bad <- list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, TRUE, '1', factor('1'), matrix(1), array(1, 1L), structure(1, class = 'bad'), list(1))
wave13b_bad_names <- function(x) {
  wrong <- function(key) { names(x)[1L] <- key; x }
  list(unname(x), wrong(''), wrong('  '), wrong(NA_character_), wrong('other'), c(x, x[1L]), structure(x, class = 'bad'), matrix(x), stats::setNames(as.character(x), names(x)), stats::setNames(rep(TRUE, length(x)), names(x)))
}

test_that('count RE grids preserve defaults and validate before integer coercion', {
  for (model in wave13b_models) {
    a <- wave13b_case(model)
    grid <- a$conditions()
    expect_equal(nrow(grid), if (model == 'nbinom2_sigma') 32L else 4L)
    expect_type(grid$n_group, 'integer')
    expect_type(grid$n_per_group, 'integer')
    expect_equal(unique(a$conditions(n_group = c(1, 2))$n_group), 1:2)
    for (key in names(formals(a$conditions))) {
      for (bad in wave13b_bad) expect_error(do.call(a$conditions, stats::setNames(list(bad), key)))
      if (startsWith(key, 'beta_')) {
        expect_true(is.data.frame(do.call(a$conditions, stats::setNames(list(c(-1, 0)), key))))
      } else {
        for (bad in list(0, -1, c(1, 0))) expect_error(do.call(a$conditions, stats::setNames(list(bad), key)))
      }
      if (startsWith(key, 'n_')) {
        for (bad in list(1.1, c(1, 2.5), 2^31)) expect_error(do.call(a$conditions, stats::setNames(list(bad), key)))
      }
    }
    expect_error(a$conditions(n_group = 50000, n_per_group = 50000))
  }
})

test_that('count RE draws are reproducible and preserve metadata and truth', {
  for (model in wave13b_models) {
    a <- wave13b_case(model)
    expect_identical(a$dat, a$dgp(3L, 4L, seed = 42L))
    expect_equal(a$dat$mu, exp(a$dat$eta_mu))
    expect_true(all(a$dat$count >= 0 & is.finite(a$dat$count)))
    expect_equal(as.integer(table(a$dat$id)), rep(4L, 3L))
    expect_identical(a$truth$surface, paste0(model, '_random_effect'))
    expect_identical(a$dgp(3L, 4L, beta_mu = rev(a$truth$beta_mu), seed = 42L), a$dat)
    tiny <- a$dgp(1L, 1L, seed = 1L, cell_id = 'a', replicate = 1L)
    expect_equal(nrow(tiny), 1L)
    expect_identical(tiny$cell_id, 'a')
    expect_identical(tiny$replicate, 1L)
    expect_identical(tiny, a$dgp(1L, 1L, seed = 1L, cell_id = 'a', replicate = 1L))
    expect_error(a$dgp(1L, 1L, seed = 0L), 'positive whole number')
    expect_equal(nrow(a$dgp(1, 2, seed = .Machine$integer.max)), 2L)
    if (a$part == 'sigma') {
      expect_equal(a$dat$sigma, exp(a$dat$eta_sigma))
      expect_equal(attr(a$dgp(1, 2, sd_sigma = 0.2, seed = 1), 'truth')$sd, c('(1 | id)' = 0.2))
      for (bad in c(-0.2, 0, NA_real_, NaN, Inf, -Inf)) {
        expect_error(a$dgp(8L, 5L, sd_sigma = bad), 'positive finite')
      }
    }
  }
})

test_that('count RE draws reject malformed counts, seeds, metadata and parameters', {
  for (model in wave13b_models) {
    a <- wave13b_case(model)
    for (bad in c(wave13b_bad, list(0, -1, 1.5, 2^31, 1:2))) {
      expect_error(a$dgp(bad, 2))
      expect_error(a$dgp(2, bad))
      if (!is.null(bad)) expect_error(a$dgp(2, 2, seed = bad))
    }
    expect_error(a$dgp(50000, 50000))
    for (bad in list('', ' ', 1, c('a', 'b'), matrix('a'), factor('a'))) expect_error(a$dgp(2, 2, cell_id = bad))
    for (bad in list(0, -1, NaN, Inf, 1.5, matrix(1), 1:2)) expect_error(a$dgp(2, 2, replicate = bad))
    for (key in intersect(c('beta_mu', 'beta_sigma', 'sd', 'sd_sigma'), names(formals(a$dgp)))) {
      x <- eval(formals(a$dgp)[[key]])
      invalid <- wave13b_bad_names(x)
      if (key == 'sd_sigma') invalid <- invalid[-1L]
      for (bad in invalid) expect_error(do.call(a$dgp, c(list(2, 2), stats::setNames(list(bad), key))))
      vals <- c(NA_real_, NaN, Inf, -Inf, if (startsWith(key, 'sd')) c(0, -1))
      for (bad in vals) {
        y <- x
        y[1L] <- bad
        expect_error(do.call(a$dgp, c(list(2, 2), stats::setNames(list(y), key))))
      }
    }
    expect_error(a$dgp(2, 2, beta_mu = c('(Intercept)' = 1000, x = 0), seed = 1))
    expect_error(a$dgp(2, 2, beta_mu = c('(Intercept)' = -1000, x = 0), seed = 1))
  }
})

test_that('count RE summaries match by name and report diagnostics without fitting', {
  for (model in wave13b_models) {
    a <- wave13b_case(model)
    f <- a$fit
    expect_identical(class(f), c('wv13b_ft', 'drmTMB'))
    f$mu <- rev(f$mu)
    out <- a$run(f, a$dat, cell_id = 'a', replicate = 2L, elapsed = 0, warnings = c('one', 'two'))
    expect_equal(nrow(out), switch(model, poisson_mu = 4L, nbinom2_mu = 6L, nbinom2_sigma = 5L))
    expect_equal(out$estimate, out$truth)
    expect_true(all(out$error == 0 & out$converged & out$pdHess))
    expect_true(all(out$nobs == 12L & out$warning_count == 2L & out$warnings == 'one | two'))
    expect_equal(out$std.error[1:2], c(0.2, 0.1))
    expect_true(all(is.na(out$std.error[-(1:2)])))
    expect_false(anyDuplicated(out$parameter) > 0L)
    if (a$part == 'sigma') {
      expect_equal(out$mean_count, rep(2.5, 5L))
      expect_equal(out$sigma_baseline, rep(0.55, 5L))
      f$targets <- data.frame(parm = 'sd:sigma:(1 | id)', profile_ready = TRUE, tmb_parameter = 'log_sd_sigma')
      f$diagnostics <- data.frame(check = 'sigma_random_effect_replication', status = 'ok', message = 'ready')
      status <- a$run(f)
      expect_identical(status$profile_target_status[5L], 'ready')
      expect_identical(status$diagnostic_status[5L], 'ok')
    } else {
      expect_true(all(out$profile.status == 'not_requested'))
      failed <- a$run(f, profile_random_sd = TRUE)
      expect_true(all(failed$profile.status[failed$parameter_class == 'random_sd'] == 'failed'))
      f$ci <- data.frame(lower = 0.1, upper = 0.8, conf.status = 'ok', profile.message = '')
      prof <- a$run(f, profile_random_sd = TRUE)
      expect_equal(prof$profile.conf.low[prof$parameter_class == 'random_sd'], c(0.1, 0.1))
    }
  }
})

test_that('failed count fits tolerate missing Hessians but reject malformed reports', {
  for (model in wave13b_models) {
    a <- wave13b_case(model)
    expected_rows <- switch(model, poisson_mu = 4L, nbinom2_mu = 6L, nbinom2_sigma = 5L)
    for (report in list(NULL, list(), list(pdHess = NULL), list(pdHess = NA), list(pdHess = FALSE))) {
      f <- a$fit
      f['sdr'] <- list(report)
      out <- a$run(f)
      expect_false(any(out$pdHess))
      expect_identical(out$pdHess, rep(FALSE, expected_rows))
      expect_identical(out$converged, rep(TRUE, expected_rows))
    }
    f <- a$fit
    f$sdr <- NULL
    out <- a$run(f)
    expect_false(any(out$pdHess))
    expect_identical(out$pdHess, rep(FALSE, expected_rows))
    for (bad in list(FALSE, NA, 1, 'x', data.frame(pdHess = TRUE), matrix(list(TRUE)), list(pdHess = TRUE, pdHess = FALSE))) {
      f$sdr <- bad
      expect_error(a$run(f), 'sdr')
    }
    for (bad in list(1L, NA_real_, NaN, 'TRUE', logical(), c(TRUE, FALSE), matrix(TRUE), structure(TRUE, class = 'bad'), list(TRUE))) {
      f$sdr <- list(pdHess = bad)
      expect_error(a$run(f), 'pdHess')
    }
  }
})

test_that('failed count estimates and errors are canonical real missing values', {
  for (model in wave13b_models) {
    a <- wave13b_case(model)
    expected_rows <- switch(model, poisson_mu = 4L, nbinom2_mu = 6L, nbinom2_sigma = 5L)
    for (bad in c(NA_real_, NaN, Inf, -Inf)) {
      f <- a$fit
      f$opt$convergence <- 1L
      f$sdr <- NULL
      f$tab <- NULL
      f$mu[] <- bad
      if (!is.null(f$sigma)) f$sigma[] <- bad
      f$sdpars[[a$part]][] <- bad
      out <- a$run(f)
      expect_identical(nrow(out), expected_rows)
      expect_identical(out$estimate, rep(NA_real_, nrow(out)))
      expect_identical(out$error, rep(NA_real_, nrow(out)))
      expect_true(all(is.na(out$std.error)))
      expect_false(any(out$converged | out$pdHess))
      expect_identical(out$pdHess, rep(FALSE, expected_rows))
      f <- a$fit
      f$mu[1L] <- bad
      mixed <- a$run(f)
      expect_identical(mixed$estimate[1L], NA_real_)
      expect_identical(mixed$error[1L], NA_real_)
      expect_equal(mixed$estimate[-1L], mixed$truth[-1L])
      expect_identical(mixed$error[-1L], rep(0, expected_rows - 1L))
      f <- a$fit
      f$sdpars[[a$part]][1L] <- bad
      mixed <- a$run(f)
      index <- which(mixed$parameter_class == 'random_sd')[1L]
      expect_identical(mixed$estimate[index], NA_real_)
      expect_identical(mixed$error[index], NA_real_)
      expect_equal(mixed$estimate[-index], mixed$truth[-index])
      expect_identical(mixed$error[-index], rep(0, expected_rows - 1L))
      if (!is.null(a$fit$sigma)) {
        f <- a$fit
        f$sigma[1L] <- bad
        mixed <- a$run(f)
        index <- which(mixed$parameter_class == 'fixed_sigma')[1L]
        expect_identical(mixed$estimate[index], NA_real_)
        expect_identical(mixed$error[index], NA_real_)
        expect_equal(mixed$estimate[-index], mixed$truth[-index])
        expect_identical(mixed$error[-index], rep(0, expected_rows - 1L))
      }
    }
    f <- a$fit
    f$mu[1L] <- Inf
    f$sdpars[[a$part]][1L] <- 0
    out <- a$run(f)
    expect_identical(out$estimate[1L], NA_real_)
    expect_identical(out$error[1L], NA_real_)
    expect_true(all(is.finite(out$estimate[-1L])))
    expect_true(all(is.finite(out$error[-1L])))
    expect_identical(out$estimate[which(out$parameter_class == 'random_sd')[1L]], 0)
    t <- a$truth
    t$beta_mu[1L] <- -.Machine$double.xmax
    f$mu[1L] <- .Machine$double.xmax
    overflow <- a$run(f, t)
    expect_identical(overflow$estimate[1L], .Machine$double.xmax)
    expect_identical(overflow$error[1L], NA_real_)
  }
})

test_that('count summaries reject invalid truth, fit records and parameter vectors', {
  for (model in wave13b_models) {
    a <- wave13b_case(model)
    for (bad in list(NULL, 1, data.frame(x = 1), list(surface = 'wrong'))) {
      expect_error(a$run(t = bad))
      expect_error(a$run(f = bad))
    }
    for (key in intersect(c('beta_mu', 'beta_sigma', 'sd'), names(a$truth))) {
      x <- a$truth[[key]]
      for (bad in wave13b_bad_names(x)) {
        t <- a$truth
        t[[key]] <- bad
        expect_error(a$run(t = t))
        f <- a$fit
        if (key == 'sd') f$sdpars[[a$part]] <- bad else f[[sub('beta_', '', key)]] <- bad
        expect_error(a$run(f))
      }
      for (bad in c(NA_real_, NaN, Inf, -Inf, if (key == 'sd') c(-1, 0))) {
        t <- a$truth
        t[[key]][1L] <- bad
        expect_error(a$run(t = t))
      }
    }
    for (key in intersect(names(a$truth), c('n_group', 'n_per_group', 'mean_count', 'sigma_baseline'))) {
      for (bad in c(wave13b_bad, list(0, -1, 1:2))) {
        t <- a$truth
        t[[key]] <- bad
        expect_error(a$run(t = t))
      }
    }
    for (bad in c(wave13b_bad, list(1:2, 1.2))) {
      f <- a$fit
      f$n <- bad
      expect_error(a$run(f))
      f <- a$fit
      f$opt$convergence <- bad
      expect_error(a$run(f))
    }
    for (key in c('opt', 'sdpars')) {
      for (bad in list(NULL, 1, data.frame(x = 1), list())) {
        f <- a$fit
        f[[key]] <- bad
        expect_error(a$run(f))
      }
    }
    f <- a$fit
    f$sdpars[[a$part]][1L] <- -0.1
    expect_error(a$run(f))
  }
})

test_that('count summary metadata, profiles and standard errors have strict shapes', {
  for (model in wave13b_models) {
    a <- wave13b_case(model)
    for (bad in list('', ' ', 1, c('a', 'b'), factor('a'), matrix('a'))) expect_error(a$run(cell_id = bad))
    for (bad in list(0, -1, 1.5, NaN, Inf, 1:2, matrix(1), TRUE)) expect_error(a$run(replicate = bad))
    for (bad in list(-1, Inf, NaN, 1:2, matrix(1), '1', TRUE)) expect_error(a$run(elapsed = bad))
    for (bad in list(NA_character_, 1, list('x'), matrix('x'), factor('x'))) expect_error(a$run(warnings = bad))
    for (bad in c(wave13b_bad, list(0, 1, -1, 1:2, matrix(0.5)))) expect_error(a$run(profile_level = bad))
    for (bad in list(NULL, character(), '', ' ', NA_character_, c('a', 'a'), factor('a'), matrix('a'))) expect_error(a$se(a$fit, bad))
    f <- a$fit
    for (bad in list(c(Inf, NaN), c(-1, NA_real_), c('a', 'b'), matrix(1:2), structure(1:2, class = 'bad'))) {
      f$tab[['std_error']] <- bad
      expect_true(all(is.na(a$se(f, c('mu:x', 'mu:(Intercept)')))))
    }
    if (a$part == 'mu') {
      for (bad in list(NA, 1, 'yes', logical(), c(TRUE, FALSE), matrix(TRUE), structure(TRUE, class = 'bad'))) expect_error(a$run(profile_random_sd = bad))
    } else {
      map <- wave13b$phase18_nbinom2_sigma_re_profile_parameter_map
      target <- 'sd:sigma:(1 | id)'
      expect_identical(map(), character())
      expect_identical(map(c('log_sd_sigma', target)), stats::setNames(target, target))
      for (bad in list(NA_character_, '', ' ', c('x', 'x'), matrix('x'), 1, factor('x'))) expect_error(a$run(profile_parameters = bad))
      for (bad in list(1, data.frame(x = 1), list(1), list(a = 1, a = 2), list(ystep = 0), list(ystep = NaN), list(level = 0.5))) expect_error(a$run(profile_args = bad))
    }
  }
})
