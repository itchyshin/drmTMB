# MLE-nonexistence is included in the adopted convergence classification.
# Recipes are the sweep-oct16 t4 cells named in #1553, #1270, and #1469.

t4_r_seed <- function(k, r) {
  as.integer((20261016400 + 100 * (k - 1) + (r - 1)) %% 2^31)
}

t4_rng <- function(k, r) {
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(t4_r_seed(k, r))
}

test_that("LP screen: complete, quasi-complete, overlapping, Poisson ray", {
  X <- cbind(1, c(-3, -2, -1, 1, 2, 3))
  d <- drmTMB:::drm_detect_separation(X, c(0, 0, 0, 1, 1, 1), c(1, 1, 1, 0, 0, 0))
  expect_true(d$separated)
  expect_identical(d$flagged, c(1L, 2L))
  expect_true(d$conclusive)

  xq <- c(-2, -1, 0, 0, 1, 2)
  dq <- drmTMB:::drm_detect_separation(
    cbind(1, xq), c(0, 0, 0, 1, 1, 1), c(1, 1, 1, 0, 0, 0)
  )
  expect_true(dq$separated)
  expect_identical(dq$flagged, 2L)

  xo <- c(-3, -2, -1, 1, 2, 3)
  yo <- c(0, 1, 0, 1, 0, 1)
  do <- drmTMB:::drm_detect_separation(cbind(1, xo), yo, 1 - yo)
  expect_false(do$separated)

  # Poisson all-zero: s = 0, ntr = 1 on every row
  y0 <- rep(0, 6)
  sf <- drmTMB:::drm_count_family_success_failure(y0)
  d0 <- drmTMB:::drm_detect_separation(cbind(1, xo), sf$successes, sf$failures)
  expect_true(d0$separated)

  # Poisson positives only at max(x)
  yp <- c(0, 0, 0, 0, 0, 2)
  sf <- drmTMB:::drm_count_family_success_failure(yp)
  dp <- drmTMB:::drm_detect_separation(cbind(1, xo), sf$successes, sf$failures)
  expect_true(dp$separated)

  # Ordinary Poisson overlap
  yok <- c(0, 1, 0, 2, 1, 3)
  sf <- drmTMB:::drm_count_family_success_failure(yok)
  dok <- drmTMB:::drm_detect_separation(cbind(1, xo), sf$successes, sf$failures)
  expect_false(dok$separated)
})

test_that("bin_complete r01 is degenerate and receives an MLE warning (#1270)", {
  t4_rng(7, 1)
  x <- rnorm(50)
  d <- data.frame(y = as.integer(x > 0), x = x)
  fit <- drmTMB(bf(y ~ x), family = binomial(), data = d)
  expect_false(is_converged(fit))
  expect_identical(convergence_status(fit), "degenerate")
  chk <- check_drm(fit)
  expect_false(isTRUE(attr(chk, "ok")))
  row <- chk[chk$check == "mle_existence", ]
  expect_identical(row$status, "warning")
  expect_identical(row$value, "binomial_separation")
})

test_that("overlapping binomial control stays converged", {
  set.seed(20261016)
  x <- seq(-2, 2, length.out = 40)
  y <- rbinom(40, 1, plogis(-0.2 + 0.8 * x))
  # guarantee overlap
  y[c(1, 3, 5)] <- 1L
  y[c(36, 38, 40)] <- 0L
  fit <- drmTMB(bf(y ~ x), family = binomial(), data = data.frame(y, x))
  expect_true(is_converged(fit))
  expect_identical(convergence_status(fit), "converged")
  chk <- check_drm(fit)
  row <- chk[chk$check == "mle_existence", ]
  expect_identical(row$status, "ok")
})

test_that("Poisson MLE nonexistence is degenerate (#1553)", {
  t4_rng(15, 3)
  x <- rnorm(8)
  d3 <- data.frame(y = rpois(8, exp(-1.5 + 0.5 * x)), x = x)
  expect_true(all(d3$y == 0))
  f3 <- drmTMB(bf(y ~ x), family = poisson(), data = d3)
  expect_false(is_converged(f3))
  expect_identical(convergence_status(f3), "degenerate")
  chk3 <- check_drm(f3)
  expect_false(isTRUE(attr(chk3, "ok")))
  expect_identical(chk3$check[chk3$check == "mle_existence"][1], "mle_existence")
  expect_identical(chk3$status[chk3$check == "mle_existence"], "warning")

  t4_rng(15, 25)
  x <- rnorm(8)
  d25 <- data.frame(y = rpois(8, exp(-1.5 + 0.5 * x)), x = x)
  expect_true(sum(d25$y > 0) >= 1)
  expect_true(max(d25$x[d25$y > 0]) == max(d25$x))
  f25 <- drmTMB(bf(y ~ x), family = poisson(), data = d25)
  expect_false(is_converged(f25))
  expect_identical(convergence_status(f25), "degenerate")
})

