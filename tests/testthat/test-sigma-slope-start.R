# Wave 2 (ML robustness): gaussian_sigma_fixed_start used to discard ALL scale
# slopes when its log-abs-residual heuristic looked too large (predicted spread
# > 8 or |coef| > 5), handing a legitimately strong scale-heterogeneity model a
# flat intercept-only start. It now shrinks an over-large slope start toward zero
# (direction preserved, bounded) instead of zeroing it.

test_that("an extreme scale-slope start is shrunk and bounded, not discarded", {
  set.seed(1)
  n <- 300
  z <- stats::rnorm(n)
  X_sigma <- cbind(`(Intercept)` = 1, z = z)
  # A very strong scale-z relationship makes the raw heuristic exceed the bounds.
  resid <- stats::rnorm(n, 0, exp(-0.5 + 3 * z))
  start <- gaussian_sigma_fixed_start(
    resid = resid,
    X_sigma = X_sigma,
    sigma0 = 0.6,
    sigma_floor = 1e-4,
    observed_y = rep(TRUE, n)
  )
  # the slope is retained (non-zero), not discarded to a flat intercept-only start
  expect_gt(abs(start[["z"]]), 0)
  # but bounded: |slope| <= 5 and the slope-driven predictor spread <= 8
  expect_lte(abs(start[["z"]]), 5 + 1e-8)
  eta_slope <- as.vector(X_sigma[, "z", drop = FALSE] %*% start[["z"]])
  expect_lte(diff(range(eta_slope)), 8 + 1e-6)
})

test_that("a moderate scale-slope start is retained", {
  set.seed(2)
  n <- 300
  z <- stats::rnorm(n)
  X_sigma <- cbind(`(Intercept)` = 1, z = z)
  resid <- stats::rnorm(n, 0, exp(-0.5 + 0.3 * z))
  start <- gaussian_sigma_fixed_start(
    resid = resid,
    X_sigma = X_sigma,
    sigma0 = 0.6,
    sigma_floor = 1e-4,
    observed_y = rep(TRUE, n)
  )
  # a moderate slope is recovered with the expected sign and is not zeroed
  expect_gt(start[["z"]], 0)
})

test_that("an intercept-only sigma start is returned unchanged", {
  set.seed(3)
  n <- 100
  X_sigma <- cbind(`(Intercept)` = rep(1, n))
  start <- gaussian_sigma_fixed_start(
    resid = stats::rnorm(n, 0, 0.6),
    X_sigma = X_sigma,
    sigma0 = 0.6,
    sigma_floor = 1e-4,
    observed_y = rep(TRUE, n)
  )
  expect_length(start, 1L)
  expect_equal(unname(start[[1L]]), log(0.6))
})

test_that("sigma start uses -E[log|Z|] bias correction 0.6351814, not 0.5*log(pi/2)", {
  # For |resid| = 1 everywhere, log(|resid|) = 0 so the OLS intercept equals the
  # bias correction constant directly (refs #710 item 2).
  n <- 20
  z <- seq(-1, 1, length.out = n)
  X_sigma <- cbind(`(Intercept)` = 1, z = z)
  start <- gaussian_sigma_fixed_start(
    resid = rep(1, n),
    X_sigma = X_sigma,
    sigma0 = 1,
    sigma_floor = 1e-4,
    observed_y = rep(TRUE, n)
  )
  expect_equal(unname(start[["(Intercept)"]]), 0.6351814, tolerance = 1e-7)
  expect_equal(unname(start[["z"]]), 0, tolerance = 1e-12)
})
