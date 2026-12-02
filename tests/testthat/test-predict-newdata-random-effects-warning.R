test_that("predict(newdata) warns once per session that random effects are omitted (#1870)", {
  skip_on_cran()
  skip_if_not_installed("lme4")
  data(sleepstudy, package = "lme4")
  fit <- drmTMB(
    bf(mu = Reaction ~ Days + (1 | Subject)),
    family = gaussian(),
    data = sleepstudy,
    control = drm_control(se = FALSE, parallel = "none")
  )
  expect_equal(
    length(capture_messages(predict(fit, dpar = "mu"))),
    0L
  )
  msgs <- capture_messages(predict(fit, newdata = sleepstudy, dpar = "mu"))
  expect_length(msgs, 1L)
  expect_match(msgs[[1]], "omit fitted random effects")
  expect_equal(
    length(capture_messages(predict(fit, newdata = sleepstudy, dpar = "mu"))),
    0L
  )
})

test_that("predict(newdata) warns when RE grouping columns are omitted (#1916, option B)", {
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
  pred <- predict(fit, newdata = data.frame(x = 0))
  expect_true(is.finite(pred))
  msgs <- capture_messages(
    predict(fit, newdata = data.frame(x = c(0, 1)))
  )
  expect_length(msgs, 1L)
  expect_match(msgs[[1]], "omit fitted random effects")
})