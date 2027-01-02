# Regression tests for itchyshin/drmTMB#2182:
# meta_vcov_bivariate() must compute the geometric mean sqrt(v1) * sqrt(v2)
# without forming the intermediate product v1 * v2, which underflows or
# overflows at extreme (but finite) variance scales.

test_that("meta_vcov_bivariate() handles very small variance scales (#2182)", {
  v <- 1e-170
  V_cor <- meta_vcov_bivariate(v, v, cor12 = 0.5)
  expect_s3_class(V_cor, "drm_meta_vcov_bivariate")
  expect_equal(V_cor[1, 2], 5e-171, tolerance = 1e-14)
  expect_equal(V_cor[2, 1], 5e-171, tolerance = 1e-14)

  V_cov <- meta_vcov_bivariate(v, v, cov12 = 0.5 * v)
  expect_equal(V_cov[1, 2], 0.5 * v, tolerance = 1e-14)

  expect_error(
    meta_vcov_bivariate(v, v, cov12 = 2 * v),
    "positive definite"
  )
  expect_error(
    meta_vcov_bivariate(v, v, cor12 = 1),
    "positive definite"
  )
})

test_that("meta_vcov_bivariate() handles very large variance scales (#2182)", {
  v <- 1e170
  V_cor <- meta_vcov_bivariate(v, v, cor12 = 0.5)
  expect_s3_class(V_cor, "drm_meta_vcov_bivariate")
  expect_equal(V_cor[1, 2], 5e169, tolerance = 1e-14)
  expect_equal(V_cor[2, 1], 5e169, tolerance = 1e-14)

  expect_error(
    meta_vcov_bivariate(v, v, cov12 = 2 * v),
    "positive definite"
  )
  expect_error(
    meta_vcov_bivariate(v, v, cor12 = -1),
    "positive definite"
  )
})

test_that("meta_vcov_bivariate() handles mixed extreme and zero variances (#2182)", {
  V_mix <- meta_vcov_bivariate(1e-200, 1e200, cor12 = 0.5)
  expect_equal(V_mix[1, 2], 0.5, tolerance = 1e-14)

  V_zero <- meta_vcov_bivariate(0, 1e170, cov12 = 0)
  expect_identical(V_zero[1, 2], 0)
  expect_error(
    meta_vcov_bivariate(0, 1e170, cov12 = 1),
    "positive semidefinite"
  )
})
