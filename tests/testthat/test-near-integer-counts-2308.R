# A count accepted by the integer check but stored as 0.99999999999999989 must
# be fitted as 1. The hurdle and zero-inflated likelihoods split on the integer
# cast or on exact equality with zero, so unrounded counts were misclassified.

near_integer_count_data <- function() {
  set.seed(1)
  one <- (1 / 49) * 49
  y <- c(rep(one, 30), rep(0, 20), pmax(2, stats::rnbinom(50, mu = 4, size = 2)))
  data.frame(y = y, ry = round(y))
}

expect_same_as_rounded <- function(family, form_y, form_ry, dat) {
  fit <- suppressWarnings(drmTMB(form_y, family = family, data = dat))
  ref <- suppressWarnings(drmTMB(form_ry, family = family, data = dat))
  testthat::expect_identical(unname(fit$model$y), dat$ry)
  testthat::expect_equal(fit$opt$par, ref$opt$par, tolerance = 1e-10)
  testthat::expect_equal(
    as.numeric(logLik(fit)),
    as.numeric(logLik(ref)),
    tolerance = 1e-10
  )
}

test_that("hurdle Poisson treats a count of 1 up to rounding as 1", {
  dat <- near_integer_count_data()
  expect_true(any(dat$y > 0 & dat$y < 1))
  expect_same_as_rounded(
    truncated_poisson(),
    bf(y ~ 1, hu ~ 1),
    bf(ry ~ 1, hu ~ 1),
    dat
  )
})

test_that("hurdle NB2 treats a count of 1 up to rounding as 1", {
  expect_same_as_rounded(
    truncated_nbinom2(),
    bf(y ~ 1, sigma ~ 1, hu ~ 1),
    bf(ry ~ 1, sigma ~ 1, hu ~ 1),
    near_integer_count_data()
  )
})

test_that("zero-inflated NB2 treats a count of 1 up to rounding as 1", {
  expect_same_as_rounded(
    nbinom2(),
    bf(y ~ 1, sigma ~ 1, zi ~ 1),
    bf(ry ~ 1, sigma ~ 1, zi ~ 1),
    near_integer_count_data()
  )
})

test_that("zero-inflated Poisson treats a count of 0 up to rounding as 0", {
  dat <- near_integer_count_data()
  dat$y[dat$ry == 0] <- 1 - (1 / 49) * 49
  expect_true(all(dat$y[dat$ry == 0] > 0))
  expect_same_as_rounded(
    stats::poisson(),
    bf(y ~ 1, zi ~ 1),
    bf(ry ~ 1, zi ~ 1),
    dat
  )
})

test_that("zero-truncated families refuse a count of 0 up to rounding", {
  dat <- data.frame(y = c(1 - (1 / 49) * 49, 1, 2, 3, 4, 2))
  expect_error(
    drmTMB(bf(y ~ 1), family = truncated_poisson(), data = dat),
    "positive integer"
  )
  expect_error(
    drmTMB(bf(y ~ 1, sigma ~ 1), family = truncated_nbinom2(), data = dat),
    "positive integer"
  )
})
