# DRModels.jl scorecard (#1689): jo_mf_accessors, bx_xfam_gaussian_poisson,
# bx_xfam_gaussian_nbinom2.
#
# Julia's cross-family post-fit accessors (mf_coef, loglik, mf_aic,
# mf_bic(fit; nobs), mf_fitted) on the formula-route fit
#   drm(bf(mu1 = @formula(y ~ x + f), mu2 = @formula(ypo ~ x + f)),
#       (Gaussian(), Poisson()); data = d)
# and its (Gaussian(), NegBinomial2()) twin with mu2 = ynb ~ x + f, pinned to
# the drmTMB_julia_xfam bridge accessors on the same data.
#
# Label map (mf_coef term -> drmTMB accessor). The bridge labels are not
# changed here; R/julia-bridge.R names them from the base-R model.matrix().
#   b1[j]    -> coef(fit)$mu1[j]           Julia column "f: b" is R "fb"
#   b2[j]    -> coef(fit)$mu2[j]
#   bsig1[j] -> coef(fit, dpar = "sigma1")[j]   log-sigma, Gaussian axis
#   bsig2[j] -> coef(fit, dpar = "sigma2")[j]   log-sigma (NB2 size = 1/sigma^2);
#                                               zero-length on a Poisson axis
#   lambda1, lambda2 -> fit$loadings[c("lambda1", "lambda2")]  (no S3 extractor)
#   rho      -> rho_latent(fit)
# mf_aic -> AIC(fit) and mf_bic(fit; nobs = 300) -> BIC(fit): both count
# k = length(b1) + length(b2) + length(bsig1) + length(bsig2) + 2 loadings,
# which is attr(logLik(fit), "df"), and BIC uses nobs(fit) = 300 pairs.
# mf_fitted -> fitted(fit)$mu1 / $mu2: g^-1(X beta) at latent u = 0 on both.
#
# data-jo-mf-accessors.csv holds y, x, f, ypo, ynb from the 300-row scorecard
# main.csv (gen_data.R, seed 20261203). Reference values:
# tools/drmjl-parity/make-reference-jo-mf-accessors.jl; versions in
# fixtures/drmjl-parity/PROVENANCE-jo-mf-accessors.
#
# Bands: logLik, AIC and BIC 1e-6 abs. Coefficients, loadings, rho and fitted
# values must pass both 1e-5 * max(1, |julia|) and the scorecard rule
# 1e-6 + 1e-4 * max(|r|, |julia|).

mf_parity_reference <- function(case) {
  ref <- utils::read.csv(
    testthat::test_path(
      "fixtures", "drmjl-parity", "reference-jo-mf-accessors.csv"
    ),
    colClasses = "character"
  )
  ref <- ref[ref$case == case, , drop = FALSE]
  value <- function(quantity) {
    out <- ref[ref$quantity == quantity, , drop = FALSE]
    stats::setNames(out$value, out$term)
  }
  num <- function(quantity) {
    v <- value(quantity)
    stats::setNames(as.numeric(v), names(v))
  }
  fitted_in_row_order <- function(quantity) {
    v <- num(quantity)
    unname(v[order(as.integer(names(v)))])
  }
  list(
    converged = unname(value("converged")),
    nobs = unname(num("nobs")),
    nparams = unname(num("nparams")),
    loglik = unname(num("loglik")),
    aic = unname(num("aic")),
    bic = unname(num("bic")),
    coef = num("coef"),
    design_name = value("design_name"),
    fitted_mu1 = fitted_in_row_order("fitted_mu1"),
    fitted_mu2 = fitted_in_row_order("fitted_mu2")
  )
}

mf_parity_data <- function() {
  dat <- utils::read.csv(
    testthat::test_path("fixtures", "drmjl-parity", "data-jo-mf-accessors.csv"),
    stringsAsFactors = FALSE
  )
  dat$f <- factor(dat$f, levels = c("a", "b"))
  # Pin treatment coding so a session-level contr.sum cannot change fb.
  stats::contrasts(dat$f) <- stats::contr.treatment(levels(dat$f), base = 1L)
  dat
}

mf_parity_live_setup <- function(.local_envir = parent.frame()) {
  testthat::skip_on_cran()
  drm_skip_live_julia()
  testthat::skip_if_not_installed("JuliaCall")
  jl_path <- drm_test_drmjl_path()
  testthat::skip_if_not(
    dir.exists(jl_path),
    "DRModels.jl cross-family engine not available"
  )
  drm_test_local_julia_home(.local_envir = .local_envir)
  drm_test_local_drmjl_path(jl_path, .local_envir = .local_envir)
  # Run setup bare so a setup failure is a test ERROR, not a skip (#1127).
  drmTMB:::drm_julia_setup()
}

