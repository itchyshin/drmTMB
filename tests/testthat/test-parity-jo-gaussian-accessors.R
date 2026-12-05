# DRModels.jl scorecard (#1689): jo_coeftable, jo_stderror, and the ML-fit
# part of jo_reml_ml_loglik. ML-at-REML is not covered.
#
# Julia coeftable -> R coef, sqrt(diag(vcov)), derived normal z/p, and
# confint Wald bounds (95%, link scale). Julia stderror -> sqrt(diag(vcov)).
# Julia ml_loglik -> R logLik on a fit with REML = FALSE.
#
# data-jo-gaussian-ls.csv contains y, x, z, f from the 300-row scorecard
# main.csv (codex-parity-1203/scorecard2/gen_data.R, seed 20261203).
# Reference: tools/drmjl-parity/make-reference-jo-gaussian-ls.jl,
# DRModels.jl main ffe6b6f33d7076e07797a1c5d5d850d9572fd11d,
# Totoro, Julia 1.12.6, 2026-12-04 ~21:40 MT. Julia is not needed here.
#
# Observed on drmTMB 8d950ba76 (R 4.5.3, box): logLik ~1e-12 abs,
# estimates <= 1.5e-10 rel, SEs <= 7.8e-7 rel, bounds ~1e-7 abs.
# Bands: logLik 1e-6 abs; estimates and CI bounds 1e-5 abs;
# SEs, z and p 1e-4 rel.

test_that("Gaussian location-scale ML accessors match DRModels.jl", {
  # drmjl_parity_tol lives in test-drmjl-parity-fixtures.R, not a shared
  # helper; use the same bands locally without a test-file order dependency.
  tol <- list(loglik = 1e-6, coef = 1e-5, se_rel = 1e-4)

  # Julia labels (and row order) -> R parameter keys.
  key <- c(
    "mu: (Intercept)" = "mu:(Intercept)",
    "mu: x" = "mu:x",
    "mu: f: b" = "mu:fb",
    "sigma: (Intercept)" = "sigma:(Intercept)",
    "sigma: z" = "sigma:z"
  )
  # Reference vectors follow the Julia row order above.
  ref <- list(
    estimate = c(
      0.6008105924481394, 0.45218302770556273, 0.33702478956294446,
      -0.0413481279611613, 0.21491721368171976
    ),
    # The printed coeftable Std.Error and stderror vectors are identical.
    se = c(
      0.07444835751015043, 0.051870250387999105, 0.10746264140129681,
      0.04087364546561164, 0.04325360215084027
    ),
    z = c(
      8.070165851089781, 8.717579427960144, 3.1362042210036107,
      -1.0116085191360986, 4.968770298765617
    ),
    p = c(
      7.020274035434178e-16, 2.8421242510500357e-18, 0.0017114997856965818,
      0.3117252709826658, 6.737882855834019e-7
    ),
    lower = c(
      0.4548944930200822, 0.35051920507600953, 0.1264018827328594,
      -0.12145900099061915, 0.13014171126444846
    ),
    upper = c(
      0.7467266918761966, 0.5538468503351159, 0.5476476963930295,
      0.03876274506829655, 0.29969271609899106
    ),
    ml_loglik = -416.2539932127011
  )

  in_julia_order <- function(x, keys) {
    expect_length(x, length(keys))
    expect_true(all(keys %in% names(x)))
    unname(x[keys])
  }

  max_error <- function(actual, expected, relative = FALSE) {
    expect_gt(length(expected), 0L)
    expect_length(actual, length(expected))
    expect_true(all(is.finite(actual)))
    expect_true(all(is.finite(expected)))
    error <- abs(actual - expected)
    if (relative) {
      expect_true(all(expected != 0))
      error <- error / abs(expected)
    }
    max(error)
  }

  dat <- utils::read.csv(
    testthat::test_path("fixtures", "drmjl-parity", "data-jo-gaussian-ls.csv"),
    stringsAsFactors = FALSE
  )
  dat$f <- factor(dat$f, levels = c("a", "b"))
  # Pin treatment coding so a session-level contr.sum cannot change mu:fb.
  stats::contrasts(dat$f) <- stats::contr.treatment(levels(dat$f), base = 1L)
  fit <- drmTMB(
    bf(y ~ x + f, sigma ~ z), family = gaussian(), data = dat, engine = "tmb"
  )
  expect_true(summary(fit)$converged)
  expect_identical(fit$REML, FALSE)

  r_key <- unname(key)
  # unlist(coef()) uses a dot to separate the parameter and term.
  coef_key <- sub(":", ".", r_key, fixed = TRUE)
  estimate <- in_julia_order(unlist(coef(fit)), coef_key)
  se <- in_julia_order(sqrt(diag(vcov(fit))), r_key)
  expect_lte(max_error(estimate, ref$estimate), tol$coef)
  expect_lte(max_error(se, ref$se, relative = TRUE), tol$se_rel)

  z <- estimate / se
  p <- 2 * stats::pnorm(abs(z), lower.tail = FALSE)
  expect_lte(max_error(z, ref$z, relative = TRUE), tol$se_rel)
  expect_lte(max_error(p, ref$p, relative = TRUE), tol$se_rel)

  ci <- confint(fit)
  expect_equal(ci$level, rep(0.95, length(key)))
  expect_equal(as.character(ci$method), rep("wald", length(key)))
  expect_equal(as.character(ci$scale), rep("link", length(key)))
  ci_key <- paste0("fixef:", r_key)
  lower <- in_julia_order(stats::setNames(ci$lower, ci$parm), ci_key)
  upper <- in_julia_order(stats::setNames(ci$upper, ci$parm), ci_key)
  expect_lte(max_error(lower, ref$lower), tol$coef)
  expect_lte(max_error(upper, ref$upper), tol$coef)

  expect_lte(max_error(as.numeric(logLik(fit)), ref$ml_loglik), tol$loglik)
})
