# drmTMB#1471: the engine = "julia" control gate compared settings with
# identical(), so a value equal to its default but stored as an integer or as
# an empty list was refused as "non-default".

test_that("settings equal to their default are not treated as changed", {
  expect_identical(drm_julia_nondefault_control_fields(drm_control()), character())
  expect_identical(
    drm_julia_nondefault_control_fields(drm_control(logsigma_clamp_margin = 3L)),
    character()
  )
  expect_identical(
    drm_julia_nondefault_control_fields(drm_control(logsigma_clamp = c(-12L, 12L))),
    character()
  )
  expect_identical(
    drm_julia_nondefault_control_fields(drm_control(start = list())),
    character()
  )
  expect_no_error(drm_julia_translate_control(drm_control(logsigma_clamp_margin = 3L)))
  expect_no_error(drm_julia_translate_control(drm_control(logsigma_clamp = c(-12L, 12L))))
  expect_no_error(drm_julia_translate_control(drm_control(start = list())))
  expect_true(drm_julia_default_control(drm_control(start = list())))
})

test_that("a genuinely changed setting is still refused", {
  expect_identical(
    drm_julia_nondefault_control_fields(drm_control(logsigma_clamp_margin = 4L)),
    "logsigma_clamp_margin"
  )
  expect_false(drm_julia_default_control(drm_control(logsigma_clamp = c(-20, 20))))
  expect_error(drm_julia_translate_control(drm_control(logsigma_clamp_margin = 4L)))
})

test_that("every control field at its default, in each admissible type, is admitted", {
  # One entry per non-optimizer field: the default written every way a caller
  # can write it. Totality is pinned below, so a new field must be added here.
  default_spellings <- list(
    se = list(TRUE),
    se_report_covariance = list(TRUE),
    se_skip_delta_method = list(FALSE),
    se_group_sd = list(FALSE),
    condition_mu_fe = list(FALSE),
    keep_data = list(TRUE),
    keep_model_frame = list(TRUE),
    keep_tmb_object = list(TRUE),
    sparse_fixed = list(FALSE),
    aggregate_gaussian = list(FALSE),
    logsigma_clamp = list(c(-12, 12), c(-12L, 12L)),
    logsigma_clamp_margin = list(3, 3L),
    optimizer_preset = list("default"),
    newton_polish = list(TRUE),
    multi_start = list(1, 1L),
    fallback_optimizer = list(NULL),
    start = list(NULL, list()),
    parallel = list("none"),
    workers = list(NULL),
    optimizer_method = list("nlminb"),
    threads = list(1, 1L),
    autopar = list(NULL)
  )
  expect_setequal(
    names(default_spellings),
    setdiff(names(drm_control()), "optimizer")
  )
  for (field in names(default_spellings)) {
    for (value in default_spellings[[field]]) {
      args <- list()
      args[field] <- list(value)
      ctl <- do.call(drm_control, args)
      label <- paste0(field, " = ", deparse(value))
      expect_identical(
        drm_julia_nondefault_control_fields(ctl), character(), label = label
      )
      expect_no_error(drm_julia_translate_control(ctl))
      expect_true(drm_julia_default_control(ctl), label = label)
    }
  }
  # Unset control: NULL, an empty bare list, and a bare optimizer list of
  # nothing all read as default.
  expect_identical(drm_julia_nondefault_control_fields(NULL), character())
  expect_identical(drm_julia_nondefault_control_fields(list()), character())
  expect_identical(drm_julia_translate_control(NULL), list())
  expect_identical(drm_julia_translate_control(list()), list())
  expect_true(drm_julia_default_control(NULL))
  expect_true(drm_julia_default_control(list()))
})

test_that("a non-default value in the default's integer, double or list form is still refused", {
  refused <- list(
    logsigma_clamp_margin = list(4, 4L, 3.0000001),
    logsigma_clamp = list(c(-20, 20), c(-20L, 20L), c(-12, 11), NULL),
    multi_start = list(2, 2L),
    start = list(list(`fixef:mu:(Intercept)` = 0.5)),
    workers = list(2, 2L)
  )
  for (field in names(refused)) {
    for (value in refused[[field]]) {
      args <- list()
      args[field] <- list(value)
      ctl <- do.call(drm_control, args)
      label <- paste0(field, " = ", deparse(value))
      expect_identical(
        drm_julia_nondefault_control_fields(ctl), field, label = label
      )
      expect_false(drm_julia_default_control(ctl), label = label)
      # Same refusal as before the fix: names the setting and points at engine = "tmb".
      expect_error(
        drm_julia_translate_control(ctl),
        paste0("does not support.*control.*setting.*", field),
        label = label
      )
    }
  }
  # An optimizer entry is non-default whatever its type (the default is empty),
  # and the integer form of an admitted knob does not leak into the refusal.
  expect_identical(
    drm_julia_nondefault_control_fields(drm_control(optimizer = list(iter.max = 150L))),
    "optimizer$iter.max"
  )
  expect_error(
    drm_julia_translate_control(drm_control(optimizer = list(iter.max = 150))),
    "iter.max"
  )
})

test_that("the default-only gate refuses unknown fields and malformed optimizers", {
  empty_entry <- drm_control(optimizer = list(g_tol = list()))
  expect_identical(drm_julia_nondefault_control_fields(empty_entry), "optimizer$g_tol")
  expect_false(drm_julia_default_control(empty_entry))

  extra <- drm_control()
  extra$startt <- list(mu = 1)
  expect_identical(drm_julia_nondefault_control_fields(extra), "startt")
  expect_false(drm_julia_default_control(extra))

  for (value in list(1, list(1))) {
    scalar <- drm_control()
    scalar$optimizer <- value
    expect_identical(drm_julia_nondefault_control_fields(scalar), "optimizer")
    expect_false(drm_julia_default_control(scalar))
  }
})
