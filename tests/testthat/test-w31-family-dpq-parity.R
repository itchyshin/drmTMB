test_that("Gaussian d/p/q refuse a length that does not match the fitted rows", {
  params <- data.frame(mu = 0:3, sigma = 1)
  gaussian <- drm_family_dpq_gaussian()
  for (fun in gaussian[c("d", "p", "q")]) {
    expect_equal(fun(0.5, params), fun(rep(0.5, 4), params))
    expect_error(fun(c(0.2, 0.8), params), "4 fitted rows")
  }
})

test_that("truncated NB2 retains positive support when zero mass rounds to one", {
  # At size one, conditioning a geometric variable on positivity shifts it by one.
  params <- data.frame(mu = c(0, 1e-20, 1e-8, 1, 10), sigma = 1)
  trunc <- drm_family_dpq_truncated_nbinom2()
  expect_equal(trunc$d(1, params), 1 / (1 + params$mu))
  expect_equal(trunc$p(1, params), 1 / (1 + params$mu), tolerance = 1e-13)
  expect_equal(trunc$p(0, params), rep(0, 5))
  expect_equal(trunc$q(0.5, params), c(1, 1, 1, 1, 8))
  expect_equal(trunc$q(1 - 1e-16, params)[3], 2)
  expect_equal(trunc$q(1, params)[2], Inf)
})

test_that("hurdle NB2 preserves the zero jump and the conditional positive tail", {
  params <- data.frame(mu = c(0, 1e-20, 1e-8, 1, 1), sigma = 1,
                       hu = c(0.2, 0.4, 0.6, 0.5, 1))
  hurdle <- drm_family_dpq_hurdle_nbinom2()
  expect_equal(hurdle$p(0, params), params$hu)
  expect_equal(hurdle$p(1, params), params$hu + (1 - params$hu) / (1 + params$mu),
               tolerance = 1e-13)
  expect_equal(hurdle$q(params$hu, params), rep(0, 5))
  expect_equal(hurdle$q(0.8, params), c(1, 1, 1, 2, 0))
})

test_that("one NB2 parameter row supports a grid of counts and probabilities", {
  params <- data.frame(mu = 1, sigma = 1)
  trunc <- drm_family_dpq_truncated_nbinom2()
  expect_equal(trunc$p(1:4, params), 1 - 2^-(1:4))
  expect_equal(trunc$q(c(0.1, 0.9), params), c(1, 4))
})

test_that("one Gaussian distribution still supports a grid of evaluation points", {
  params <- data.frame(mu = 2, sigma = 0.8)
  gaussian <- drm_family_dpq_gaussian()
  grid <- c(0.1, 0.45, 0.9)
  expect_equal(gaussian$d(grid, params), stats::dnorm(grid, 2, 0.8))
  expect_equal(gaussian$p(grid, params), stats::pnorm(grid, 2, 0.8))
  expect_equal(gaussian$q(grid, params), stats::qnorm(grid, 2, 0.8))
})

test_that("the zero-mean NB2 limit is a unit mass at one before hurdle mixing", {
  params <- data.frame(mu = 0, sigma = 1.3, hu = 0.25)
  y <- c(-1, 0, 1, 2, Inf, NA_real_)
  trunc <- drm_family_dpq_truncated_nbinom2()
  hurdle <- drm_family_dpq_hurdle_nbinom2()
  expect_equal(trunc$d(y, params), c(0, 0, 1, 0, 0, NA))
  expect_equal(trunc$p(y, params), c(0, 0, 1, 1, 1, NA))
  expect_equal(hurdle$d(y, params), c(0, 0.25, 0.75, 0, 0, NA))
  expect_equal(hurdle$p(y, params), c(0, 0.25, 1, 1, 1, NA))
  expect_equal(trunc$q(c(0, 0.1, 0.9, 1), params), rep(1, 4))
  expect_equal(hurdle$q(c(0.25, 0.2501, 1), params), c(0, 1, 1))
})

test_that("invalid count probabilities never enter quantile correction", {
  for (dist in list(
    drm_family_dpq_truncated_nbinom2(), drm_family_dpq_hurdle_nbinom2(),
    drm_family_dpq_truncated_poisson(), drm_family_dpq_hurdle_poisson()
  )) {
    for (mu in c(0, 1)) {
      params <- data.frame(mu = mu, sigma = 1, hu = 0.25)
      u <- c(-Inf, -0.1, 0.5, 1.1, Inf, NA_real_)
      expect_warning(q <- dist$q(u, params), "NaNs produced")
      expect_true(all(is.nan(q[c(1, 2, 4, 5)])))
      expect_identical(q[3], dist$q(0.5, params))
      expect_identical(q[6], NA_real_)
    }
  }
})

test_that("a Gaussian matrix with one row per fitted row is still accepted", {
  params <- data.frame(mu = 0:3, sigma = 1)
  gaussian <- drm_family_dpq_gaussian()
  u <- matrix(seq(0.1, 0.8, length.out = 8), nrow = 4)
  for (fun in gaussian[c("d", "p", "q")]) {
    expect_equal(fun(u, params), cbind(fun(u[, 1], params), fun(u[, 2], params)))
    expect_equal(fun(as.vector(u), params), as.vector(fun(u, params)))
    expect_identical(fun(numeric(0), params), numeric(0))
    expect_error(fun(u[1:6], params), "4 fitted rows")
  }
})
