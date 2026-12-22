test_that("terms() on a fit points to the stored location terms (#1948)", {
  set.seed(20261127)
  dat <- data.frame(
    y = 0.3 + 0.5 * stats::rnorm(60) + stats::rnorm(60, sd = 0.5),
    x = stats::rnorm(60),
    z = stats::rnorm(60)
  )
  fit <- suppressWarnings(
    drmTMB(bf(y ~ x, sigma ~ z), family = gaussian(), data = dat)
  )
  # stats::terms() dispatches only if the method is registered.
  expect_error(stats::terms(fit), "fit$model$terms$mu`", fixed = TRUE)
  # The accessor named in the message works.
  expect_s3_class(fit$model$terms$mu, "terms")
  expect_equal(
    nrow(stats::model.frame(fit$model$terms$mu, data = dat)),
    nrow(dat)
  )
})

test_that("terms() on a bivariate fit names mu1 (#1948)", {
  set.seed(20261128)
  dat <- data.frame(x = stats::rnorm(80))
  dat$y1 <- 0.2 + 0.4 * dat$x + stats::rnorm(80)
  dat$y2 <- -0.1 + 0.3 * dat$x + stats::rnorm(80)
  fit <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x),
    family = biv_gaussian(),
    data = dat
  )
  expect_error(stats::terms(fit), "fit$model$terms$mu1`", fixed = TRUE)
  expect_s3_class(fit$model$terms$mu1, "terms")
})
