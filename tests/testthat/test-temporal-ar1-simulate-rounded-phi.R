test_that("fresh AR1 simulation keeps innovations when tanh(theta) rounds to -1", {
  theta <- -20
  gap <- 1000000001L
  temporal <- list(
    structure = "ar1", label = "ar1", n_re = 2L,
    n_series = 1L, series_start0 = c(0L, 2L),
    gap = c(0L, gap), observation_node_index = 1:2
  )
  fit <- list(
    data = data.frame(y = 1:2),
    model = list(structured = list(temporal_mu = temporal)),
    sdpars = list(mu = stats::setNames(1, drmTMB:::temporal_mu_sd_label(temporal))),
    corpars = list(temporal = c(ar1 = tanh(theta))),
    opt = list(par = c(b_mu = 0, theta_temporal = theta))
  )
  expect_identical(fit$corpars$temporal[["ar1"]], -1)

  set.seed(1L)
  z <- stats::rnorm(2L)
  log_a <- -2 * gap * atanh(exp(-2 * abs(theta)))
  expected <- c(z[[1L]], -exp(log_a) * z[[1L]] + sqrt(-expm1(2 * log_a)) * z[[2L]])

  set.seed(1L)
  got <- drmTMB:::drm_fresh_temporal_mu_values(fit)
  expect_equal(got, expected, tolerance = 1e-12)
  expect_gt(abs(got[[2L]] + got[[1L]]), 1e-6)
})

test_that("AR1 transition helper matches phi^gap away from the unit root", {
  for (theta in c(-0.4, 0.3, 1.5, -2.5)) {
    for (gap in c(1L, 2L, 7L)) {
      step <- drmTMB:::drm_temporal_ar1_transition(theta, gap)
      expect_equal(step[["transition"]], tanh(theta)^gap, tolerance = 1e-12)
      expect_equal(step[["variance"]], 1 - tanh(theta)^(2 * gap), tolerance = 1e-10)
    }
  }
})
