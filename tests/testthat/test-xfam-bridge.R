# Cross-family bivariate route via engine = "julia".
#
# DRM.fit_mixed_family fits y1 ~ famA, y2 ~ famB sharing a per-observation
# latent u ~ N(0, 1), and reports the dependence on the latent / link scale.
# These tests cover (a) the pure R-side routing + marshalling (no Julia), which
# always runs, and (b) one live Gaussian x Poisson round-trip, guarded so it is
# skipped when JuliaCall or the DRM.jl cross-family engine is unavailable.

test_that("cross-family detector routes mixed pairs, not gaussian x gaussian", {
  expect_true(drmTMB:::drm_julia_is_cross_family(c(poisson(), gaussian())))
  expect_true(drmTMB:::drm_julia_is_cross_family(c(gaussian(), binomial())))
  expect_true(drmTMB:::drm_julia_is_cross_family(list(poisson(), gaussian())))
  # gaussian x gaussian keeps the verified biv_gaussian residual-rho12 route.
  expect_false(drmTMB:::drm_julia_is_cross_family(c(gaussian(), gaussian())))
  # univariate families are never cross-family.
  expect_false(drmTMB:::drm_julia_is_cross_family(gaussian()))
  expect_false(drmTMB:::drm_julia_is_cross_family(poisson()))
})

test_that("Tier-2 family tags map nbinom2 / beta / gamma axes", {
  skip_if_not_installed("glmmTMB")
  # Tier-2 axes are keyed off base-R `family` objects, same as Tier-1.
  expect_equal(
    drmTMB:::drm_julia_xfam_family_tag(glmmTMB::nbinom2()),
    "nbinom2"
  )
  expect_equal(
    drmTMB:::drm_julia_xfam_family_tag(glmmTMB::beta_family()),
    "beta"
  )
  expect_equal(
    drmTMB:::drm_julia_xfam_family_tag(Gamma(link = "log")),
    "gamma"
  )
  # Wrong link -> rejected (DRM.jl's Gamma axis is log-mean only).
  expect_null(drmTMB:::drm_julia_xfam_family_tag(Gamma()))
  expect_null(drmTMB:::drm_julia_xfam_family_tag(Gamma(link = "inverse")))
})

test_that("MASS::negative.binomial(theta) is refused, not fitted with an estimated size", {
  # The route estimates the size, so the user's fixed theta would be ignored
  # (#2064). The refusal must come before any Julia set-up.
  skip_if_not_installed("MASS")
  skip_if_not_installed("glmmTMB")
  dat <- data.frame(y1 = c(0, 2, 1, 4, 3, 1), y2 = c(0.1, 0.5, -0.2, 1.1, 0.7, 0.3))
  local_mocked_bindings(
    drm_julia_call_xfam = function(...) stop("Julia was called"),
    .package = "drmTMB"
  )
  for (family in list(
    list(MASS::negative.binomial(0.5), gaussian()),
    list(gaussian(), MASS::negative.binomial(50)),
    c(MASS::negative.binomial(0.5), gaussian())
  )) {
    expect_error(
      drmTMB(
        bf(mu1 = y1 ~ 1, mu2 = y2 ~ 1),
        family = family, data = dat, engine = "julia"
      ),
      "fixes the size at .*theta.*nbinom2\\(\\)"
    )
  }
  # The estimated-size constructor still reaches the engine call.
  expect_error(
    drmTMB(
      bf(mu1 = y1 ~ 1, mu2 = y2 ~ 1),
      family = list(glmmTMB::nbinom2(), gaussian()), data = dat, engine = "julia"
    ),
    "Julia was called"
  )
})

test_that("Tier-2 pairs route cross-family; gaussian x gaussian still does not", {
  skip_if_not_installed("glmmTMB")
  expect_true(drmTMB:::drm_julia_is_cross_family(c(
    glmmTMB::nbinom2(),
    gaussian()
  )))
  expect_true(drmTMB:::drm_julia_is_cross_family(c(
    Gamma(link = "log"),
    poisson()
  )))
  expect_true(drmTMB:::drm_julia_is_cross_family(c(
    glmmTMB::beta_family(),
    binomial()
  )))
  expect_true(drmTMB:::drm_julia_is_cross_family(list(
    glmmTMB::nbinom2(),
    gaussian()
  )))
  # A Tier-2 axis with the wrong link is not a routable cross-family pair.
  expect_false(drmTMB:::drm_julia_is_cross_family(c(Gamma(), poisson())))
})