mf_coef_band <- function(actual, expected) {
  expect_length(actual, length(expected))
  expect_true(all(is.finite(actual)))
  expect_true(all(is.finite(expected)))
  band <- pmin(
    1e-5 * pmax(1, abs(expected)),
    1e-6 + 1e-4 * pmax(abs(actual), abs(expected))
  )
  max(abs(actual - expected) - band)
}

mf_expect_bridge_matches_julia <- function(fit, ref, sigma_dpars) {
  expect_s3_class(fit, "drmTMB_julia_xfam")
  expect_identical(ref$converged, "true")
  # Julia fit.converged -> the engine flag the bridge keeps in fit$opt.
  # is_converged() is not used: on main it reports every cross-family fit as
  # degenerate because the route has no vcov (open drmTMB #1688).
  expect_true(isTRUE(fit$bridge$converged))
  expect_identical(fit$opt$convergence, 0L)

  # Label map: Julia design columns -> R coefficient names.
  julia_to_r <- c("(Intercept)" = "(Intercept)", "x" = "x", "f: b" = "fb")
  b1 <- paste0("b1[", 1:3, "]")
  b2 <- paste0("b2[", 1:3, "]")
  expect_identical(unname(ref$design_name[b1]), names(julia_to_r))
  expect_identical(unname(ref$design_name[b2]), names(julia_to_r))
  expect_identical(names(coef(fit)), c("mu1", "mu2"))
  expect_identical(names(coef(fit)$mu1), unname(julia_to_r))
  expect_identical(names(coef(fit)$mu2), unname(julia_to_r))
  expect_lte(mf_coef_band(unname(coef(fit)$mu1), unname(ref$coef[b1])), 0)
  expect_lte(mf_coef_band(unname(coef(fit)$mu2), unname(ref$coef[b2])), 0)

  for (k in 1:2) {
    dpar <- paste0("sigma", k)
    term <- paste0("bsig", k, "[1]")
    sc <- coef(fit, dpar = dpar)
    if (dpar %in% sigma_dpars) {
      expect_identical(unname(ref$design_name[term]), "(Intercept)")
      expect_identical(names(sc), "(Intercept)")
      expect_lte(mf_coef_band(unname(sc), unname(ref$coef[term])), 0)
    } else {
      expect_false(term %in% names(ref$coef))
      expect_length(sc, 0L)
    }
  }

  loadings <- unname(fit$loadings[c("lambda1", "lambda2")])
  expect_lte(
    mf_coef_band(loadings, unname(ref$coef[c("lambda1", "lambda2")])),
    0
  )
  expect_lte(mf_coef_band(rho_latent(fit), unname(ref$coef["rho"])), 0)

  ll <- logLik(fit)
  expect_identical(nobs(fit), as.integer(ref$nobs))
  expect_identical(attr(ll, "nobs"), as.integer(ref$nobs))
  expect_equal(attr(ll, "df"), ref$nparams)
  expect_lte(abs(as.numeric(ll) - ref$loglik), 1e-6)
  expect_lte(abs(stats::AIC(fit) - ref$aic), 1e-6)
  expect_lte(abs(stats::BIC(fit) - ref$bic), 1e-6)

  fv <- fitted(fit)
  expect_identical(names(fv), c("mu1", "mu2"))
  expect_lte(mf_coef_band(fv$mu1, ref$fitted_mu1), 0)
  expect_lte(mf_coef_band(fv$mu2, ref$fitted_mu2), 0)
}

test_that("Gaussian x Poisson bridge accessors match DRModels.jl mf_*", {
  mf_parity_live_setup()
  ref <- mf_parity_reference("gaussian_poisson")
  fit <- drmTMB(
    bf(mu1 = y ~ x + f, mu2 = ypo ~ x + f),
    family = c(gaussian(), poisson()),
    data = mf_parity_data(),
    engine = "julia"
  )
  expect_identical(fit$families, c("gaussian", "poisson"))
  mf_expect_bridge_matches_julia(fit, ref, sigma_dpars = "sigma1")
})

test_that("Gaussian x NB2 bridge accessors match DRModels.jl mf_*", {
  mf_parity_live_setup()
  skip_if_not_installed("glmmTMB") # glmmTMB::nbinom2() is the base-R NB2 family
  ref <- mf_parity_reference("gaussian_nbinom2")
  fit <- drmTMB(
    bf(mu1 = y ~ x + f, mu2 = ynb ~ x + f),
    family = c(gaussian(), glmmTMB::nbinom2()),
    data = mf_parity_data(),
    engine = "julia"
  )
  expect_identical(fit$families, c("gaussian", "nbinom2"))
  mf_expect_bridge_matches_julia(
    fit, ref, sigma_dpars = c("sigma1", "sigma2")
  )
})
