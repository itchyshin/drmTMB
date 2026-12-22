# Adequacy residuals from fitted objects (R/adequacy.R).

cov_1125x7_adequacy <- function() {
  set.seed(112579)
  dat <- data.frame(y = stats::rnorm(20), x = stats::rnorm(20))
  drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = dat,
    control = drm_control(se = FALSE)
  )
}

test_that("drm_quantile_residuals() returns normalized residuals for a Gaussian fit", {
  fit <- cov_1125x7_adequacy()
  qr <- drm_quantile_residuals(fit, seed = 1, nsim = 1L)
  # For a Gaussian fit the quantile residual is the standardized residual.
  sigma_hat <- predict_parameters(fit, dpar = "sigma", type = "response")$estimate
  expect_equal(
    as.numeric(qr),
    as.numeric((fit$data$y - fitted(fit)) / sigma_hat),
    tolerance = 1e-8
  )
})

test_that("drm_quantile_residual_qq_data() includes theoretical and sample quantiles", {
  fit <- cov_1125x7_adequacy()
  qq <- drm_quantile_residual_qq_data(fit, seed = 2, nsim = 1L)
  expect_s3_class(qq, "data.frame")
  expect_equal(nrow(qq), fit$nobs)
  expect_true(all(c("theoretical", "sample") %in% names(qq)))
  qr <- drm_quantile_residuals(fit, seed = 2, nsim = 1L)
  expect_equal(as.numeric(qq$sample), sort(as.numeric(qr)))
  expect_false(is.unsorted(qq$theoretical, strictly = TRUE))
})

test_that("check_drm() returns a reader table for a converged fit", {
  fit <- cov_1125x7_adequacy()
  chk <- check_drm(fit)
  expect_s3_class(chk, "data.frame")
  expect_true(all(c("check", "status", "value", "message") %in% names(chk)))
  expect_true(attr(chk, "ok"))
  rows <- c("optimizer_convergence", "convergence_status", "mle_existence")
  expect_equal(chk$status[match(rows, chk$check)], rep("ok", 3L))
  expect_equal(chk$status[chk$check == "sdreport_status"], "note")
})

test_that("Poisson quantile residuals stay finite", {
  set.seed(1125791)
  dat <- data.frame(y = stats::rpois(18, 3), x = stats::rnorm(18))
  fit <- drmTMB(
    bf(y ~ x),
    family = poisson(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  qr <- drm_quantile_residuals(fit, seed = 3, nsim = 1L)
  expect_equal(length(qr), 18L)
  # A randomized quantile residual lies inside its own count's CDF step.
  lambda <- as.numeric(fitted(fit))
  lower <- stats::qnorm(stats::ppois(dat$y - 1, lambda))
  upper <- stats::qnorm(stats::ppois(dat$y, lambda))
  expect_true(all(qr >= lower - 1e-8 & qr <= upper + 1e-8))
})