test_that("the calibrated Gaussian adapter verifies boundary conditions", {
  n <- 24L
  X <- cbind(1, seq_len(n) / n)
  group <- model.matrix(~ factor(rep(1:6, each = 4)) - 1)
  K <- tcrossprod(group)
  y <- rep(c(-2, -1, 1, 2, -.5, .4), each = 4) + rep(c(-.4, .1, -.2, .5), 6)
  pairs <- list(matrix(y, n, 2), matrix(y, n, 2), matrix(NA_real_, n, 2))
  set <- calibrated_confset(y, X, K, target = "repeatability", grid = c(0, .5, 1),
                            nsim = 2L, draws = pairs)
  expect_true(set$experimental)
  expect_identical(set$tests$fit_status, c("ok", "ok", "singular_covariance"))
  expect_equal(set$tests$skipped, c(0, 0, 2))
  expect_identical(set$status, "partial_set")
  expect_identical(calibrated_confset(drop(X %*% c(2, 1)), X, K, grid = c(0, 1))$status,
                   "undefined_total")
  expect_error(calibrated_confset(y, X, diag(n) + tcrossprod(X), grid = c(0, 1)),
               "cannot be separated")

  K <- K * .85 + .15 * diag(n)
  set.seed(811)
  saved <- .Random.seed
  set <- calibrated_confset(y, X, K, target = "icc", grid = c(0, .5, 1), nsim = 2L)
  expect_identical(set$target, "icc")
  expect_identical(set$tests$fit_status, rep("ok", 3))
  expect_identical(saved, .Random.seed)
  expect_true(calibrated_confset(y, X, K, target = "variance", grid = c(0, 2),
                                 nsim = 2L, draws = pairs[1:2])$upper_tail_unresolved)
})

test_that("the one-sided search refines a near-zero interior minimum", {
  optimum <- drmTMB:::.drm_cal_minimum(function(x) (x - .004)^2, 0, 1)
  expect_equal(optimum$where, .004, tolerance = 1e-8)
  expect_lt(optimum$value, 1e-16)
})