test_that("cross-family axis builder marshals mu1 / mu2 to (y, X)", {
  set.seed(20260610)
  n <- 30
  dat <- data.frame(
    y1 = stats::rnorm(n),
    y2 = stats::rpois(n, 2),
    x = stats::rnorm(n)
  )
  form <- bf(mu1 = y1 ~ x, mu2 = y2 ~ x)
  axes <- drmTMB:::drm_julia_xfam_axes(
    formula = form,
    data = dat,
    env = environment(),
    tags = c("gaussian", "poisson")
  )

  expect_equal(axes$mu1$response, "y1")
  expect_equal(axes$mu2$response, "y2")
  expect_length(axes$mu1$y, n)
  expect_length(axes$mu2$y, n)
  expect_equal(axes$mu1$coef_names, c("(Intercept)", "x"))
  expect_equal(dim(axes$mu1$X), c(n, 2L))
  # Absent sigma formula -> intercept-only Xsigma on the dispersion-carrying
  # Gaussian axis; the dispersionless Poisson axis carries no Xsigma columns.
  expect_equal(axes$sigma1$coef_names, "(Intercept)")
  expect_equal(dim(axes$sigma1$X), c(n, 1L))
})

test_that("cross-family axis builder marshals sigma1 covariate design", {
  set.seed(20260610)
  n <- 30
  dat <- data.frame(
    y1 = stats::rnorm(n),
    y2 = stats::rpois(n, 2),
    x = stats::rnorm(n),
    z = stats::rnorm(n)
  )
  # sigma1 ~ z builds a 2-column Xsigma (intercept + z) on the Gaussian axis.
  form <- bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~z)
  axes <- drmTMB:::drm_julia_xfam_axes(
    formula = form,
    data = dat,
    env = environment(),
    tags = c("gaussian", "poisson")
  )
  expect_equal(axes$sigma1$coef_names, c("(Intercept)", "z"))
  expect_equal(dim(axes$sigma1$X), c(n, 2L))
  expect_equal(unname(axes$sigma1$X[, 2L]), dat$z)
  # sigma2 absent -> intercept-only on the (dispersionless) Poisson axis, but the
  # engine drops it; the design itself is still intercept-only here.
  expect_equal(axes$sigma2$coef_names, "(Intercept)")
})

test_that("cross-family sigma on a dispersionless axis is rejected", {
  set.seed(20260610)
  n <- 20
  dat <- data.frame(
    y1 = stats::rnorm(n),
    y2 = stats::rpois(n, 2),
    x = stats::rnorm(n)
  )
  # A sigma2 sub-model on the Poisson axis has no dispersion to model.
  form <- bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma2 = ~x)
  expect_error(
    drmTMB:::drm_julia_xfam_axes(
      formula = form,
      data = dat,
      env = environment(),
      tags = c("gaussian", "poisson")
    ),
    "dispersion sub-model"
  )
})

make_xfam_mock_fit <- function(
  families = c("gaussian", "poisson"),
  with_sigma1 = FALSE
) {
  set.seed(20260724)
  n <- 12L
  x <- seq(-1, 1, length.out = n)
  dat <- data.frame(
    y1 = 0.4 + 0.7 * x + stats::rnorm(n, sd = 0.1),
    y2 = stats::rpois(n, exp(0.2 - 0.3 * x)),
    x = x,
    z = rev(x)
  )
  form <- if (with_sigma1) {
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~z)
  } else {
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x)
  }
  axes <- drmTMB:::drm_julia_xfam_axes(
    formula = form,
    data = dat,
    env = environment(),
    tags = families
  )
  result <- list(
    rho_latent = 0.2,
    rho_ci_wald_lower = -0.1,
    rho_ci_wald_upper = 0.45,
    rho_ci_prof_lower = -0.08,
    rho_ci_prof_upper = 0.42,
    beta1 = c(0.4, 0.7),
    beta2 = c(0.2, -0.3),
    sigma_coef1 = if (with_sigma1) c(-0.5, 0.15) else c(-0.5),
    sigma_coef2 = numeric(),
    lambda1 = 0.35,
    lambda2 = -0.25,
    sigma1 = 0.6,
    sigma2 = NaN,
    loglik = -23.75,
    converged = TRUE
  )
  list(
    fit = drmTMB:::new_drmTMB_julia_xfam(
      result = result,
      call = quote(drmTMB()),
      formula = form,
      family = c(gaussian(), poisson()),
      families = families,
      axes = axes,
      data = dat
    ),
    data = dat
  )
}

