temporal_ou_data <- function() {
  set.seed(20260909)
  dat <- expand.grid(
    id = sprintf("site_%02d", seq_len(12L)),
    elapsed = c(0, 0.5, 2.5, 5),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  dat$x <- stats::rnorm(nrow(dat))
  dat$y <- 0.3 + 0.4 * dat$x + stats::rnorm(nrow(dat), sd = 0.6)
  dat[sample.int(nrow(dat)), , drop = FALSE]
}

test_that("Gaussian temporal OU accepts irregular numeric elapsed time", {
  dat <- temporal_ou_data()
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = dat,
    family = gaussian(),
    REML = FALSE
  )

  expect_s3_class(fit, "drmTMB")
  expect_true(is.finite(stats::logLik(fit)))
  expect_identical(fit$model$structured$temporal_mu$structure, "ou")
  expect_equal(sort(unique(fit$model$structured$temporal_mu$gap)), c(0, 0.5, 2, 2.5))
})

test_that("temporal OU labels and reports a positive decay rate", {
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = temporal_ou_data(),
    family = gaussian(),
    REML = FALSE
  )

  temporal <- fit$model$structured$temporal_mu
  expect_match(temporal$label, 'structure = "ou"', fixed = TRUE)
  expect_null(fit$corpars$temporal)
  expect_true(is.finite(unname(fit$decaypars$temporal[[temporal$label]])))
  expect_gt(unname(fit$decaypars$temporal[[temporal$label]]), 0)
})

test_that("temporal OU defers Wald intervals until the inherited calibration prerequisite is met", {
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = temporal_ou_data(),
    family = gaussian(),
    REML = FALSE
  )

  expect_error(
    stats::confint(fit, method = "wald"),
    "OU mean-coefficient Wald intervals are not yet qualified"
  )
  temporal_check <- drmTMB::check_drm(fit)
  temporal_wald <- temporal_check[temporal_check$check == "temporal_mean_wald", , drop = FALSE]
  expect_identical(temporal_wald$status, "note")
  expect_match(temporal_wald$value, "reason=calibration_deferred")
  expect_match(temporal_wald$message, "intentionally unavailable")
  temporal_profile <- temporal_check[temporal_check$check == "temporal_mean_profile", , drop = FALSE]
  expect_identical(temporal_profile$status, "note")
  expect_match(temporal_profile$value, "available_for_this_fit")
  expect_match(temporal_profile$message, "coverage calibration remains unresolved")
  # vcov() is refused by design, but the checks still read the full fixed
  # covariance rather than reporting the refusal as missing uncertainty.
  covariance <- drmTMB:::drm_check_covariance(fit)
  expect_identical(nrow(covariance), length(fit$opt$par))
  se_row <- temporal_check[temporal_check$check == "standard_errors_finite", , drop = FALSE]
  expect_false(grepl("Could not extract", se_row$message))
})

test_that("temporal OU profiles mean coefficients and rejects deferred targets", {
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = temporal_ou_data(), family = gaussian(), REML = FALSE
  )
  profile_ci <- stats::confint(fit, parm = "mu:x", method = "profile")
  expect_equal(profile_ci$parm, "fixef:mu:x")
  expect_identical(profile_ci$method, "profile")
  expect_identical(profile_ci$conf.status, "profile")
  expect_true(is.finite(profile_ci$lower))
  expect_true(is.finite(profile_ci$upper))

  irregular <- fit
  irregular$sdr$pdHess <- FALSE
  expect_warning(
    irregular_ci <- stats::confint(irregular, parm = "mu:x", method = "profile"),
    class = "drmTMB_temporal_profile_hessian_warning"
  )
  expect_identical(irregular_ci$conf.status, "profile")
  irregular_check <- drmTMB::check_drm(irregular)
  irregular_profile <- irregular_check[
    irregular_check$check == "temporal_mean_profile",
    ,
    drop = FALSE
  ]
  expect_identical(irregular_profile$status, "warning")
  expect_match(irregular_profile$value, "base_hessian_non_pd")

  summary_fit <- summary(
    fit,
    conf.int = TRUE,
    method = "profile",
    ci_parm = "mu:x"
  )
  x_row <- summary_fit$coefficients["mu:x", , drop = FALSE]
  expect_identical(x_row$conf.method, "profile")
  expect_identical(x_row$conf.status, "profile")
  expect_true(is.finite(x_row$conf.low))
  expect_true(is.finite(x_row$conf.high))

  decay <- drmTMB:::profile_targets(fit)$parm[
    drmTMB:::profile_targets(fit)$target_class == "temporal-decay"
  ]
  expect_error(
    stats::confint(fit, parm = decay, method = "profile"),
    "mean regression coefficients only"
  )
  expect_error(
    stats::profile(fit, parm = decay),
    "mean regression coefficients only"
  )
  combined_fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + (1 | id) + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = temporal_ou_data(), family = gaussian(), REML = FALSE
  )
  combined_targets <- drmTMB::profile_targets(combined_fit)
  temporal_sd_label <- drmTMB:::temporal_mu_sd_label(combined_fit$model$structured$temporal_mu)
  temporal_sd <- combined_targets[
    combined_targets$parm == paste0("sd:mu:", temporal_sd_label),
    ,
    drop = FALSE
  ]
  expect_equal(nrow(temporal_sd), 1L)
  expect_false(temporal_sd$profile_ready)
  expect_identical(temporal_sd$profile_note, "temporal_nonmean_intervals_deferred")
  expect_error(
    stats::profile(combined_fit, parm = temporal_sd$parm),
    "mean regression coefficients only"
  )
  expect_error(
    stats::confint(fit, method = "bootstrap"),
    "do not support.*bootstrap"
  )
  expect_error(
    stats::confint(
      fit,
      parm = "mu:x",
      method = "profile",
      newdata = temporal_ou_data()[1, , drop = FALSE]
    ),
    "do not support.*newdata"
  )
  expect_error(
    stats::confint(fit, parm = "mu:x", method = "profile", profile_engine = "endpoint"),
    "require.*tmbprofile"
  )
  expect_error(
    stats::confint(fit, parm = "mu:x", method = "profile", profile_endpoint_max_eval = 10L),
    "do not use.*profile_endpoint_max_eval"
  )
})

