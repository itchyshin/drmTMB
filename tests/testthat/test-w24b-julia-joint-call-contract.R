test_that("joint requests respect explicit controls even without formula entries", {
  requested <- drmTMB:::drm_julia_joint_requested
  for (form in list(NULL, list(), list(entries = NULL), list(entries = list()))) {
    expect_false(requested(form, NULL, NULL))
    expect_true(requested(form, list(), NULL))
    expect_true(requested(form, NULL, list(predictor = "model")))
  }

  expect_false(requested(bf(y ~ z), NULL, "model"))
  expect_false(requested(bf(y ~ z), NULL, list(predictor = "omit")))
  expect_true(requested(bf(y ~ z + mi(x)), NULL, "model"))
})

test_that("only a true joint capability allows the call to proceed", {
  require_joint <- drmTMB:::drm_julia_require_joint_capability
  expect_identical(require_joint(TRUE), TRUE)
  for (available in list(FALSE, NA, NULL, "TRUE")) {
    expect_error(require_joint(available), "drm_bridge_joint", class = "rlang_error")
  }
})

test_that("joint payloads need unique non-empty field names before Julia lookup", {
  call_joint <- drmTMB:::drm_julia_call_joint
  for (payload in list(NULL, "joint", list(), list("joint"))) {
    expect_error(call_joint(payload), "non-empty named list", class = "rlang_error")
  }
  for (field in c("", NA_character_, "schema")) {
    payload <- setNames(list("joint", 1), c("schema", field))
    expect_error(call_joint(payload), "unique", class = "rlang_error")
  }
})

test_that("joint schema must be present by exact name and contain one string", {
  call_joint <- drmTMB:::drm_julia_call_joint
  expect_error(call_joint(list(schema_version = "joint")), "schema", class = "rlang_error")
  for (schema in list(NULL, character(), c("a", "b"), "", NA_character_, 1, list("a"))) {
    expect_error(call_joint(list(schema = schema)), "schema", class = "rlang_error")
  }
})

test_that("joint flags are checked before evaluating weights or preparing a model", {
  bridge <- drmTMB:::drmTMB_julia_joint_bridge
  for (flag in list(NA, logical(), c(TRUE, FALSE), "yes", 1, NULL)) {
    expect_error(
      bridge(REML = flag, weights_missing = TRUE),
      "REML.*single.*logical", class = "rlang_error"
    )
    expect_error(
      bridge(weights_missing = flag),
      "weights_missing.*single.*logical", class = "rlang_error"
    )
  }
})