test_that("cross-family status is converged without a covariance (point-estimate route)", {
  # Regression: xfam fits carry vcov = NULL by design. The shared twin rules
  # read "no standard errors" as degenerate, so every xfam fit reported
  # "degenerate" and is_converged() FALSE even with optimizer code 0.
  fit <- make_xfam_mock_fit()$fit
  expect_null(fit$vcov)
  expect_identical(as.integer(fit$opt$convergence), 0L)
  expect_identical(convergence_status(fit), "converged")
  expect_true(is_converged(fit))
  expect_true(converged(fit))
  # No covariance exists, so Hessian-level readiness stays FALSE.
  expect_false(is_converged(fit, include_hessian = TRUE))
  expect_match(
    paste(cli::cli_fmt(print(fit)), collapse = "\n"),
    "convergence_status: converged"
  )
  expect_identical(summary(fit)$convergence_status, "converged")

  # A failed optimizer, a non-finite or sentinel log-likelihood and a bridge
  # "not_converged" are not_converged, as for the other fit classes.
  bad_opt <- fit
  bad_opt$opt$convergence <- 1L
  expect_identical(convergence_status(bad_opt), "not_converged")
  expect_false(is_converged(bad_opt))
  for (ll in list(NA_real_, -Inf, Inf, -1e15)) {
    bad_ll <- fit
    bad_ll$logLik <- ll
    expect_identical(convergence_status(bad_ll), "not_converged")
  }
  not_conv <- fit
  not_conv$bridge[["convergence_status"]] <- "not_converged"
  expect_identical(convergence_status(not_conv), "not_converged")
  # A bridge "boundary" passes through, and a latent correlation beyond the
  # shared 0.98 cut is a boundary; both outrank the Julia geometry flag.
  bridge_boundary <- fit
  bridge_boundary$bridge[["convergence_status"]] <- "boundary"
  expect_identical(convergence_status(bridge_boundary), "boundary")
  expect_false(is_converged(bridge_boundary))
  for (rho in c(0.985, -0.985)) {
    near_one <- fit
    near_one$rho_latent <- rho
    expect_identical(convergence_status(near_one), "boundary")
  }
  inside <- fit
  inside$rho_latent <- 0.98
  expect_identical(convergence_status(inside), "converged")
  # Only the Julia geometry flag is "degenerate".
  flagged <- fit
  flagged$bridge[["convergence_status"]] <- "degenerate"
  expect_identical(convergence_status(flagged), "degenerate")
  expect_error(convergence_status(fit, extra = 1), "reserved")
})

test_that("legacy cross-family extractors are typed or fail loudly", {
  mock <- make_xfam_mock_fit()
  fit <- mock$fit

  expect_s3_class(fit, "drmTMB_julia_xfam")
  expect_equal(names(fitted(fit)), c("mu1", "mu2"))
  expect_length(fitted(fit)$mu1, nrow(mock$data))
  expect_length(fitted(fit)$mu2, nrow(mock$data))
  expect_equal(
    residuals(fit)$mu1,
    mock$data$y1 - fitted(fit)$mu1
  )
  expect_equal(
    residuals(fit)$mu2,
    mock$data$y2 - fitted(fit)$mu2
  )
  expect_equal(predict(fit, dpar = "mu1"), fitted(fit)$mu1)
  expect_equal(
    predict(fit, dpar = "mu2", type = "link"),
    0.2 - 0.3 * mock$data$x
  )
  expect_equal(
    predict(fit, newdata = mock$data, dpar = "mu1"),
    fitted(fit)$mu1
  )
  expect_error(vcov(fit), "did not retain a named coefficient covariance")
  expect_error(summary(fit, conf.int = TRUE), "did not retain a named coefficient covariance")

  s <- summary(fit)
  expect_s3_class(s, "summary.drmTMB_julia")
  expect_equal(s$coefficients$dpar, c("mu1", "mu1", "mu2", "mu2", "sigma1"))
  expect_true(all(is.na(s$coefficients$std.error)))
  expect_identical(s$uncertainty$status, "unavailable")

  ll <- logLik(fit)
  expect_equal(attr(ll, "df"), 7L)
  expect_equal(AIC(fit), -2 * as.numeric(ll) + 2 * attr(ll, "df"))
  expect_equal(BIC(fit), -2 * as.numeric(ll) + log(nobs(fit)) * attr(ll, "df"))
  expect_equal(df.residual(fit), nobs(fit) - attr(ll, "df"))
  expect_equal(rho_latent(fit), 0.2)
})

