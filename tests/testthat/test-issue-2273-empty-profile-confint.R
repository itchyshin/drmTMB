# Issue #2273: empty target selection in profile confint returns a typed
# zero-row drm_confint table consistent with method = "wald".

test_that("confint(..., method = 'profile') returns a typed 0-row table when parm selects no targets (#2273)", {
  d <- data.frame(
    y = c(0, 2, 3, 0, 4, 3, 0, 5, 6, 0, 7, 5),
    x = rep(c(-1, 0, 1), each = 4)
  )
  fit <- drmTMB(bf(y ~ x, zi ~ 1), family = stats::poisson(), data = d)

  wald <- stats::confint(fit, parm = "variance_components", method = "wald")
  prof <- expect_no_warning(
    stats::confint(fit, parm = "variance_components", method = "profile")
  )

  expect_s3_class(prof, "drm_confint")
  expect_s3_class(prof, "data.frame")
  expect_identical(nrow(prof), 0L)
  expect_identical(prof, wald)
  expect_identical(as.matrix(prof), as.matrix(wald))
  expect_identical(dim(as.matrix(prof)), c(0L, 2L))

  for (alias in c("variance-components", "random_effects", "random-effects", "correlations")) {
    alias_prof <- expect_no_warning(
      stats::confint(fit, parm = alias, method = "profile")
    )
    expect_identical(alias_prof, wald, info = alias)
  }

  for (engine in c("tmbprofile", "endpoint")) {
    engine_prof <- expect_no_warning(
      stats::confint(
        fit,
        parm = "variance_components",
        method = "profile",
        profile_engine = engine
      )
    )
    expect_identical(engine_prof, wald, info = engine)
  }
})

test_that("explicit empty parm vectors behave consistently across wald, profile, and bootstrap (#2273)", {
  d <- data.frame(
    y = c(0, 2, 3, 0, 4, 3, 0, 5, 6, 0, 7, 5),
    x = rep(c(-1, 0, 1), each = 4)
  )
  fit <- drmTMB(bf(y ~ x, zi ~ 1), family = stats::poisson(), data = d)
  expected <- drmTMB:::empty_confint_table(method = "profile")

  expect_identical(
    drmTMB:::profile_expand_confint_target_sets(
      drmTMB:::drm_profile_targets(fit),
      character(0)
    ),
    character(0)
  )

  for (empty_parm in list(character(0), integer(0))) {
    expect_identical(
      stats::confint(fit, parm = empty_parm, method = "wald"),
      expected
    )
    expect_identical(
      stats::confint(fit, parm = empty_parm, method = "profile"),
      expected
    )
    expect_identical(
      stats::confint(fit, parm = empty_parm, method = "bootstrap", R = 2L),
      expected
    )
    expect_identical(
      drmTMB:::drm_profile_confint(fit, parm = empty_parm),
      expected
    )
  }

  mixed <- stats::confint(
    fit,
    parm = c("variance_components", "fixef:mu:x"),
    method = "profile",
    profile_precision = "fast"
  )
  expect_s3_class(mixed, "drm_confint")
  expect_identical(mixed$parm, "fixef:mu:x")

  expect_error(
    stats::confint(fit, parm = "not_a_target", method = "profile"),
    "Unknown confidence-interval target"
  )
  expect_error(
    stats::confint(fit, parm = NULL, method = "profile"),
    "require explicit target names"
  )
})
