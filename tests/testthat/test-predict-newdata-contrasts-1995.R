# #1995: predict(newdata=) must reuse the factor coding the fit used.

make_contrast_data_1995 <- function() {
  set.seed(11)
  f <- factor(rep(c("a", "b", "c"), each = 15))
  d <- data.frame(
    y = 1 + 2 * (f == "b") + 4 * (f == "c") + stats::rnorm(45, sd = 0.05),
    f = f
  )
  d
}

test_that("predict(newdata=) matches predict() for sum and Helmert contrasts", {
  d <- make_contrast_data_1995()
  stats::contrasts(d$f) <- stats::contr.sum(3)
  fit <- drmTMB(bf(y ~ f, sigma ~ 1), data = d, control = drm_control(se = FALSE))
  expect_equal(
    as.numeric(predict(fit, newdata = d)), as.numeric(predict(fit)),
    tolerance = 1e-10
  )
  expect_equal(
    as.numeric(predict(fit, newdata = d)),
    as.numeric(stats::predict(stats::lm(y ~ f, d), newdata = d)),
    tolerance = 1e-4
  )
  stats::contrasts(d$f) <- stats::contr.helmert(3)
  fit_h <- drmTMB(bf(y ~ f, sigma ~ 1), data = d, control = drm_control(se = FALSE))
  expect_equal(
    as.numeric(predict(fit_h, newdata = d)), as.numeric(predict(fit_h)),
    tolerance = 1e-10
  )
})

test_that("sigma ~ f newdata prediction reuses fit-time contrasts", {
  d <- make_contrast_data_1995()
  stats::contrasts(d$f) <- stats::contr.sum(3)
  fit <- drmTMB(bf(y ~ 1, sigma ~ f), data = d, control = drm_control(se = FALSE))
  expect_equal(
    as.numeric(predict(fit, newdata = d, dpar = "sigma")),
    as.numeric(predict(fit, dpar = "sigma")),
    tolerance = 1e-10
  )
})

test_that("options(contrasts) changes after the fit do not change prediction", {
  d <- make_contrast_data_1995()
  old <- options(contrasts = c("contr.sum", "contr.poly"))
  on.exit(options(old), add = TRUE)
  d2 <- data.frame(y = d$y, f = factor(d$f))
  fit <- drmTMB(bf(y ~ f, sigma ~ 1), data = d2, control = drm_control(se = FALSE))
  options(contrasts = c("contr.treatment", "contr.poly"))
  expect_equal(
    as.numeric(predict(fit, newdata = d2)), as.numeric(predict(fit)),
    tolerance = 1e-10
  )
})
