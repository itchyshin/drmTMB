testthat::test_that("cumulative-logit CDF steps only at integer categories", {
  dpq <- drmTMB:::drm_family_dpq_cumulative_logit()
  y <- c(-Inf, 0, 0.75, 1, 1.25, 1.75, 2, 2.75, 3, 3.75, Inf)
  params <- data.frame(mu = rep(0.2, length(y)), CP1 = -0.5, CP2 = 0.8)
  f1 <- stats::plogis(-0.5 - 0.2)
  f2 <- stats::plogis(0.8 - 0.2)
  expected <- c(0, 0, 0, f1, f1, f1, f2, f2, 1, 1, 1)
  testthat::expect_equal(dpq$p(y, params), expected, tolerance = 1e-12)
})

testthat::test_that("cumulative-logit PMF has mass only on integer categories", {
  dpq <- drmTMB:::drm_family_dpq_cumulative_logit()
  y <- c(-Inf, -1, 0, 0.75, 1, 1.25, 1.75, 2, 2.75, 3, 3.25, 4, Inf)
  params <- data.frame(
    mu = rep(0.2, length(y)), CP1 = -0.5, CP2 = 0.8, disc = 1.4
  )
  f1 <- stats::plogis(1.4 * (-0.5 - 0.2))
  f2 <- stats::plogis(1.4 * (0.8 - 0.2))
  expected <- numeric(length(y))
  expected[y %in% 1:3] <- c(f1, f2 - f1, 1 - f2)
  mass <- dpq$d(y, params)
  testthat::expect_equal(mass, expected, tolerance = 1e-12)
  testthat::expect_equal(sum(mass), 1, tolerance = 1e-12)
  testthat::expect_equal(dpq$d(y, params, log = TRUE), log(expected))
})

testthat::test_that("cumulative-logit PMF preserves missing values on both scales", {
  dpq <- drmTMB:::drm_family_dpq_cumulative_logit()
  y <- c(NA_real_, NaN, 1.75, 2)
  params <- data.frame(mu = rep(0, length(y)), CP1 = 0)
  testthat::expect_identical(dpq$d(y, params), c(NA_real_, NaN, 0, 0.5))
  testthat::expect_identical(
    dpq$d(y, params, log = TRUE), c(NA_real_, NaN, -Inf, log(0.5))
  )
})

testthat::test_that("symmetric skew-normal quantiles match normal quantiles at all scales", {
  dpq <- drmTMB:::drm_family_dpq_skew_normal()
  u <- rep(c(0.05, 0.25, 0.5, 0.75, 0.95), times = 3)
  sigma <- rep(c(1e-12, 1, 1e8), each = 5)
  params <- data.frame(mu = 0, sigma = sigma, nu = 0)
  standardized <- dpq$q(u, params) / sigma
  testthat::expect_equal(standardized, stats::qnorm(u), tolerance = 1e-7)
})

testthat::test_that("skew-normal quantile inversion is scale-equivariant with slant", {
  dpq <- drmTMB:::drm_family_dpq_skew_normal()
  probs <- c(0.05, 0.25, 0.5, 0.75, 0.95)
  u <- rep(probs, times = 3)
  sigma <- rep(c(1e-12, 1, 1e8), each = length(probs))
  for (nu in c(-2, 2)) {
    params <- data.frame(mu = 0.3 * sigma, sigma = sigma, nu = nu)
    quantiles <- dpq$q(u, params)
    standardized <- (quantiles - params$mu) / sigma
    reference <- standardized[sigma == 1]
    testthat::expect_equal(
      standardized, rep(reference, times = 3), tolerance = 1e-8
    )
    testthat::expect_equal(dpq$p(quantiles, params), u, tolerance = 1e-7)
  }
})
