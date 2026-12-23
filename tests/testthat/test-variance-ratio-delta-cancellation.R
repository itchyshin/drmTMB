test_that("variance-ratio delta SE stays nonzero when the ratio rounds near one", {
  groups <- lapply(1:2, function(i) {
    list(positions = i, value = function(theta) exp(2 * theta))
  })
  out <- drmTMB:::drm_variance_ratio_delta(
    theta_hat = c(7.5, -7.5),
    cov_fixed = diag(2),
    denom_groups = groups,
    focal_index = 1L
  )
  r <- exp(-30)
  expected_se <- 2 * sqrt(2) * r / (1 + r)^2
  expect_gt(out$se, 0)
  expect_equal(out$se / expected_se, 1, tolerance = 1e-6)
})

test_that("variance-ratio delta SE is unchanged for an ordinary ratio", {
  groups <- lapply(1:3, function(i) {
    list(positions = i, value = function(theta) exp(2 * theta))
  })
  theta <- c(0.2, -0.1, 0.4)
  cov <- matrix(c(0.04, 0.01, 0, 0.01, 0.09, 0.02, 0, 0.02, 0.05), 3)
  out <- drmTMB:::drm_variance_ratio_delta(theta, cov, groups, focal_index = 2L)
  v <- exp(2 * theta); S <- sum(v); R <- v[[2L]] / S
  grad <- -2 * R * v / S; grad[[2L]] <- 2 * R * (1 - R)
  expect_equal(out$estimate, R)
  expect_equal(out$se, sqrt(drop(t(grad) %*% cov %*% grad)), tolerance = 1e-8)
})
