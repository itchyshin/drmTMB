# Guards in R/mspl-estimator.R (distinct from R/mspl.R covered elsewhere).

test_that("drm_match_estimator() normalizes ML/MSPL spellings", {
  expect_identical(drmTMB:::drm_match_estimator("ML"), "ml")
  expect_identical(drmTMB:::drm_match_estimator("mspl"), "mspl")
  expect_error(drmTMB:::drm_match_estimator("reml"), "should be one of")
})

test_that("drm_is_mspl() detects estimator on objects and literals", {
  obj <- list(estimator = "MSPL", class = "drmTMB")
  class(obj) <- "drmTMB"
  expect_true(drmTMB:::drm_is_mspl(obj))
  expect_false(drmTMB:::drm_is_mspl(list(estimator = "ML", class = "drmTMB")))
  expect_true(drmTMB:::drm_is_mspl("mspl"))
  expect_false(drmTMB:::drm_is_mspl("ml"))
})

test_that("drm_abort_mspl_inference() stops on MSPL objects only", {
  mspl <- structure(list(estimator = "MSPL"), class = "drmTMB")
  expect_error(
    drmTMB:::drm_abort_mspl_inference(mspl, "confint"),
    "not available"
  )
  ml <- structure(list(estimator = "ML"), class = "drmTMB")
  expect_invisible(drmTMB:::drm_abort_mspl_inference(ml, "confint"))
})