test_that("ordinary Poisson n=20 stays converged (sibling of #1553)", {
  t4_rng(6, 1)
  x <- rnorm(20)
  d <- data.frame(y = rpois(20, exp(0.5 + 0.5 * x)), x = x)
  fit <- drmTMB(bf(y ~ x), family = poisson(), data = d)
  expect_true(is_converged(fit))
  expect_identical(convergence_status(fit), "converged")
})

test_that("nbinom2 all-zero is degenerate when the Hessian is not positive definite", {
  d <- data.frame(y = rep(0, 12), x = seq(-1, 1, length.out = 12))
  fit <- suppressWarnings(drmTMB(bf(y ~ x, sigma ~ 1), family = nbinom2(), data = d))
  expect_false(fit$pd_hessian)
  expect_false(is_converged(fit))
  expect_identical(convergence_status(fit), "degenerate")
})

test_that("unbounded location-scale is degenerate with an MLE warning (#1469)", {
  t4_rng(1, 6)
  x <- rnorm(8)
  d <- data.frame(y = 1 + 0.5 * x + exp(-0.4 + 0.3 * x) * rnorm(8), x = x)
  fit <- suppressWarnings(drmTMB(bf(y ~ x, sigma ~ x), family = gaussian(), data = d))
  expect_false(is_converged(fit))
  expect_identical(convergence_status(fit), "degenerate")
  chk <- check_drm(fit)
  row <- chk[chk$check == "mle_existence", ]
  expect_identical(row$status, "warning")
  expect_identical(row$value, "unbounded_location_scale")
})

test_that("healthy Gaussian location-scale is not flagged", {
  set.seed(20261016)
  n <- 40
  x <- rnorm(n)
  d <- data.frame(y = 1 + 0.5 * x + exp(-0.4 + 0.3 * x) * rnorm(n), x = x)
  fit <- drmTMB(bf(y ~ x, sigma ~ x), family = gaussian(), data = d)
  expect_true(is_converged(fit))
  expect_identical(convergence_status(fit), "converged")
  chk <- check_drm(fit)
  row <- chk[chk$check == "mle_existence", ]
  expect_identical(row$status, "ok")
})

test_that("unbounded-scale screen covers the continuous sibling families", {
  expect_identical(
    drmTMB:::drm_unbounded_scale_families(),
    c("gaussian", "lognormal", "student", "skew_normal", "gamma")
  )
})

test_that("ray screen also runs on ordinary (1 | g) fits (#1754)", {
  set.seed(20262333)
  G <- 30
  m <- 8
  g <- factor(rep(seq_len(G), each = m))
  u <- rnorm(G, 0, 0.5)[g]
  f <- factor(sample(1:2, G * m, replace = TRUE))
  y <- ifelse(f == 1, 0, rpois(G * m, exp(0.5 + u)))
  d <- data.frame(y = y, f = f, g = g)
  fit <- suppressWarnings(
    drmTMB(bf(y ~ 1 + f + (1 | g)), family = poisson(), data = d)
  )
  expect_false(is_converged(fit))
  expect_identical(convergence_status(fit), "degenerate")
  row <- check_drm(fit)
  row <- row[row$check == "mle_existence", ]
  expect_identical(row$status, "warning")
  expect_identical(row$value, "count_mle_nonexistent")

  # a healthy random-intercept Poisson fit is not flagged
  d$y <- rpois(G * m, exp(0.5 + 0.3 * (as.integer(d$f) - 1) + u))
  ok <- drmTMB(bf(y ~ 1 + f + (1 | g)), family = poisson(), data = d)
  expect_true(is_converged(ok))
})

test_that("separation screen keeps rows whose squared norm would overflow", {
  # Intercept plus a predictor with one huge value. Squaring 1e160 overflowed
  # the row norm to Inf, which zeroed that constraint and dropped it, so the
  # remaining two rows looked separable although the data overlap.
  X <- cbind(1, c(-1, 1, 1e160))
  y <- c(0, 1, 0)
  cons <- drmTMB:::drm_sep_constraints(X, y, 1 - y)
  expect_identical(nrow(cons$A), 3L)
  expect_true(all(is.finite(cons$A)))
  expect_equal(sqrt(rowSums(cons$A^2)), rep(1, 3L), tolerance = 1e-12)

  d <- drmTMB:::drm_detect_separation(X, y, 1 - y)
  expect_false(d$separated)
  expect_true(d$conclusive)

  # Genuine separation with an overflow-sized row is still detected.
  Xs <- cbind(1, c(-1, -2, 1e160))
  ys <- c(0, 0, 1)
  ds <- drmTMB:::drm_detect_separation(Xs, ys, 1 - ys)
  expect_true(ds$separated)
})
