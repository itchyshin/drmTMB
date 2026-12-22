test_that("drm_impute_family_type hints near-name foreign families (#1718)", {
  for (name in c("betabinomial", "BetaBinomial")) {
    fam_bb <- structure(list(family = name), class = "family")
    err <- expect_error(
      drmTMB:::drm_impute_family_type(fam_bb),
      class = "drmTMB_foreign_impute_family"
    )
    expect_match(
      conditionMessage(err),
      "drmTMB::beta_binomial()",
      fixed = TRUE
    )
  }
})

test_that("a foreign skewnormal family is not pointed to skew_normal() (#1718)", {
  # skew_normal() is not a predictor-model family either.
  expect_error(
    drmTMB:::drm_impute_family_type(skew_normal()),
    "Unsupported missing-predictor family"
  )
  fam_skew <- structure(list(family = "skewnormal"), class = "family")
  err <- expect_error(
    drmTMB:::drm_impute_family_type(fam_skew),
    class = "drmTMB_foreign_impute_family"
  )
  expect_match(conditionMessage(err), "not available for missing predictors")
  expect_false(grepl("skew_normal()", conditionMessage(err), fixed = TRUE))
})

test_that("glmmTMB::betabinomial() is pointed to beta_binomial() (#1718)", {
  skip_if_not_installed("glmmTMB")
  expect_error(
    impute_model(success ~ z, family = glmmTMB::betabinomial()),
    "drmTMB::beta_binomial\\(\\)",
    class = "drmTMB_foreign_impute_family"
  )
})
