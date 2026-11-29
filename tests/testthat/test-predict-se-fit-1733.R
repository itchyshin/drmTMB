test_that("predict() names se.fit instead of the generic reserved dots error (#1733)", {
  set.seed(1126)
  dat <- data.frame(y = stats::rnorm(40), x = stats::rnorm(40))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  expect_error(predict(fit, se.fit = TRUE), "se\\.fit")
  expect_error(
    predict(fit, se.fit = TRUE),
    "does not compute standard errors",
    fixed = TRUE
  )
  expect_no_error(predict(fit, newdata = data.frame(x = 0)))
})