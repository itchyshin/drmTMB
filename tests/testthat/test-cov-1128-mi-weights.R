# Coverage top-up: mi() weight helpers not exercised elsewhere.

test_that("drm_eval_call_weights reads scalar and row weights from a drmTMB call", {
  eval_weights <- drmTMB:::drm_eval_call_weights
  dat <- data.frame(y = 1:3, x = 1:3)
  env <- environment()
  call_scalar <- call("drmTMB", y ~ x, weights = 2)
  expect_equal(eval_weights(call_scalar, dat, env), 2)
  call_vec <- call("drmTMB", y ~ x, weights = quote(w))
  dat$w <- c(1, 2, 1)
  expect_equal(eval_weights(call_vec, dat, env), c(1, 2, 1))
  expect_null(eval_weights(call("drmTMB", y ~ x), dat, env))
})

test_that("drm_abort_julia_mi_nonunit_weights refuses non-unit weights", {
  abort_julia <- drmTMB:::drm_abort_julia_mi_nonunit_weights
  expect_false(abort_julia(NULL))
  expect_false(abort_julia(1))
  expect_error(
    abort_julia(c(1, 2)),
    class = "drmTMB_julia_mi_weights_unsupported"
  )
})

test_that("drm_abort_mi_quadrature_nonfinite always raises the named error", {
  expect_error(
    drmTMB:::drm_abort_mi_quadrature_nonfinite("row 4"),
    class = "drmTMB_mi_quadrature_nonfinite"
  )
})