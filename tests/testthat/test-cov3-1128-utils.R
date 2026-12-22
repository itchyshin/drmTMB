# Coverage: small internal helpers in R/utils.R (cov3 slice).

test_that("%||% returns the right-hand side only for NULL", {
  null_coalesce <- drmTMB:::`%||%`
  expect_identical(null_coalesce(NULL, 3), 3)
  expect_identical(null_coalesce(0, 3), 0)
  expect_identical(null_coalesce(NA, 3), NA)
  expect_identical(null_coalesce("", "fallback"), "")
})

test_that("drm_suggest_closest_name proposes prefixes and edit-distance ties", {
  suggest <- drmTMB:::drm_suggest_closest_name
  expect_null(suggest(NA_character_, c("alpha", "beta")))
  expect_null(suggest(character(), c("alpha")))
  expect_null(suggest("zzz", c("alpha", "beta"), cutoff = 1L))
  expect_equal(
    sort(suggest("opt", c("optimizer", "options"))),
    c("optimizer", "options")
  )
  expect_equal(suggest("optim", c("optimizer", "options", "optic")), "optimizer")
  expect_null(suggest("a", character()))
})

test_that("drm_nlminb_control_names and julia bridge names are non-empty", {
  nlminb <- drmTMB:::drm_nlminb_control_names()
  expect_true(length(nlminb) > 5L)
  expect_true("iter.max" %in% nlminb)
  bridge <- drmTMB:::drm_optimizer_julia_bridge_names()
  expect_setequal(bridge, c("g_tol", "algorithm", "q4_vcov"))
})