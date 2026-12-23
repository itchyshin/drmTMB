# Issue #1700: model.frame() on a drmTMB fit must not return the internal TMB
# specification stored in fit$model.

test_that("model.frame() on a fit points to the stored location frame (#1700)", {
  set.seed(1700)
  dat <- data.frame(
    y = stats::rnorm(24),
    x = stats::rnorm(24),
    z = stats::rnorm(24)
  )
  dat$y[[4L]] <- NA_real_
  fit <- drmTMB(bf(y ~ x, sigma ~ z), family = gaussian(), data = dat)
  # stats::model.frame() dispatches only if the method is registered.
  expect_error(
    stats::model.frame(fit),
    "fit$model$model_frame$mu`",
    fixed = TRUE,
    class = "drmTMB_model_frame"
  )
  # The accessor named in the message works.
  expect_s3_class(fit$model$model_frame$mu, "data.frame")
  expect_equal(nrow(fit$model$model_frame$mu), 23L)

  dropped <- drmTMB(
    bf(y ~ x, sigma ~ z),
    family = gaussian(),
    data = dat,
    control = drm_control(keep_model_frame = FALSE)
  )
  expect_error(
    stats::model.frame(dropped),
    "keep_model_frame = TRUE",
    class = "drmTMB_model_frame"
  )
})

test_that("model.frame() on a bivariate fit names mu1 (#1700)", {
  set.seed(1701)
  dat <- data.frame(x = stats::rnorm(80))
  dat$y1 <- 0.2 + 0.4 * dat$x + stats::rnorm(80)
  dat$y2 <- -0.1 + 0.3 * dat$x + stats::rnorm(80)
  fit <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x),
    family = biv_gaussian(),
    data = dat
  )
  expect_error(
    stats::model.frame(fit),
    "fit$model$model_frame$mu1`",
    fixed = TRUE,
    class = "drmTMB_model_frame"
  )
  expect_s3_class(fit$model$model_frame$mu1, "data.frame")
})

test_that("model.frame() does not return Julia bridge metadata (#1700)", {
  fake <- structure(
    list(model = list(model_type = "gaussian"), data = data.frame(y = 1)),
    class = "drmTMB_julia"
  )
  expect_error(
    stats::model.frame(fake),
    "julia",
    class = "drmTMB_model_frame"
  )
})
