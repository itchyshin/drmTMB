# The same experiment as #1562 (cell 4, replicate 15).
w53_slope_data <- function() {
  set.seed(as.integer(20261017814 %% 2147483647L))
  g <- factor(rep(seq_len(30L), each = 10L))
  x <- rep(seq(-1, 1, length.out = 10L), 30L)
  y <- 0.5 * x + rnorm(30L, sd = 0.5)[g] + rnorm(length(x), sd = exp(0.3 * x))
  data.frame(y, x, g)
}

test_that("conditional draws keep the nuisance projections and radius at the null", {
  d <- w53_slope_data()[-c(3, 17, 18, 29), ]
  d$g <- factor(d$g, levels = c("unused", rev(levels(d$g))))
  z <- matrix(rnorm(4L * nrow(d)), nrow(d))
  for (b in c(-1.7, 0, 0.3, 1.7)) {
    y <- drm_sigma_slope_draws(d, b, z)
    expect_equal(dim(y), dim(z))
    expect_gt(max(abs(y[, 1L] - y[, 2L])), 0.01)
    w <- exp(-b * d$x)
    X <- model.matrix(~ g + x, d)
    expect_equal(unname(crossprod(w * X, w * (y - d$y))),
                 matrix(0, ncol(X), ncol(z)), tolerance = 1e-9)
    expect_equal(colSums((w * y)^2), rep(sum((w * d$y)^2), ncol(z)),
                 tolerance = 1e-11)
    # Changing the location or residual units cannot change the directions.
    shift <- sin(as.integer(d$g)) + 2.5 * d$x
    moved <- transform(d, y = 0.001 * d$y + shift)
    expect_equal(drm_sigma_slope_draws(moved, b, z), 0.001 * y + shift,
                 tolerance = 1e-10)
  }
})

test_that("sigma slope calibration refuses uninformative designs and invalid runs", {
  d <- w53_slope_data()
  check <- function(data = d, slopes = 0.3, B = 2, level = 0.95) {
    drm_sigma_slope_calibration(data, slopes, B, level)
  }
  for (B in list(0, NA_real_, 1.5, Inf, c(2, 3), TRUE)) {
    expect_error(check(B = B), "B")
  }
  for (s in list(NULL, c(0.3, 0.3), NA_real_, Inf, "0.3")) {
    expect_error(check(slopes = s), "slopes")
  }
  expect_error(check(level = 1), "level")
  expect_error(check(data = transform(d, x = as.integer(g))), "rank")
  expect_error(check(data = transform(d, y = x + as.integer(g))), "residual")
  expect_error(check(data = transform(d, g = 1)), "groups")
  expect_error(check(data = transform(d, x = factor(x))), "numeric")
  expect_error(check(data = transform(d, y = replace(y, 3, NA))), "finite")
  expect_error(check(data = transform(d, g = replace(g, 3, NA))), "missing")
  expect_error(check(slopes = 1000), "whiten")
  expect_error(check(data = d[c(1, 2, 11, 12), ]), "residual")
  expect_error(drm_sigma_slope_draws(d, 0.3, matrix(0, nrow(d), 1L)), "direction")
})

test_that("conditional ranks count ties and retain every unresolved refit", {
  tail <- function(lr) drm_sigma_slope_tail(lr, level = 0.95)
  zero <- tail(c(0, rep(0, 19)))
  expect_equal(zero$p, 1)
  expect_identical(zero$decision, "retain")
  edge <- tail(c(2, rep(1, 19)))
  expect_equal(edge$p, 0.05)
  expect_equal(edge$mc_low, 0)
  expect_equal(edge$mc_high, 1 - 0.025^(1 / 19))
  expect_identical(edge$decision, "reject")
  tie <- tail(c(2, 2 - 1e-12, rep(1, 18)))
  expect_equal(tie$p, 0.1)
  unknown <- tail(c(2, NA_real_, rep(1, 18)))
  expect_true(is.na(unknown$p))
  expect_equal(c(unknown$p_min, unknown$p_max), c(0.05, 0.1))
  expect_equal(unknown$failed, 1L)
  expect_identical(unknown$decision, "unresolved")
  expect_true(is.na(unknown$mc_low) && is.na(unknown$mc_high))
  expect_identical(tail(c(NA, 1, 2))$decision, "unresolved")
  expect_identical(tail(c(1, 2, NA))$decision, "retain")
  expect_identical(tail(c(2, NA, rep(1, 38)))$decision, "reject")
  expect_error(drm_sigma_slope_lr(1, 0.99), "improved")
  expect_equal(drm_sigma_slope_lr(1, 1 - 1e-13), 0)
})

test_that("an inconsistent profile or a failed draw leaves the other grid points intact", {
  d <- w53_slope_data()
  testthat::local_mocked_bindings(
    drm_sigma_slope_refit = function(data, slope) {
      observed <- identical(data$y, d$y)
      if (!observed && slope == 0.2) stop("failed nuisance solve")
      nll <- if (observed && slope == 0.3) 11 else 10
      data.frame(status = "converged", estimate = 0.4, nll = 9,
                 null_nll = nll, lr = 2 * (nll - 9), message = "")
    },
    .package = "drmTMB"
  )
  result <- drm_sigma_slope_calibration(d, c(0.3, 0.2, 0.1), B = 19L)
  expect_identical(result$grid$decision, c("unresolved", "unresolved", "retain"))
  expect_equal(result$grid$failed, c(19, 19, 0))
  expect_true(all(result$refits$status[1:20] == "inconsistent"))
  expect_true(all(result$refits$message[22:40] == "failed nuisance solve"))
  expect_equal(nrow(result$refits), 60)
})