test_that("temporal OU keeps covariance and decay intervals unavailable", {
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = temporal_ou_data(), family = gaussian(), REML = FALSE
  )
  temporal <- fit$model$structured$temporal_mu
  expect_error(stats::vcov(fit), "OU coefficient covariance is not yet qualified")
  summary_fit <- summary(fit)
  expect_true(all(is.na(summary_fit$coefficients$std_error)))
  expect_identical(
    summary_fit$coefficients$std_error.status,
    rep("temporal_wald_unqualified", nrow(summary_fit$coefficients))
  )
  targets <- drmTMB:::profile_targets(fit)
  decay <- targets[targets$target_class == "temporal-decay", , drop = FALSE]
  expect_equal(nrow(decay), 1L)
  expect_match(decay$parm, "^decay:temporal:")
  expect_identical(decay$tmb_parameter, "theta_temporal")
  expect_identical(decay$transformation, "exp")
  expect_false(decay$profile_ready)
  expect_identical(decay$profile_note, "temporal_decay_intervals_deferred")
  expect_equal(decay$estimate, unname(fit$decaypars$temporal[[temporal$label]]))
})

test_that("temporal OU has finite objective for extremely small positive decay", {
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = temporal_ou_data(), family = gaussian(), REML = FALSE
  )
  par <- fit$obj$par
  par[[match("theta_temporal", names(par))]] <- -37
  expect_true(is.finite(fit$obj$fn(par)))
})

test_that("temporal OU uses positive, gap-scaled decay starts", {
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = temporal_ou_data(), family = gaussian(), REML = FALSE
  )
  starts <- fit$temporal_start_attempts
  expect_true("decay_start" %in% names(starts))
  expect_false("persistence_start" %in% names(starts))
  expect_equal(nrow(starts), 2L)
  expect_true(all(is.finite(starts$decay_start)))
  expect_true(all(starts$decay_start > 0))
})

test_that("temporal OU preserves observation order across in-sample methods", {
  dat <- temporal_ou_data()
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = dat, family = gaussian(), REML = FALSE
  )
  expect_length(stats::fitted(fit), nrow(dat))
  expect_length(stats::residuals(fit), nrow(dat))
  expect_equal(length(fit$random_effects$temporal$values), nrow(dat))
  fresh <- simulate(fit, nsim = 2L)
  conditional <- simulate(fit, nsim = 2L, re.form = NULL)
  expect_equal(dim(fresh), c(nrow(dat), 2L))
  expect_equal(dim(conditional), c(nrow(dat), 2L))
  expect_true(all(is.finite(as.matrix(fresh))))
  expect_true(all(is.finite(as.matrix(conditional))))
})

