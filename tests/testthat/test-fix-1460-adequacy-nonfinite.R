# qq_plot()/worm_plot() read drm_quantile_residual_qq_data() (#1460).

nonfinite_fit <- function() {
  set.seed(2026111801L)
  n <- 200L
  dat <- data.frame(x = stats::rnorm(n))
  dat$y <- 2 + 0.3 * dat$x + stats::rnorm(n, sd = 0.4)
  dat$y[c(3L, 7L, 11L)] <- NA
  drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    missing = miss_control(response = "include")
  )
}

test_that("missing responses are not reported as dropped misfit points", {
  fit <- nonfinite_fit()
  drmTMB:::drm_reset_adequacy_warning_state()
  expect_no_warning(qd <- drmTMB:::drm_quantile_residual_qq_data(fit))
  expect_identical(nrow(qd), 197L)
})

test_that("a genuinely non-finite quantile residual is dropped with a warning", {
  fit <- nonfinite_fit()
  # An observed response far in the tail of the fitted distribution: u is 1.
  fit$model$y[1L] <- 1e6
  drmTMB:::drm_reset_adequacy_warning_state()
  expect_warning(
    qd <- drmTMB:::drm_quantile_residual_qq_data(fit),
    regexp = "1 of 197 residual"
  )
  expect_identical(nrow(qd), 196L)
})
