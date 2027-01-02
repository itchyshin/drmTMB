# refs #2214: fresh binomial/beta-binomial distribution tables must reject
# fractional trial totals on newdata. Positive whole numbers, including
# numeric 10 and integer 10L, remain valid.

binomial_fractional_trials_fit <- function() {
  set.seed(2214)
  n <- 48
  x <- seq(-1, 1, length.out = n)
  trials <- rep(8:11, length.out = n)
  success <- stats::rbinom(n, size = trials, prob = stats::plogis(-0.2 + 0.4 * x))
  dat <- data.frame(success = success, failure = trials - success, x = x)
  drmTMB(
    bf(cbind(success, failure) ~ x),
    family = binomial(),
    data = dat,
    control = drm_control(se = FALSE)
  )
}

test_that("fitted_distribution() and exceedance() reject fractional binomial trials on newdata (#2214)", {
  fit <- binomial_fractional_trials_fit()
  nd_frac <- data.frame(x = 0, trials = 3.5)

  expect_error(
    fitted_distribution(fit, newdata = nd_frac),
    "positive whole numbers"
  )
  expect_error(
    exceedance(fit, 2, newdata = nd_frac),
    "positive whole numbers"
  )
  expect_error(
    fitted_distribution(fit, newdata = data.frame(x = c(-1, 0, 1), trials = c(10, 3.5, 8))),
    "positive whole numbers"
  )
})

test_that("fitted_distribution() keeps positive whole binomial trials, including 10 and 10L (#2214)", {
  fit <- binomial_fractional_trials_fit()

  fd_num <- fitted_distribution(fit, newdata = data.frame(x = 0, trials = 10))
  expect_equal(fd_num$params$trials, 10)
  expect_true(is.finite(fd_num$d(2)))
  expect_true(is.finite(fd_num$p(2)))
  expect_true(is.finite(fd_num$q(0.81)))
  expect_true(is.finite(exceedance(fit, 2, newdata = data.frame(x = 0, trials = 10))))

  fd_int <- fitted_distribution(fit, newdata = data.frame(x = 0, trials = 10L))
  expect_equal(fd_int$params$trials, 10)
  expect_equal(fd_int$d(2), fd_num$d(2))
  expect_equal(fd_int$p(2), fd_num$p(2))
  expect_equal(fd_int$q(0.81), fd_num$q(0.81))
})

test_that("drm_newdata_trials() still rejects non-positive binomial trials (#2214)", {
  fit <- binomial_fractional_trials_fit()
  expect_error(
    fitted_distribution(fit, newdata = data.frame(x = 0, trials = 0)),
    "positive and non-missing"
  )
})

test_that("beta_binomial newdata uses the same whole-number trials rule (#2214)", {
  set.seed(2214)
  n <- 60
  x <- seq(-1, 1, length.out = n)
  z <- rep(c(-0.5, 0, 0.5), length.out = n)
  trials <- rep(10:13, length.out = n)
  success <- stats::rbinom(n, size = trials, prob = stats::plogis(0.2 + 0.3 * x))
  dat <- data.frame(success = success, failure = trials - success, x = x, z = z)
  fit <- drmTMB(
    bf(cbind(success, failure) ~ x, sigma ~ z),
    family = beta_binomial(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  expect_error(
    fitted_distribution(fit, newdata = data.frame(x = 0, z = 0, trials = 3.5)),
    "positive whole numbers"
  )
  fd <- fitted_distribution(fit, newdata = data.frame(x = 0, z = 0, trials = 10L))
  expect_equal(fd$params$trials, 10)
})
