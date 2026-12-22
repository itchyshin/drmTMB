test_that("drm_impute_family_type names foreign stats nbinom2 (#1717)", {
  fam <- structure(list(family = "nbinom2"), class = "family")
  expect_error(
    drmTMB:::drm_impute_family_type(fam),
    "drmTMB::nbinom2",
    fixed = TRUE
  )
})

test_that("drm_impute_family_type hints near-name foreign families (#1718)", {
  fam_bb <- structure(list(family = "betabinomial"), class = "family")
  expect_error(
    drmTMB:::drm_impute_family_type(fam_bb),
    "drmTMB::beta_binomial",
    fixed = TRUE
  )
  fam_skew <- structure(list(family = "skewnormal"), class = "family")
  expect_error(
    drmTMB:::drm_impute_family_type(fam_skew),
    "drmTMB::skew_normal",
    fixed = TRUE
  )
})