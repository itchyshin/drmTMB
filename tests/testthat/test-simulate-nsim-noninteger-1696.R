test_that("simulate() aborts on non-integer nsim", {
  set.seed(1)
  dat <- data.frame(y = stats::rnorm(20), x = stats::rnorm(20))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)

  expect_error(simulate(fit, nsim = 1.5), "whole number")
  expect_error(simulate(fit, nsim = 2 + 1e-6), "whole number")
  expect_identical(ncol(simulate(fit, nsim = 2L, seed = 1)), 2L)
})

test_that("simulate() rounds nsim that is whole up to floating-point noise", {
  set.seed(1)
  dat <- data.frame(y = stats::rnorm(20), x = stats::rnorm(20))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)

  # 0.29 * 100 falls just below 29 and 0.07 * 100 just above 7.
  expect_identical(
    simulate(fit, nsim = 0.29 * 100, seed = 1),
    simulate(fit, nsim = 29, seed = 1)
  )
  expect_identical(ncol(simulate(fit, nsim = 0.07 * 100, seed = 1)), 7L)
})
