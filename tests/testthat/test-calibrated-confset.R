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

test_that("a constrained variance fit finds a mode next to the residual boundary", {
  # Nearly all variation is between the 7 pairs. Fixing the structured variance
  # well below its estimate gives a likelihood in the residual variance with two
  # modes, and the better one is very close to zero.
  group <- model.matrix(~ factor(rep(1:7, each = 2L)) - 1)
  K <- tcrossprod(group)
  X <- matrix(1, 14L, 1L)
  y <- rep(c(-3, -2, -1, 0, 1, 2, 3), each = 2L) + rep(c(-.005, .005), 7L)
  d <- drmTMB:::.drm_cal_design(X, K, FALSE)
  response <- drmTMB:::.drm_cal_response(d, y)
  a <- .1 * var(y)
  fit <- drmTMB:::.drm_cal_fixed(d, response, "variance", a)
  dense <- function(log_b) {
    V <- a * K + exp(log_b) * diag(14L)
    r <- y - sum(solve(V, y)) / sum(solve(V, X))
    (14 * log(2 * pi) + as.numeric(determinant(V)$modulus) + sum(r * solve(V, r))) / 2
  }
  grid <- seq(log(1e-8), log(100), length.out = 2000L)
  expect_lte(fit$nll, min(vapply(grid, dense, numeric(1))) + 1e-8)
})

test_that("calibrated correlation matches a paired REML solution and flags zero variance", {
  # Four equal pairs give K eigenvalues 2 (pair means) and 0 (differences).
  # Removing the intercept leaves 3 mean contrasts and 4 pair differences.
  a <- rep(c(-1, -1, 1, 1), each = 2L)
  b <- rep(c(-1, 1, -1, 1), each = 2L)
  e <- rep(c(-.5, .5), 4L)
  Y <- cbind(a + e, .5 * a + b + a * e)
  X <- matrix(1, 8L, 1L)
  K <- kronecker(diag(4), matrix(1, 2L, 2L))
  # The difference covariance is I/2. Subtract it from the mean-contrast
  # covariance and divide by 2 to obtain the structured covariance.
  P <- matrix(c(13, 8, 8, 17), 2L) / 12
  rho <- P[1, 2] / sqrt(P[1, 1] * P[2, 2])
  grid <- c(-1, rho, 1)
  panels <- rep(list(cbind(c(Y), c(Y))), length(grid))
  result <- calibrated_correlation_set(Y, X, K, grid = grid, nsim = 2L, draws = panels)
  expect_true(result$experimental)
  expect_identical(result$fit_status, "ok")
  expect_equal(result$estimate, rho, tolerance = 1e-6)
  expect_lt(abs(result$tests$lr[2]), 1e-7)
  expect_identical(result$tests$status[2], "retain")
  expect_identical(result$tests$failed[2], 0L)

  # The first trait has no between-pair variation. Its structured
  # correlation is undefined, even when the observed traits have variation.
  zero <- calibrated_correlation_set(cbind(e, b + a * e), X, K, grid = grid, nsim = 2L)
  expect_identical(zero$fit_status, "undefined_target")
  expect_true(is.na(zero$estimate))
  expect_true(all(zero$tests$skipped == 2L))
})

test_that("a constrained correlation fit finds a lower zero-variance face", {
  # Every interior start settles at a local minimum, but setting the first
  # structured standard deviation to zero fits the data better.
  set.seed(58, kind = "Mersenne-Twister", normal.kind = "Inversion")
  K <- tcrossprod(model.matrix(~ factor(rep(1:5, each = 2L)) - 1))
  X <- matrix(1, 10L, 1L)
  block <- function(a, b, r) matrix(c(a^2, r * a * b, r * a * b, b^2), 2L)
  V <- kronecker(block(.5, .5, -.8), K) + kronecker(block(1, 1, .5), diag(10L))
  Y <- round(matrix(crossprod(chol(V), rnorm(20L)), 10L), 2L)
  d <- drmTMB:::.cal_corr_design(Y, X, K)
  fit <- drmTMB:::.cal_corr_fit(d, .5)
  face <- stats::nlminb(c(.5, 1, 1, 0), function(w) {
    drmTMB:::.cal_corr_nll(d, c(0, w[1L], .5, w[2:4]))
  }, lower = c(0, 0, 0, -.99), upper = c(20, 20, 20, .99))
  expect_lte(fit$nll, face$objective + 1e-6)
  expect_identical(fit$status, "undefined_constraint")
})
