test_that("Gaussian d/p/q accept a scalar or one value per fitted row", {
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
