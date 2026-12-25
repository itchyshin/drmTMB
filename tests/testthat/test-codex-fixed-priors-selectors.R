testthat::test_that("exact fixed-prior selectors reject ambiguous full-rank columns", {
  X <- stats::model.matrix(~ x + z, data.frame(x = 1:6, z = c(0, 1, 0, 1, 0, 1)))
  colnames(X) <- c("(Intercept)", "x", "x")
  spec <- list(X = list(mu = X), tmb_data = list())
  testthat::expect_equal(qr(X)$rank, ncol(X))
  testthat::expect_error(
    drmTMB:::drm_validate_fixed_prior_designs(spec),
    "[Aa]mbiguous|duplicate"
  )
  for (prior in list(drm_prior_normal("mu", "x", sd = 2),
                     drm_prior_ridge("mu", "x", lambda = 0))) {
    testthat::expect_error(
      drmTMB:::drm_apply_fixed_priors_spec(spec, drm_priors(prior)),
      "[Aa]mbiguous|duplicate"
    )
  }
  testthat::expect_error(
    drmTMB:::drm_apply_fixed_priors_spec(
      spec, drm_priors(drm_prior_normal("mu", "missing", sd = 1))
    ),
    "Unknown coefficient"
  )
})

testthat::test_that("native previews reject colliding factor and numeric column names", {
  d <- data.frame(
    y = c(1, 3, 2, 5, 4, 7, 3, 6),
    f = factor(rep(c("a", "b"), 4)),
    fb = c(0, 0, 1, 1, 2, 2, 3, 3)
  )
  X <- stats::model.matrix(~ f + fb, d)
  testthat::expect_equal(sum(colnames(X) == "fb"), 2L)
  testthat::expect_equal(qr(X)$rank, ncol(X))
  formula <- bf(mu = y ~ f + fb, sigma = ~ 1)
  priors <- drm_priors(drm_prior_normal("mu", "fb", sd = 2))
  table <- data.frame(prior = "normal(0,2)", class = "fixef", coef = "fb")
  for (p in list(priors, table)) {
    testthat::expect_error(
      drmTMB:::drm_resolve_priors_native(formula, stats::gaussian(), d, p),
      "[Aa]mbiguous|duplicate"
    )
  }
})

testthat::test_that("table replay refuses duplicate names within but not across parameters", {
  resolved <- data.frame(
    dpar = c("mu", "mu"), coefficient = c("x", "x"),
    matrix_column = 2:3, reason = "exact column"
  )
  exact <- drm_priors(drm_prior_normal("mu", "x", sd = 2))
  testthat::expect_error(
    drmTMB:::drm_freeze_table_prior_specs(exact, resolved),
    "[Aa]mbiguous|duplicate"
  )
  broad <- drm_priors(drm_prior_ridge("mu", "all", lambda = 1, intercept = "exclude"))
  resolved$reason <- "all; intercept exclude"
  testthat::expect_error(
    drmTMB:::drm_freeze_table_prior_specs(broad, resolved),
    "[Aa]mbiguous|duplicate"
  )
  resolved$dpar <- c("mu", "sigma")
  resolved$reason <- "exact column"
  separate <- drm_priors(exact[[1L]], drm_prior_ridge("sigma", "x", lambda = 1))
  frozen <- drmTMB:::drm_freeze_table_prior_specs(separate, resolved)
  testthat::expect_length(frozen, 2L)
  testthat::expect_identical(frozen[[1L]]$dpar, "mu")
  testthat::expect_identical(frozen[[2L]]$dpar, "sigma")
})

testthat::test_that("named intercept scalars are normalized and select by assignment", {
  X <- stats::model.matrix(~ x, data.frame(x = 1:6))
  spec <- list(X = list(mu = X), tmb_data = list())
  for (mode in c("exclude", "include")) {
    named <- c(mode = mode)
    expected <- if (mode == "exclude") 2L else 1:2
    for (prior in list(
      drm_prior_normal("mu", "all", sd = 2, intercept = named),
      drm_prior_ridge("mu", "all", lambda = 1, intercept = named),
      drmTMB:::drm_fixed_prior_new("mu", "all", named, "student_t", 0, 2, NULL, df = 4)
    )) {
      testthat::expect_identical(prior$intercept, mode)
      priors <- drm_priors(prior)
      ans <- drmTMB:::drm_apply_fixed_priors_spec(spec, priors)
      testthat::expect_identical(ans$resolved_priors$matrix_column, expected)
      testthat::expect_identical(ans$tmb_data$prior_beta_index, expected - 1L)
      testthat::expect_identical(ans$resolved_priors$coefficient, colnames(X)[expected])
    }
  }
  testthat::expect_error(
    drm_prior_normal("mu", "all", sd = 1, intercept = c(mode = "invalid")),
    "intercept"
  )
})

testthat::test_that("stored named intercept selectors survive preview, bridge and replay", {
  d <- data.frame(x = 1:6, y = c(2, 1, 4, 3, 6, 5))
  p <- drm_priors(drm_prior_ridge("mu", "all", lambda = 1, intercept = "exclude"))
  p[[1L]]$intercept <- c(mode = "exclude")
  resolved <- drm_resolve_priors(bf(mu = y ~ x, sigma = ~ 1), stats::gaussian(), d, p)
  testthat::expect_identical(resolved$coefficient, "x")
  testthat::expect_identical(resolved$reason, "all; intercept exclude")
  bridge <- drmTMB:::drm_fixed_prior_bridge_options(p, resolved)
  testthat::expect_identical(bridge$priors[[1L]]$intercept, "exclude")
  frozen <- drmTMB:::drm_freeze_table_prior_specs(p, resolved)
  testthat::expect_length(frozen, 1L)
  testthat::expect_identical(frozen[[1L]]$coef, "x")
  testthat::expect_null(frozen[[1L]]$intercept)
})
