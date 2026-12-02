test_that("drm_family_type() rejects foreign stats nbinom2 with drmTMB hint (#1717)", {
  foreign <- stats::poisson()
  foreign$family <- "nbinom2"
  foreign$link <- "log"
  err <- tryCatch(
    drmTMB:::drm_family_type(foreign),
    error = function(cnd) conditionMessage(cnd)
  )
  expect_match(err, "not a.*drmTMB.*family")
  expect_match(err, "drmTMB::nbinom2\\(\\)")
  expect_false(grepl("Currently supported families", err, fixed = TRUE))
})

test_that("impute_model() rejects foreign stats nbinom2 like drm_family_type() (#1717)", {
  foreign <- stats::poisson()
  foreign$family <- "nbinom2"
  foreign$link <- "log"
  err <- tryCatch(
    impute_model(y ~ 1, family = foreign),
    error = function(cnd) conditionMessage(cnd)
  )
  expect_match(err, "not a.*drmTMB.*family")
  expect_match(err, "drmTMB::nbinom2\\(\\)")
  expect_false(grepl("Unsupported missing-predictor family", err, fixed = TRUE))
})