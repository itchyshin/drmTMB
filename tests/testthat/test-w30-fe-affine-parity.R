test_that("mu conditioning falls back for aliased predictors only", {
  x <- rep(-3:3, 6)
  d <- data.frame(x = x, z = 2 * x + 1, y = x + rep(1:6, each = 7))
  control <- drm_control(condition_mu_fe = TRUE, se = FALSE)

  expect_warning(
    fit <- drmTMB(bf(y ~ x + z), family = stats::gaussian(), data = d,
                  control = control),
    "rank-deficient",
    class = "drmTMB_condition_mu_fe_not_applied_warning"
  )
  expect_null(fit$model$condition_mu_fe)

  d$z <- rep(c(-1, 1), each = 7, times = 3)
  full <- drmTMB(bf(y ~ x + z), family = stats::gaussian(), data = d,
                 control = control)
  expect_false(is.null(full$model$condition_mu_fe))
})
