# rlang records `.frequency = "once"` ids for the whole session, so an earlier
# test file may already have used up this message. Forcing "verbose" shows it
# regardless; "default" restores the once-per-session behaviour.

test_that("predict(newdata) says once per session that random effects are omitted (#1870)", {
  skip_on_cran()
  skip_if_not_installed("lme4")
  data(sleepstudy, package = "lme4")
  fit <- drmTMB(
    bf(mu = Reaction ~ Days + (1 | Subject)),
    family = gaussian(),
    data = sleepstudy,
    control = drm_control(se = FALSE, parallel = "none")
  )
  withr::local_options(rlib_message_verbosity = "verbose")
  expect_length(capture_messages(predict(fit, dpar = "mu")), 0L)
  expect_message(
    predict(fit, newdata = sleepstudy, dpar = "mu"),
    "omit fitted random effects",
    class = "drmTMB_predict_newdata_random_effects_message"
  )

  withr::local_options(rlib_message_verbosity = "default")
  # The first call shows the message only if nothing has shown it yet.
  suppressMessages(predict(fit, newdata = sleepstudy, dpar = "mu"))
  expect_length(
    capture_messages(predict(fit, newdata = sleepstudy, dpar = "mu")),
    0L
  )
})

test_that("predict(newdata) without the grouping column gets the same message", {
  skip_on_cran()
  set.seed(331127)
  n <- 80
  dat <- data.frame(
    x = rnorm(n),
    g = factor(sample(1:4, n, TRUE)),
    y = rnorm(n)
  )
  fit <- drmTMB(
    drm_formula(y ~ x + (1 | g), sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE, parallel = "none")
  )
  withr::local_options(rlib_message_verbosity = "verbose")
  expect_message(
    pred <- predict(fit, newdata = data.frame(x = 0)),
    class = "drmTMB_predict_newdata_random_effects_message"
  )
  expect_true(is.finite(pred))

  fixed <- drmTMB(
    drm_formula(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE, parallel = "none")
  )
  expect_length(
    capture_messages(predict(fixed, newdata = data.frame(x = 0))),
    0L
  )
})

# Leaving the grouping column out is the documented population-level
# prediction, and the package's own grids do it, so it must stay free of
# warnings; the once-per-session message above is the only notice (#1916).
test_that("population-level predictions without the grouping column do not warn (#2005)", {
  skip_on_cran()
  set.seed(331127)
  n <- 80
  dat <- data.frame(
    x = rnorm(n),
    g = factor(sample(1:4, n, TRUE)),
    y = rnorm(n)
  )
  fit <- drmTMB(
    drm_formula(y ~ x + (1 | g), sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE, parallel = "none")
  )
  grid <- prediction_grid(fit, focal = "x", at = list(x = c(-1, 0, 1)))
  grid$g <- NULL
  suppressMessages({
    expect_no_warning(predict(fit, newdata = data.frame(x = 0)))
    expect_no_warning(predict(fit, newdata = data.frame(x = 0)))
    expect_no_warning(predict(fit, newdata = grid))
    expect_no_warning(predict_parameters(fit, newdata = grid))
    expect_no_warning(centile_chart(fit, covariate = "x"))
  })
})
