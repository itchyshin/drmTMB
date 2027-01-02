# Regression tests for itchyshin/drmTMB#2286:
# A completely separated Bernoulli/binomial fit reports convergence_status "degenerate"
# and warns that no finite MLE exists. Wald confidence intervals for the affected
# fixed-effect terms must be withheld as unavailable (NA) rather than returning
# arbitrary huge finite limits with conf.status = "wald".

test_that("Wald interval is unavailable for a completely separated Bernoulli slope (#2286)", {
  x <- seq(-1.4, 1.4, length.out = 72)
  d <- data.frame(x = x, y = as.integer(x > 0))
  fit <- suppressWarnings(drmTMB(
    bf(y ~ x),
    data = d,
    family = stats::binomial(),
    control = drm_control(se = TRUE)
  ))

  expect_identical(convergence_status(fit), "degenerate")

  expect_warning(
    ci <- stats::confint(fit, parm = "fixef:mu:x", method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  expect_s3_class(ci, "drm_confint")
  expect_identical(nrow(ci), 1L)
  expect_identical(ci$parm, "fixef:mu:x")
  expect_true(is.na(ci$lower))
  expect_true(is.na(ci$upper))
  expect_identical(ci$conf.status, "wald_unavailable")
  expect_identical(ci$profile.message, "mle_nonexistent (binomial_separation)")

  expect_warning(
    ci_all <- stats::confint(fit, method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  expect_true(all(is.na(ci_all$lower)))
  expect_true(all(is.na(ci_all$upper)))
  expect_true(all(ci_all$conf.status == "wald_unavailable"))
})

test_that("quasi-complete separation withholds only the flagged term (#2286)", {
  d_q <- data.frame(
    x = c(0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1),
    y = c(0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1)
  )
  fit_q <- suppressWarnings(drmTMB(bf(y ~ x), data = d_q, family = stats::binomial()))
  expect_identical(convergence_status(fit_q), "degenerate")

  expect_warning(
    ci <- stats::confint(fit_q, method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  row_int <- ci[ci$parm == "fixef:mu:(Intercept)", ]
  row_x <- ci[ci$parm == "fixef:mu:x", ]
  expect_true(is.finite(row_int$lower) && is.finite(row_int$upper))
  expect_identical(row_int$conf.status, "wald")
  expect_true(is.na(row_x$lower) && is.na(row_x$upper))
  expect_identical(row_x$conf.status, "wald_unavailable")
  expect_identical(row_x$profile.message, "mle_nonexistent (binomial_separation)")
})

test_that("Wald interval remains finite for a non-separated Bernoulli fit (#2286)", {
  set.seed(2286)
  x <- seq(-1.4, 1.4, length.out = 72)
  y <- stats::rbinom(72, 1, stats::plogis(0.2 + 1.1 * x))
  fit <- drmTMB(
    bf(y ~ x),
    data = data.frame(x = x, y = y),
    family = stats::binomial(),
    control = drm_control(se = TRUE)
  )
  expect_true(is_converged(fit))
  ci <- stats::confint(fit, parm = "fixef:mu:x", method = "wald")
  expect_true(is.finite(ci$lower) && is.finite(ci$upper))
  expect_identical(ci$conf.status, "wald")
})