test_that("legacy cross-family extractor contract includes dispersion covariates", {
  mock <- make_xfam_mock_fit(with_sigma1 = TRUE)
  fit <- mock$fit

  expect_equal(names(coef(fit, dpar = "sigma1")), c("(Intercept)", "z"))
  expect_equal(
    summary(fit)$coefficients$dpar,
    c("mu1", "mu1", "mu2", "mu2", "sigma1", "sigma1")
  )
  expect_equal(attr(logLik(fit), "df"), 8L)
  expect_error(
    predict(fit, dpar = "sigma1"),
    "`dpar` must exactly match one fitted parameter name."
  )
})

test_that("Gaussian x Poisson cross-family fit returns latent rho + profile CI", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")

  # Point the bridge at the cross-family DRM.jl engine for this run.
  jl_path <- drm_test_drmjl_path("DRM_JL_XFAM_PATH")
  skip_if_not(dir.exists(jl_path), "DRM.jl cross-family engine not available")
  drm_test_local_julia_home()
  drm_test_local_drmjl_path(jl_path)

  # Reset the shared Julia setup cache so DRM is (re)activated from jl_path.
  setup_state <- get("drm_julia_setup_state", asNamespace("drmTMB"))
  setup_state$ready <- NULL
  setup_state$path <- NULL

  # Julia / DRM.jl setup: run bare so a setup failure is a test ERROR, not a
  # swallowed skip (#1127).
  drmTMB:::drm_julia_setup()

  # Well-conditioned Gaussian x Poisson data with a shared latent: moderate
  # Poisson loading keeps counts small so the GHQ optimiser converges.
  set.seed(20260610)
  n <- 150
  x <- stats::rnorm(n)
  u <- stats::rnorm(n)
  dat <- data.frame(
    y1 = 0.5 + 0.8 * x + 0.7 * u + stats::rnorm(n, sd = 0.5),
    y2 = stats::rpois(n, exp(0.4 + 0.3 * x + 0.4 * u)),
    x = x
  )

  # Cross-family round-trip: run bare (#1127).
  fit <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x),
    family = c(gaussian(), poisson()),
    data = dat,
    engine = "julia"
  )

  expect_s3_class(fit, "drmTMB_julia_xfam")

  rho <- rho_latent(fit)
  expect_true(is.finite(rho))
  expect_gt(rho, -1)
  expect_lt(rho, 1)

  ci <- confint(fit, parm = "rho_latent", method = "profile")
  expect_equal(ci$parm, "rho_latent")
  expect_true(is.finite(ci$lower))
  expect_true(is.finite(ci$upper))
  expect_lte(ci$lower, rho)
  expect_gte(ci$upper, rho)
  expect_gt(ci$upper, ci$lower)

  expect_true(is_converged(fit))
  expect_identical(convergence_status(fit), "converged")
  expect_equal(names(coef(fit)), c("mu1", "mu2"))
})

# --- Tier-2 cross-family live round-trips (guarded) -------------------------
#
# These point the bridge at the Tier-2 DRM.jl engine (NegBinomial2 / Beta /
# Gamma axes) and assert a finite latent rho + a finite profile CI come back,
# exactly as the Gaussian x Poisson smoke above.
#
# Each live fit runs in a FRESH R subprocess (callr). JuliaCall keeps one
# persistent Julia session per process and `using DRM` is a no-op once DRM is
# loaded, so an earlier in-process test that loaded a Tier-1-only DRM build
# would shadow the Tier-2 `fit_mixed_family` methods. A subprocess guarantees
# the Tier-2 engine at `jl_path` is the one loaded for these fits, independent
# of test order. The tests skip (never fail) when JuliaCall, callr, or the
# Tier-2 engine is unavailable, or when the round-trip itself errors.

drm_xfam_tier2_path <- function() {
  drm_test_drmjl_path("DRM_JL_XFAM_TIER2_PATH")
}