test_that("an independent marginal likelihood checks the constrained TMB profile", {
  d <- w53_slope_data()
  b <- 0.3
  result <- drm_sigma_slope_calibration(d, b, B = 2L)
  refits <- result$refits
  expect_equal(refits$draw, 0:2)
  expect_true(all(refits$status == "converged"))
  expect_lt(diff(range(refits$null_nll)), 1e-7)
  expect_gt(refits$lr[1], qchisq(0.95, 1L))
  expect_equal(result$grid$p, (1 + sum(refits$lr[-1] >= refits$lr[1])) / 3)
  # The balanced design has one shared 10 by 10 covariance matrix.
  X <- cbind(1, d$x[1:10])
  Y <- matrix(d$y, 10)
  # Profile out the GLS mean and residual variance analytically. Only
  # the log ratio of group SD to baseline residual SD remains.
  nll <- function(log_ratio) {
    V <- diag(exp(2 * b * X[, 2])) + exp(2 * log_ratio)
    L <- chol(V)
    A <- forwardsolve(t(L), X)
    Z <- forwardsolve(t(L), Y)
    beta <- qr.solve(A, rowMeans(Z))
    variance <- mean((Z - drop(A %*% beta))^2)
    length(Y) * (1 + log(2 * pi * variance)) / 2 + ncol(Y) * sum(log(diag(L)))
  }
  opt <- optimize(nll, c(-8, 8), tol = 1e-10)
  expect_lt(abs(opt$minimum), 8)
  expect_lt(opt$objective, nll(-Inf))
  expect_lt(abs(opt$objective - refits$null_nll[1]), 1e-7)
})

test_that("fixing the slope can move the group variance off zero", {
  d <- w53_slope_data()
  set.seed(20261228)
  d$y <- 0.4 + d$x + exp(-0.4 * d$x) * rnorm(nrow(d))
  d <- d[-c(12:15, 17, 48, 72), ]
  # The full ML fit is at the boundary. With b = 0 the one-sided
  # variance score at zero is positive. A tiny log-SD gradient there
  # does not establish a constrained minimum.
  e <- residuals(lm(y ~ x, d))
  v <- mean(e^2)
  expect_gt(sum(rowsum(e / v, d$g)^2) - length(e) / v, 0)
  zero <- length(e) * (1 + log(2 * pi * v)) / 2
  run <- drm_sigma_slope_calibration(d, c(0, -0.4), B = 1L)
  expect_identical(run$refits$draw, c(0L, 1L, 0L, 1L))
  expect_true(all(run$grid$failed == 0))
  expect_true(all(run$refits$null_nll[1:2] < zero - 0.3))
  expect_lt(diff(range(run$refits$null_nll[1:2])), 1e-7)
  expect_lt(diff(range(run$refits$null_nll[3:4])), 1e-7)
})

# DRModels.jl 05c6645776d318d7c86ab35b9517b23bce32d121. The generator in
# tools/drmjl-parity/sigma-slope.R passes the original data and standard
# normals to Julia, where both the rotations and refits are independent.
test_that("TMB and Julia agree by slope and draw, including boundary fits", {
  fixture <- utils::read.csv(testthat::test_path(
    "fixtures", "drmjl-parity", "sigma-slope.csv"
  ), stringsAsFactors = FALSE)
  expect_identical(unique(fixture$case), c("balanced", "boundary"))
  for (case in c("balanced", "boundary")) {
    d <- w53_slope_data()
    if (case == "balanced") {
      slopes <- c(0.3, 0.38, 0.52, 0.67)
      set.seed(1562)
    } else {
      slopes <- c(0, -0.4)
      set.seed(20261228)
      d$y <- 0.4 + d$x + exp(-0.4 * d$x) * rnorm(nrow(d))
      d <- d[-c(12:15, 17, 48, 72), ]
    }
    j <- fixture[fixture$case == case, ]
    run <- drm_sigma_slope_calibration(d, slopes, B = 2L)
    r <- run$refits
    expect_identical(r$slope, j$slope)
    expect_identical(r$draw, j$draw)
    expect_identical(r$status, j$status)
    expect_equal(run$grid$failed, rep(0L, length(slopes)))
    for (key in c("estimate", "nll", "null_nll", "lr")) {
      expect_lt(max(abs(r[[key]] - j[[key]])), 1e-6, label = key)
    }
    expect_lt(max(abs(exp(r$estimate) - exp(j$estimate))), 1e-6)
    # At the observed estimate the profile must recover the full ML fit.
    at_mle <- drm_sigma_slope_refit(d, r$estimate[1])
    expect_lt(at_mle$lr, 1e-7)
  }
})
