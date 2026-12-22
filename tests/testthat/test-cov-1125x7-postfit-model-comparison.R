# Model comparison helpers on fitted objects (R/model-comparison.R).

cov_1125x7_cmp <- function() {
  set.seed(112583)
  dat <- data.frame(y = stats::rnorm(18), x = stats::rnorm(18))
  list(
    full = drmTMB(bf(y ~ x, sigma ~ 1), data = dat, control = drm_control(se = FALSE)),
    null = drmTMB(bf(y ~ 1, sigma ~ 1), data = dat, control = drm_control(se = FALSE))
  )
}

test_that("AIC(), BIC(), and aicc() read df and nobs from drmTMB fits", {
  fits <- cov_1125x7_cmp()
  full <- fits$full
  null <- fits$null
  expect_equal(full$nobs, 18L)
  expect_equal(full$df, 3L)
  ll <- as.numeric(logLik(full))
  expect_equal(AIC(full), -2 * ll + 2 * 3)
  expect_equal(BIC(full), -2 * ll + log(18) * 3)
  expect_equal(aicc(full), AIC(full) + 2 * 3 * 4 / (18 - 3 - 1))
  expect_equal(AIC(null), -2 * as.numeric(logLik(null)) + 2 * 2)
})

test_that("logLik() methods expose dfs for nested Gaussian models", {
  fits <- cov_1125x7_cmp()
  expect_gt(attr(logLik(fits$full), "df"), attr(logLik(fits$null), "df"))
  expect_gte(
    as.numeric(logLik(fits$full)),
    as.numeric(logLik(fits$null)) - 1e-8
  )
})

test_that("aicc() applies the small-sample correction to Poisson and binomial fits", {
  set.seed(112584)
  dat <- data.frame(y = stats::rbinom(20, 1, 0.5), x = stats::rnorm(20))
  bin <- drmTMB(bf(y ~ x), family = binomial(), data = dat, control = drm_control(se = FALSE))
  # Two parameters and 20 rows: correction 2 * 2 * 3 / 17.
  expect_equal(aicc(bin), AIC(bin) + 12 / 17)
  dat2 <- data.frame(y = stats::rpois(20, 2), x = stats::rnorm(20))
  pois <- drmTMB(bf(y ~ x), family = poisson(), data = dat2, control = drm_control(se = FALSE))
  expect_equal(aicc(pois), AIC(pois) + 12 / 17)
})