# Run one cross-family fit in a clean subprocess and return the scalars the
# assertions need. `fam_expr` is a length-2 character vector of R expressions
# for the two family axes (evaluated in the child). `make_data` is a function
# of n returning the data.frame. Returns a list, or NULL if the child errored.
drm_xfam_tier2_fit <- function(fam_expr, make_data, n = 150L) {
  pkg <- normalizePath(testthat::test_path("..", ".."), mustWork = TRUE)
  jl_path <- drm_xfam_tier2_path()
  callr::r(
    function(pkg, jl_path, fam_expr, make_data, n) {
      julia_home <- Sys.getenv(
        "DRM_JL_JULIA_HOME",
        Sys.getenv("JULIA_HOME", "")
      )
      if (nzchar(julia_home)) {
        Sys.setenv(JULIA_HOME = julia_home)
      }
      options(
        drmTMB.DRModels.jl.path = jl_path,
        drmTMB.DRM.jl.path = jl_path
      )
      suppressMessages(pkgload::load_all(pkg, quiet = TRUE))
      dat <- make_data(n)
      family <- c(
        eval(parse(text = fam_expr[[1L]])),
        eval(parse(text = fam_expr[[2L]]))
      )
      fit <- drmTMB(
        drmTMB::bf(mu1 = y1 ~ x, mu2 = y2 ~ x),
        family = family,
        data = dat,
        engine = "julia"
      )
      ci <- stats::confint(fit, parm = "rho_latent", method = "profile")
      list(
        class = class(fit),
        families = fit$families,
        rho = drmTMB::rho_latent(fit),
        ci_parm = ci$parm,
        ci_lower = ci$lower,
        ci_upper = ci$upper,
        sigma1 = fit$sigma[["sigma1"]],
        sigma2 = fit$sigma[["sigma2"]],
        converged = drmTMB::is_converged(fit),
        loglik = fit$logLik
      )
    },
    args = list(
      pkg = pkg,
      jl_path = jl_path,
      fam_expr = fam_expr,
      make_data = make_data,
      n = as.integer(n)
    ),
    error = "error"
  )
}

# Common assertion block: finite latent rho strictly inside (-1, 1) bracketed
# by a finite, ordered profile CI; converged.
drm_xfam_expect_latent_ci <- function(res) {
  expect_true("drmTMB_julia_xfam" %in% res$class)
  expect_identical(res$ci_parm, "rho_latent")
  expect_true(is.finite(res$rho))
  expect_gt(res$rho, -1)
  expect_lt(res$rho, 1)
  expect_true(is.finite(res$ci_lower))
  expect_true(is.finite(res$ci_upper))
  expect_lte(res$ci_lower, res$rho)
  expect_gte(res$ci_upper, res$rho)
  expect_gt(res$ci_upper, res$ci_lower)
  expect_true(isTRUE(res$converged))
}

test_that("Gamma x Poisson cross-family fit returns latent rho + profile CI", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("callr")
  skip_if_not_installed("pkgload")
  skip_if_not(
    dir.exists(drm_xfam_tier2_path()),
    "DRM.jl Tier-2 engine not available"
  )

  # Gamma x Poisson round-trip: run bare (#1127).
  res <- drm_xfam_tier2_fit(
    fam_expr = c("Gamma(link = \"log\")", "poisson()"),
    make_data = function(n) {
      set.seed(20260610)
      x <- stats::rnorm(n)
      u <- stats::rnorm(n)
      data.frame(
        # Gamma mean exp(0.3 + 0.2 x + 0.4 u), shape 2 -> scale = mean / 2.
        y1 = stats::rgamma(
          n,
          shape = 2,
          scale = exp(0.3 + 0.2 * x + 0.4 * u) / 2
        ),
        y2 = stats::rpois(n, exp(0.4 + 0.3 * x + 0.4 * u)),
        x = x
      )
    }
  )

  drm_xfam_expect_latent_ci(res)
  expect_equal(res$families, c("gamma", "poisson"))
  # Gamma axis carries a fitted dispersion (sigma); Poisson is dispersionless.
  expect_true(is.finite(res$sigma1))
})

test_that("NB2 x Gaussian cross-family fit returns latent rho + profile CI", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("callr")
  skip_if_not_installed("pkgload")
  skip_if_not_installed("glmmTMB") # glmmTMB::nbinom2() supplies the base-R NB2 family
  skip_if_not(
    dir.exists(drm_xfam_tier2_path()),
    "DRM.jl Tier-2 engine not available"
  )

  # NB2 x Gaussian round-trip: run bare (#1127).
  res <- drm_xfam_tier2_fit(
    fam_expr = c("glmmTMB::nbinom2()", "gaussian()"),
    make_data = function(n) {
      set.seed(20260611)
      x <- stats::rnorm(n)
      u <- stats::rnorm(n)
      data.frame(
        # NB2 mean exp(0.4 + 0.3 x + 0.4 u), size 3 (overdispersed counts).
        y1 = stats::rnbinom(n, size = 3, mu = exp(0.4 + 0.3 * x + 0.4 * u)),
        y2 = 0.5 + 0.8 * x + 0.7 * u + stats::rnorm(n, sd = 0.5),
        x = x
      )
    }
  )

  drm_xfam_expect_latent_ci(res)
  expect_equal(res$families, c("nbinom2", "gaussian"))
  # Both axes carry dispersion: NB2 returns the natural size, Gaussian sigma.
  expect_true(is.finite(res$sigma1))
  expect_true(is.finite(res$sigma2))
})

