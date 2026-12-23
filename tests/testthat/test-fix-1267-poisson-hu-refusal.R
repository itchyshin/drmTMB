test_that("poisson() documents refusal of hu (#1267)", {
  dat <- data.frame(y = rpois(20, 2), x = rnorm(20), w = rnorm(20))
  # cli stores the header in $message and the hurdle bullet on the condition
  # body. conditionMessage() is the string that contains truncated_nbinom2.
  err <- tryCatch(
    drmTMB(bf(y ~ 1 + x, hu ~ 1 + w), family = poisson(), data = dat),
    error = function(e) conditionMessage(e)
  )
  expect_match(err, "Hurdle")
  expect_match(err, "truncated_nbinom2")
})