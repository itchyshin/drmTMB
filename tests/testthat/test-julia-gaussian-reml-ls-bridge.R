# Promotion tests for scorecard row gaussian_reml_location_scale
# (r_bridge_status: experimental -> partial, claim_status: experimental -> partial).
#
# Offline ledger tests verify that the capability table, committed TSV copies,
# and route tag ("reml") stay aligned and keep the #1201 mean-block SE boundary
# and "NOT interval coverage" qualifier visible.
#
# Live tests compare engine = "tmb" vs engine = "julia" on fixed-effect
# Gaussian location-scale REML (bf(y ~ x, sigma ~ z), REML = TRUE) including
# post-fit fitted(), residuals(), predict(), and summary()$se_convention, plus
# unopted Rscript availability.

test_that("gaussian_reml_location_scale is partial/partial on route reml with explicit boundaries", {
  tbl <- drmTMB:::drm_julia_capability_comparison()
  row <- tbl[tbl$capability_id == "gaussian_reml_location_scale", , drop = FALSE]
  expect_identical(nrow(row), 1L)
  expect_identical(row$route, "reml")
  expect_identical(row$r_bridge_status, "partial")
  expect_identical(row$claim_status, "partial")
  expect_true(grepl("REML = TRUE", row$syntax, fixed = TRUE))
  expect_true(grepl("NOT interval coverage", row$claim_boundary, fixed = TRUE))
  expect_true(grepl("1201", row$claim_boundary, fixed = TRUE))

  tsv_path <- system.file("extdata", "julia-capabilities.tsv", package = "drmTMB")
  skip_if(!nzchar(tsv_path) || !file.exists(tsv_path), "capability TSV not installed")
  tsv <- utils::read.delim(tsv_path, stringsAsFactors = FALSE, quote = "")
  tsv_row <- tsv[tsv$capability_id == "gaussian_reml_location_scale", , drop = FALSE]
  expect_identical(nrow(tsv_row), 1L)
  expect_identical(tsv_row$r_bridge_status, "partial")
  expect_identical(tsv_row$claim_status, "partial")
})

test_that("live engine = \"julia\" gaussian_reml_location_scale matches native TMB and post-fit methods", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")

  set.seed(1L)
  n <- 60L
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  dat <- data.frame(
    y = 0.5 + 0.8 * x + stats::rnorm(n, sd = exp(-0.3 + 0.25 * z)),
    x = x,
    z = z
  )
  form <- drmTMB::bf(y ~ x, sigma ~ z)

  fit_tmb <- drmTMB::drmTMB(form, family = stats::gaussian(), data = dat, REML = TRUE, engine = "tmb")
  fit_jl <- drmTMB::drmTMB(form, family = stats::gaussian(), data = dat, REML = TRUE, engine = "julia")
  fit_jl_ml <- drmTMB::drmTMB(form, family = stats::gaussian(), data = dat, REML = FALSE, engine = "julia")

  expect_true(drmTMB::is_converged(fit_tmb))
  expect_true(drmTMB::is_converged(fit_jl))
  expect_identical(fit_tmb$estimator, "REML")
  expect_identical(fit_jl$estimator, "REML")
  expect_true(isTRUE(fit_jl$effective_REML))
  expect_identical(as.character(fit_jl$bridge$estim_method)[[1L]], "REML")

  # Falsifiable REML check: ML vs REML gap > 2 nats.
  ll_tmb <- as.numeric(stats::logLik(fit_tmb))
  ll_jl <- as.numeric(stats::logLik(fit_jl))
  expect_equal(ll_jl, ll_tmb, tolerance = 1e-8)
  expect_gt(as.numeric(stats::logLik(fit_jl_ml)) - ll_jl, 2.0)

  # Point estimates agree across all 4 coefficients (mu and sigma blocks).
  expect_equal(unname(stats::coef(fit_jl, "mu")), unname(stats::coef(fit_tmb, "mu")), tolerance = 1e-6)
  expect_equal(unname(stats::coef(fit_jl, "sigma")), unname(stats::coef(fit_tmb, "sigma")), tolerance = 1e-6)

  # Scale-block SEs agree; mean-block SEs carry explicit engine conventions (#1201).
  s_tmb <- summary(fit_tmb)
  s_jl <- summary(fit_jl)
  expect_identical(s_tmb$se_convention, "sdreport-inflated")
  expect_identical(s_jl$se_convention, "canonical GLS")
  se_tmb <- sqrt(diag(stats::vcov(fit_tmb)))
  names(se_tmb) <- gsub(":", "_", names(se_tmb), fixed = TRUE)
  se_jl <- sqrt(diag(stats::vcov(fit_jl)))
  sigma_idx <- grepl("^sigma", names(se_jl))
  expect_true(any(sigma_idx))
  se_sigma_jl <- se_jl[sigma_idx]
  se_sigma_tmb <- se_tmb[names(se_sigma_jl)]
  expect_true(all(is.finite(se_sigma_jl)))
  expect_true(all(is.finite(se_sigma_tmb)))
  expect_lt(max(abs(se_sigma_jl - se_sigma_tmb) / abs(se_sigma_tmb)), 1e-5)

  # Post-fit parity: fitted(), residuals(), predict(dpar = "mu" / "sigma").
  expect_equal(as.numeric(stats::fitted(fit_jl)), as.numeric(stats::fitted(fit_tmb)), tolerance = 1e-6)
  expect_equal(
    as.numeric(stats::residuals(fit_jl, type = "response")),
    as.numeric(stats::residuals(fit_tmb, type = "response")),
    tolerance = 1e-6
  )
  nd <- data.frame(x = c(-1, 0, 1), z = c(-0.5, 0, 0.5))
  expect_equal(
    as.numeric(stats::predict(fit_jl, newdata = nd, dpar = "mu", type = "response")),
    as.numeric(stats::predict(fit_tmb, newdata = nd, dpar = "mu", type = "response")),
    tolerance = 1e-6
  )
  expect_equal(
    as.numeric(stats::predict(fit_jl, newdata = nd, dpar = "sigma", type = "response")),
    as.numeric(stats::predict(fit_tmb, newdata = nd, dpar = "sigma", type = "response")),
    tolerance = 1e-6
  )
})