# --- Cross-family covariate sigma sub-model live round-trip (guarded) -------
#
# Points the bridge at the sigma-capable DRM.jl engine (fit_mixed_family with
# Xsigma1 / Xsigma2 covariate dispersion designs) and asserts the per-axis
# log-sigma sub-model coefficients (beta_sigma) come back finite, named by the
# Xsigma design columns, with the dispersionless Poisson axis carrying none.
# Runs in a FRESH R subprocess (callr) for the same reason as the Tier-2 fits:
# JuliaCall keeps one persistent Julia session per process, so a subprocess
# guarantees the sigma-capable engine at `jl_path` is the one loaded for this
# fit, independent of test order. Skips (never fails) when JuliaCall, callr, or
# the sigma engine is unavailable, or when the round-trip itself errors.

drm_xfam_xsigma_path <- function() {
  drm_test_drmjl_path("DRM_JL_XSIGMA_PATH")
}

# Fit a Gaussian x Poisson cross-family model with a sigma1 ~ x dispersion
# sub-model on the Gaussian axis in a clean subprocess; return the scalars and
# coefficient vectors the assertions need. Returns a list, or NULL on child
# error.
drm_xfam_xsigma_fit <- function(n = 150L) {
  pkg <- normalizePath(testthat::test_path("..", ".."), mustWork = TRUE)
  jl_path <- drm_xfam_xsigma_path()
  callr::r(
    function(pkg, jl_path, n) {
      julia_home <- Sys.getenv(
        "DRM_JL_JULIA_HOME",
        Sys.getenv("JULIA_HOME", "")
      )
      if (nzchar(julia_home)) {
        Sys.setenv(JULIA_HOME = julia_home)
      }
      options(
        drmTMB.DRModels.jl.path = jl_path,
        drmTMB.DRM.jl.path = jl_path
      )
      suppressMessages(pkgload::load_all(pkg, quiet = TRUE))

      set.seed(20260610)
      x <- stats::rnorm(n)
      u <- stats::rnorm(n)
      dat <- data.frame(
        y1 = 0.5 + 0.8 * x + 0.7 * u + stats::rnorm(n, sd = 0.5),
        y2 = stats::rpois(n, exp(0.4 + 0.3 * x + 0.4 * u)),
        x = x
      )

      fit <- drmTMB::drmTMB(
        drmTMB::bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~x),
        family = c(stats::gaussian(), stats::poisson()),
        data = dat,
        engine = "julia"
      )

      sc1 <- stats::coef(fit, "sigma1")
      sc2 <- stats::coef(fit, "sigma2")
      list(
        class = class(fit),
        families = fit$families,
        sigma_coef1 = unname(sc1),
        sigma_coef1_names = names(sc1),
        sigma_coef2_len = length(sc2),
        rho = drmTMB::rho_latent(fit),
        converged = drmTMB::is_converged(fit)
      )
    },
    args = list(pkg = pkg, jl_path = jl_path, n = as.integer(n)),
    error = "error"
  )
}

test_that("cross-family covariate sigma sub-model returns finite beta_sigma", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("callr")
  skip_if_not_installed("pkgload")
  skip_if_not(
    dir.exists(drm_xfam_xsigma_path()),
    "DRM.jl covariate-sigma engine not available"
  )

  # Cross-family covariate-sigma round-trip: run bare (#1127).
  res <- drm_xfam_xsigma_fit(n = 150L)

  expect_true("drmTMB_julia_xfam" %in% res$class)
  expect_equal(res$families, c("gaussian", "poisson"))
  # The Gaussian axis carries a 2-coefficient log-sigma sub-model (intercept + x
  # slope), both finite; the dispersionless Poisson axis carries none.
  expect_equal(res$sigma_coef1_names, c("(Intercept)", "x"))
  expect_length(res$sigma_coef1, 2L)
  expect_true(all(is.finite(res$sigma_coef1)))
  expect_equal(res$sigma_coef2_len, 0L)
  expect_true(is.finite(res$rho))
  expect_true(isTRUE(res$converged))
})
