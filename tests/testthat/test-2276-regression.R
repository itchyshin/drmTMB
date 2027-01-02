# drmTMB#2276: a bare `control = list(...)` on `engine = "julia"` must be
# validated before `drm_control()` can discard an entry. No test here starts
# Julia: every refusal happens in R.

dup_g_tol <- function() {
  stats::setNames(list(1, 1e-8), c("g_tol", "g_tol"))
}

test_that("an unknown key in a bare list is refused by name", {
  expect_no_warning(
    expect_error(
      drm_julia_translate_control(list(unsupported = 1)),
      "does not support.*unsupported"
    )
  )
  # A supported key alongside it does not rescue the call.
  expect_error(
    drm_julia_translate_control(list(g_tol = 1e-6, unsupported = 1)),
    "does not support.*unsupported"
  )
})

test_that("a duplicate key in a bare list is refused by name", {
  expect_error(
    drm_julia_translate_control(dup_g_tol()),
    "unique.*g_tol"
  )
})

test_that("a duplicate key with identical values is read once", {
  same <- stats::setNames(list(1e-8, 1e-8), c("g_tol", "g_tol"))
  expect_identical(drm_julia_translate_control(same), list(g_tol = 1e-8))
  expect_identical(
    drm_julia_nondefault_control_fields(same),
    drm_julia_nondefault_control_fields(list(g_tol = 1e-8))
  )
})

test_that("default-only Julia routes report the same refused keys", {
  expect_identical(
    drm_julia_nondefault_control_fields(list(unsupported = 1)),
    "optimizer$unsupported"
  )
  expect_false(drm_julia_default_control(list(unsupported = 1)))
  expect_error(
    drm_julia_nondefault_control_fields(dup_g_tol()),
    "unique.*g_tol"
  )
})

test_that("drmTMB(engine = 'julia') refuses both before reaching Julia", {
  data <- data.frame(y = c(0.1, 0.4, 0.2, 0.9), x = c(-1, 0, 0.5, 1))
  fit <- function(control) {
    drmTMB(bf(y ~ x, sigma ~ x), data = data, engine = "julia",
           control = control)
  }
  suppressMessages({
    expect_error(fit(list(unsupported = 1)), "does not support.*unsupported")
    expect_error(fit(dup_g_tol()), "unique.*g_tol")
  })
})

test_that("existing bare-list behaviour is unchanged", {
  expect_identical(drm_julia_translate_control(list()), list())
  expect_identical(
    drm_julia_translate_control(list(g_tol = 1e-6, algorithm = "lbfgs")),
    list(g_tol = 1e-6, algorithm = "lbfgs")
  )
  expect_error(drm_julia_translate_control(list(1)), "named list")
  expect_error(drm_julia_translate_control(list(1, 2)), "named list")
  expect_error(drm_julia_translate_control(list(se = FALSE)), "reserved")
  # The native TMB parser keeps its documented warn-and-ignore rule (#1734).
  expect_warning(
    parsed <- drm_parse_control(list(unsupported = 1)),
    class = "drmTMB_unknown_optimizer_control"
  )
  expect_null(parsed$optimizer$unsupported)
})
