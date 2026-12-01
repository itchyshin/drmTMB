test_that("predict() aborts with supported type choices for an invalid type (#1864)", {
  set.seed(1126)
  dat <- data.frame(y = stats::rnorm(40), x = stats::rnorm(40))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  err <- NULL
  tryCatch(predict(fit, type = "terms"), error = function(e) err <<- conditionMessage(e))
  expect_match(err, "type")
  expect_match(err, "response")
  expect_match(err, "link")
  expect_match(err, "quantile")
  expect_match(err, "mean")
  expect_no_match(err, "'arg' should be one of")
  expect_length(predict(fit, type = "link"), nrow(dat))
})