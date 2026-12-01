# Bug hunt 2026-11-29: vcov() must not return an all-NaN matrix silently.

test_that("vcov() aborts when the translated covariance is all NaN", {
  dat <- data.frame(
    x = c(-1, 0, 1),
    y = c(0.2, 0.5, 0.8)
  )
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = beta_family(),
    data = dat
  )
  expect_error(
    vcov(fit),
    class = "drmTMB_vcov_nonfinite"
  )
})