test_that("temporal OU rejects invalid metadata before response omission", {
  dat <- temporal_ou_data()
  duplicate <- dat
  duplicate$elapsed[[2L]] <- duplicate$elapsed[[1L]]
  expect_error(
    drmTMB::drmTMB(drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1), data = duplicate, family = gaussian()),
    "keys must be unique"
  )
  missing_time <- dat
  missing_time$elapsed[[1L]] <- NA_real_
  expect_error(
    drmTMB::drmTMB(drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1), data = missing_time, family = gaussian()),
    "must be complete"
  )
  non_numeric <- dat
  non_numeric$elapsed <- as.character(non_numeric$elapsed)
  expect_error(
    drmTMB::drmTMB(drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1), data = non_numeric, family = gaussian()),
    "finite numeric"
  )
})

test_that("temporal OU convergence checks see pathological uncertainty", {
  set.seed(12)
  dat <- expand.grid(
    elapsed = c(0, 1, 2, 5, 9),
    id = sprintf("id_%02d", seq_len(30L)),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  dat$x <- stats::rnorm(nrow(dat))
  dat$y <- 0.3 * dat$x + stats::rnorm(nrow(dat))
  fit <- suppressWarnings(drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = dat, family = gaussian(), REML = FALSE
  ))
  # White noise leaves sigma and the OU process unseparated; the full fixed
  # covariance carries the huge SEs that vcov() would never show.
  fixed_se <- sqrt(diag(fit$sdr$cov.fixed))
  expect_gt(max(fixed_se), 1000)
  # The adopted rule checks uncertainty as well as optimizer completion.
  expect_false(identical(convergence_status(fit), "converged"))
  expect_false(is_converged(fit))
  inflated <- drmTMB:::check_standard_errors_inflated(fit)
  expect_identical(inflated$status, "note")
  expect_match(inflated$value, "sigma")
})

test_that("temporal OU summaries withhold sigma and SD standard errors", {
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    data = temporal_ou_data(),
    family = gaussian(),
    REML = FALSE
  )
  s <- summary(fit)
  expect_true(all(is.na(s$parameters$std_error)))
  allow_nonconvergence(
    expect_message(print(s), "standard errors are withheld")
  )
})

test_that("a fresh OU draw keeps its innovation variance when 2 * decay overflows", {
  # #2068: decay 1e308 and gap 1e-309 give decay * gap = 0.1, an ordinary step.
  ou_draw <- function(decay, gap) {
    temporal <- list(
      structure = "ou", label = "ou(1 | id)", group = "id", n_re = 2L,
      n_series = 1L, starts = NULL, series_start0 = c(0L, 2L),
      gap = c(0, gap), observation_node_index = 1:2
    )
    fit <- list(
      model = list(structured = list(temporal_mu = temporal)),
      sdpars = list(mu = stats::setNames(1, temporal_mu_sd_label(temporal))),
      decaypars = list(
        temporal = stats::setNames(decay, temporal_mu_decay_label(temporal))
      )
    )
    set.seed(2068)
    drm_fresh_temporal_mu_values(fit)
  }
  set.seed(2068)
  z <- stats::rnorm(2)
  expected <- c(z[[1L]], exp(-0.1) * z[[1L]] + sqrt(1 - exp(-0.2)) * z[[2L]])
  expect_equal(ou_draw(1e308, 1e-309), expected, tolerance = 1e-12)
  # The same step from ordinary values.
  expect_equal(ou_draw(0.5, 0.2), expected, tolerance = 1e-12)
})

test_that("temporal inflated-SE check does not depend on the units of y", {
  # refs #1452: raw temporal labels (beta_mu, beta_mu_1) missed the sd(y) scale.
  set.seed(1)
  dat <- expand.grid(
    elapsed = 0:5,
    id = sprintf("id_%02d", seq_len(40L)),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  dat$x <- stats::rnorm(nrow(dat))
  u <- unlist(lapply(seq_len(40L), function(i) {
    as.numeric(stats::arima.sim(list(ar = 0.6), 6L, sd = 0.8))
  }))
  dat$y <- 0.3 + 0.4 * dat$x + u + stats::rnorm(nrow(dat), sd = 0.6)
  forms <- list(
    ou = drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ou"), sigma ~ 1),
    ar1 = drmTMB::bf(y ~ x + temporal(1 | id, time = elapsed, structure = "ar1"), sigma ~ 1)
  )
  for (structure in names(forms)) {
    for (k in c(1, 1e4)) {
      scaled <- dat
      scaled$y <- dat$y * k
      fit <- suppressWarnings(drmTMB::drmTMB(
        forms[[structure]], data = scaled, family = gaussian(), REML = FALSE
      ))
      inflated <- drmTMB:::check_standard_errors_inflated(fit)
      expect_identical(inflated$status, "ok", info = paste(structure, k))
      expect_match(inflated$value, "^n_inflated=0;", info = paste(structure, k))
    }
  }
})
