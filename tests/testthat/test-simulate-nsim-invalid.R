# Invalid `nsim` must not leak base-R `replicate()` / `names<-` errors (#1696).

test_that("simulate() aborts when nsim is not a positive whole number", {
  dat <- data.frame(y = rnorm(20), x = rnorm(20))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  expect_error(simulate(fit, nsim = 0), "nsim")
  expect_error(simulate(fit, nsim = 0), "positive whole number")
  expect_error(simulate(fit, nsim = -1), "positive whole number")
  expect_error(simulate(fit, nsim = NA), "positive whole number")
  expect_error(simulate(fit, nsim = Inf), "positive whole number")
  expect_error(simulate(fit, nsim = 1e-12), "positive whole number")
  for (bad in list(TRUE, "2", c(1, 2), numeric(0), 1e10)) {
    expect_error(
      simulate(fit, nsim = bad),
      "one positive whole number",
      class = "rlang_error"
    )
  }
  # Ten times 0.1 falls just below 1.
  expect_identical(ncol(simulate(fit, nsim = sum(rep(0.1, 10)), seed = 1)), 1L)
})
