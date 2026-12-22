# Wald confint() and summary interval columns (R/profile.R, R/methods.R).

cov_1125x7_wald <- function() {
  set.seed(112575)
  dat <- data.frame(y = stats::rnorm(22), x = stats::rnorm(22))
  drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = dat,
    control = drm_control(se = TRUE)
  )
}

test_that("confint(..., method = 'wald') returns drm_confint rows for fixef targets", {
  fit <- cov_1125x7_wald()
  ci <- confint(fit, method = "wald", parm = "fixef:mu:x")
  expect_s3_class(ci, "drm_confint")
  expect_equal(nrow(ci), 1L)
  expect_true(all(is.finite(c(ci$lower, ci$upper))))
  expect_lt(ci$lower, ci$upper)
  expect_equal(ci$method, "wald")
})

test_that("summary() with conf.int reports interval metadata", {
  fit <- cov_1125x7_wald()
  sm <- summary(fit, conf.int = TRUE)
  expect_s3_class(sm, "summary.drmTMB")
  expect_true(isTRUE(sm$conf.int))
  co <- sm$coefficients
  expect_true(nrow(co) >= 2L)
  half <- stats::qnorm(0.975) * co$std_error
  expect_equal(co$conf.low, co$estimate - half, tolerance = 1e-8)
  expect_equal(co$conf.high, co$estimate + half, tolerance = 1e-8)
  slope <- sm$confint[sm$confint$parm == "fixef:mu:x", ]
  expect_equal(slope$lower, co$conf.low[[2L]], tolerance = 1e-8)
  expect_equal(slope$upper, co$conf.high[[2L]], tolerance = 1e-8)
})

test_that("vcov() matches the Wald covariance for fixed effects", {
  fit <- cov_1125x7_wald()
  V <- vcov(fit)
  # For the mean block the ML covariance is sigma^2 (X'X)^-1.
  X <- cbind(1, fit$data$x)
  sigma_hat <- exp(coef(fit)$sigma[[1L]])
  mu_rows <- c("mu:(Intercept)", "mu:x")
  expect_equal(
    unname(as.matrix(V)[mu_rows, mu_rows]),
    sigma_hat^2 * solve(crossprod(X)),
    tolerance = 1e-5
  )
})

test_that("confint() on sigma reports a positive upper Wald bound", {
  fit <- cov_1125x7_wald()
  ci_sig <- confint(fit, method = "wald", parm = "fixef:sigma:(Intercept)")
  expect_equal(nrow(ci_sig), 1L)
  half <- stats::qnorm(0.975) *
    sqrt(vcov(fit)["sigma:(Intercept)", "sigma:(Intercept)"])
  expect_equal(
    c(ci_sig$lower, ci_sig$upper),
    coef(fit)$sigma[[1L]] + c(-half, half),
    tolerance = 1e-8
  )
  expect_equal(ci_sig$parm, "fixef:sigma:(Intercept)")
})