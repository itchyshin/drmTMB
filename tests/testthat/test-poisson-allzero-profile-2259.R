# Regression tests for itchyshin/drmTMB#2259:
# An all-zero fixed Poisson fit has no finite maximum-likelihood estimate:
# for every finite slope, sending the intercept to -Inf drives the
# log-likelihood to the same supremum (0). Profile confidence intervals and
# curves must withhold finite bounds rather than returning numerical artifacts.

test_that("direct Poisson profile withholds finite bounds for all-zero counts (#2259)", {
  d <- data.frame(y = 0L, x = seq(-1.4, 1.4, length.out = 72))
  fit <- suppressWarnings(drmTMB(
    bf(y ~ x),
    data = d,
    family = stats::poisson(),
    control = drm_control(se = FALSE)
  ))

  expect_identical(convergence_status(fit), "degenerate")

  testthat::local_mocked_bindings(
    drm_tmbprofile = function(...) {
      stop("profile solver must not run when no finite MLE exists", call. = FALSE)
    },
    .package = "drmTMB"
  )

  ci <- stats::confint(fit, parm = "fixef:mu:x", method = "profile", level = 0.90)
  expect_s3_class(ci, "drm_confint")
  expect_identical(nrow(ci), 1L)
  expect_identical(ci$parm, "fixef:mu:x")
  expect_equal(ci$level, 0.90)
  expect_true(is.na(ci$lower))
  expect_true(is.na(ci$upper))
  expect_identical(ci$method, "profile")
  expect_identical(ci$profile.engine, "tmbprofile")
  expect_identical(ci$conf.status, "profile_failed")
  expect_identical(ci$profile.boundary, TRUE)
  expect_identical(ci$profile.message, "mle_nonexistent (count_mle_nonexistent)")

  ci_both <- stats::confint(
    fit,
    parm = c("fixef:mu:(Intercept)", "fixef:mu:x"),
    method = "profile",
    level = 0.90,
    profile_engine = "tmbprofile"
  )
  expect_identical(ci_both$parm, c("fixef:mu:(Intercept)", "fixef:mu:x"))
  expect_true(all(is.na(ci_both$lower)))
  expect_true(all(is.na(ci_both$upper)))
  expect_identical(ci_both$conf.status, rep("profile_failed", 2L))
  expect_identical(ci_both$profile.boundary, rep(TRUE, 2L))
  expect_identical(
    ci_both$profile.message,
    rep("mle_nonexistent (count_mle_nonexistent)", 2L)
  )

  prof <- stats::profile(fit, parm = "fixef:mu:x", level = 0.90)
  expect_s3_class(prof, "profile.drmTMB")
  expect_true(all(is.na(prof$conf.low)))
  expect_true(all(is.na(prof$conf.high)))
  expect_true(all(is.na(prof$delta_deviance)))
  expect_identical(unique(prof$conf.status), "profile_failed")
  expect_identical(
    unique(prof$profile.message),
    "mle_nonexistent (count_mle_nonexistent)"
  )
})

test_that("endpoint and newdata scale profiles withhold finite bounds when MLE does not exist (#2259)", {
  d <- data.frame(y = 0L, x = seq(-1.4, 1.4, length.out = 36))
  fit_nb <- suppressWarnings(drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = d,
    family = nbinom2(),
    control = drm_control(se = FALSE)
  ))

  expect_identical(convergence_status(fit_nb), "degenerate")

  testthat::local_mocked_bindings(
    drm_profile_endpoint_result = function(...) {
      stop("endpoint solver must not run when no finite MLE exists", call. = FALSE)
    },
    drm_tmbprofile = function(...) {
      stop("profile solver must not run when no finite MLE exists", call. = FALSE)
    },
    .package = "drmTMB"
  )

  ci_sigma <- stats::confint(fit_nb, parm = "sigma", method = "profile", level = 0.90)
  expect_s3_class(ci_sigma, "drm_confint")
  expect_identical(ci_sigma$parm, "sigma")
  expect_true(is.na(ci_sigma$lower))
  expect_true(is.na(ci_sigma$upper))
  expect_identical(ci_sigma$profile.engine, "endpoint")
  expect_identical(ci_sigma$conf.status, "profile_failed")
  expect_identical(ci_sigma$profile.boundary, TRUE)
  expect_identical(
    ci_sigma$profile.message,
    "mle_nonexistent (count_mle_nonexistent)"
  )

  fit_nb_scale <- suppressWarnings(drmTMB(
    bf(y ~ x, sigma ~ x),
    data = d,
    family = nbinom2(),
    control = drm_control(se = FALSE)
  ))
  expect_identical(convergence_status(fit_nb_scale), "degenerate")

  ci_nd <- stats::confint(
    fit_nb_scale,
    parm = "sigma",
    newdata = data.frame(x = c(-1, 0, 1)),
    method = "profile",
    level = 0.90
  )
  expect_s3_class(ci_nd, "drm_confint")
  expect_identical(nrow(ci_nd), 3L)
  expect_true(all(is.na(ci_nd$lower)))
  expect_true(all(is.na(ci_nd$upper)))
  expect_identical(ci_nd$conf.status, rep("profile_failed", 3L))
  expect_identical(ci_nd$profile.boundary, rep(TRUE, 3L))
  expect_identical(
    ci_nd$profile.message,
    rep("mle_nonexistent (count_mle_nonexistent)", 3L)
  )
})

test_that("identified Poisson fits still return finite profile slope bounds (#2259)", {
  x <- seq(-1.4, 1.4, length.out = 40)
  d_ok <- data.frame(
    y = as.integer(round(exp(0.4 + 0.5 * x))),
    x = x
  )
  fit_ok <- drmTMB(
    bf(y ~ x),
    data = d_ok,
    family = stats::poisson(),
    control = drm_control(se = FALSE)
  )

  expect_identical(convergence_status(fit_ok), "converged")
  expect_null(drmTMB:::drm_profile_missing_optimum_message(fit_ok))

  ci_ok <- stats::confint(fit_ok, parm = "fixef:mu:x", method = "profile", level = 0.90)
  expect_identical(ci_ok$conf.status, "profile")
  expect_true(is.finite(ci_ok$lower))
  expect_true(is.finite(ci_ok$upper))
  expect_lt(ci_ok$lower, unname(fit_ok$coefficients$mu[["x"]]))
  expect_gt(ci_ok$upper, unname(fit_ok$coefficients$mu[["x"]]))

  # A through-origin all-zero Poisson fit with symmetric x has a unique finite
  # MLE at 0, so the MLE-nonexistence screen does not falsely withhold it.
  d_origin <- data.frame(y = 0L, x = seq(-1.4, 1.4, length.out = 72))
  fit_origin <- drmTMB(
    bf(y ~ 0 + x),
    data = d_origin,
    family = stats::poisson(),
    control = drm_control(se = FALSE)
  )
  expect_identical(convergence_status(fit_origin), "converged")
  expect_null(drmTMB:::drm_profile_missing_optimum_message(fit_origin))
})
