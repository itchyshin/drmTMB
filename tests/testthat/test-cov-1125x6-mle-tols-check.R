# Separation state accessor in R/mle-existence.R.

test_that("drm_mle_nonexistent_is_true() reflects separation state", {
  dat <- data.frame(y = rep(c(0L, 1L), each = 6), x = c(rep(-2, 6), rep(2, 6)))
  fit <- drmTMB(bf(y ~ x), family = binomial(), data = dat, control = drm_control(se = FALSE))
  expect_true(drmTMB:::drm_mle_nonexistent_is_true(fit))
})