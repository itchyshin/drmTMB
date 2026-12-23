# R-side handling of the Julia bridge `fit_failed` / `fit_failed_message` keys
# (DRModels.jl #1270). Most tests use hand-built bridge results; the last ones
# run the emitted cross-family helper in Julia against a stub backend.

failed_fit_gaussian <- function(...) {
  d <- data.frame(y = c(1, 2, 3, 2, 4, 3, 5, 4), x = seq_len(8) / 8)
  form <- drmTMB::bf(y ~ x)
  result <- list(
    coef_names = c("mu_(Intercept)", "mu_x"),
    coefficients = c(1, 2),
    vcov = diag(2),
    loglik = -10, aic = 24, bic = 25, df = 2L, nobs = 8L,
    converged = TRUE,
    fitted = list(mu = d$y), residuals = list(mu = rep(0, 8)),
    sigma = list(sigma = rep(1, 8))
  )
  result <- utils::modifyList(result, list(...))
  drmTMB:::new_drmTMB_julia(
    result = result,
    call = quote(drmTMB(y ~ x, data = d, engine = "julia")),
    formula = form, family = gaussian(), data = d,
    family_type = "gaussian"
  )
}

test_that("a failed Julia fit warns with the Julia message and next steps", {
  expect_warning(
    fit <- failed_fit_gaussian(
      loglik = NaN, aic = NaN, bic = NaN, converged = FALSE,
      fit_failed = TRUE, fit_failed_message = "Hessian not positive definite"
    ),
    "Hessian not positive definite"
  )
  expect_true(is.nan(as.numeric(stats::logLik(fit))))
  expect_true(fit$fit_failed)
  expect_match(fit$opt$message, "failed fit")
  expect_false(grepl("reported no convergence", fit$opt$message))
  out <- paste(testthat::capture_messages(print(fit)), collapse = "\n")
  expect_match(out, "FAILED FIT")
  expect_warning(
    failed_fit_gaussian(loglik = NaN, fit_failed = TRUE),
    "engine = \"tmb\""
  )
})

test_that("the failed-fit warning shows NaN as code, not a quoted string", {
  w <- tryCatch(
    failed_fit_gaussian(loglik = NaN, fit_failed = TRUE),
    warning = function(w) conditionMessage(w)
  )
  expect_match(w, "is `NaN`", fixed = TRUE)
  expect_false(grepl("\"NaN\"", w, fixed = TRUE))
})

test_that("summary() marks the coefficient table of a failed fit as not valid", {
  suppressWarnings(fit <- failed_fit_gaussian(
    loglik = NaN, converged = FALSE, fit_failed = TRUE,
    coefficients = c(-6.5e198, Inf)
  ))
  out <- paste(testthat::capture_messages(print(summary(fit))), collapse = "\n")
  expect_match(out, "FAILED FIT")
  expect_match(out, "Fixed effects (link scale) -- NOT VALID", fixed = TRUE)
  # Object contents used by other methods are untouched.
  expect_equal(unname(unlist(stats::coef(fit))), c(-6.5e198, Inf))
  good <- failed_fit_gaussian()
  gout <- paste(testthat::capture_messages(print(summary(good))), collapse = "\n")
  expect_match(gout, "Fixed effects (link scale):", fixed = TRUE)
  expect_false(grepl("NOT VALID", gout))
})

test_that("a good Julia fit is silent and not marked failed", {
  expect_no_warning(fit <- failed_fit_gaussian(fit_failed = FALSE, fit_failed_message = ""))
  expect_false(fit$fit_failed)
  expect_equal(as.numeric(stats::logLik(fit)), -10)
  expect_false(grepl("FAILED FIT", paste(testthat::capture_messages(print(fit)), collapse = "\n")))
})

test_that("an older Julia package with no fit_failed key is unchanged", {
  expect_no_warning(fit <- failed_fit_gaussian())
  expect_false(fit$fit_failed)
  expect_equal(fit$opt$convergence, 0L)
  expect_match(fit$opt$message, "converged, non-degenerate")
})

xfam_fit_from <- function(result) {
  set.seed(20260724)
  n <- 12L
  x <- seq(-1, 1, length.out = n)
  dat <- data.frame(
    y1 = 0.4 + 0.7 * x + stats::rnorm(n, sd = 0.1),
    y2 = stats::rpois(n, exp(0.2 - 0.3 * x)),
    x = x
  )
  form <- drmTMB::bf(mu1 = y1 ~ x, mu2 = y2 ~ x)
  axes <- drmTMB:::drm_julia_xfam_axes(
    formula = form, data = dat, env = environment(),
    tags = c("gaussian", "poisson")
  )
  drmTMB:::new_drmTMB_julia_xfam(
    result = result, call = quote(drmTMB()), formula = form,
    family = c(gaussian(), poisson()), families = c("gaussian", "poisson"),
    axes = axes, data = dat
  )
}

xfam_fit_with <- function(...) {
  result <- list(
    rho_latent = 0.2, rho_ci_wald_lower = -0.1, rho_ci_wald_upper = 0.45,
    rho_ci_prof_lower = -0.08, rho_ci_prof_upper = 0.42,
    beta1 = c(0.4, 0.7), beta2 = c(0.2, -0.3),
    sigma_coef1 = c(-0.5), sigma_coef2 = numeric(),
    lambda1 = 0.35, lambda2 = -0.25, sigma1 = 0.6, sigma2 = NaN,
    loglik = -23.75, converged = TRUE
  )
  xfam_fit_from(utils::modifyList(result, list(...)))
}

test_that("a failed cross-family Julia fit warns and sets NaN logLik", {
  expect_warning(
    fit <- xfam_fit_with(
      loglik = NaN, converged = FALSE,
      fit_failed = TRUE, fit_failed_message = "line search failed"
    ),
    "line search failed"
  )
  expect_true(is.nan(fit$logLik))
  expect_true(fit$fit_failed)
  expect_match(fit$opt$message, "failed fit")
  out <- paste(testthat::capture_messages(print(fit)), collapse = "\n")
  expect_match(out, "FAILED FIT")
  expect_no_warning(good <- xfam_fit_with())
  expect_false(good$fit_failed)
})

test_that("the opt slot words failure as a failed fit", {
  slot <- drmTMB:::drm_julia_opt_slot(list(converged = FALSE, fit_failed = TRUE))
  expect_true(slot$fit_failed)
  expect_equal(slot$convergence, 1L)
  expect_match(slot$message, "failed fit")
  slot_old <- drmTMB:::drm_julia_opt_slot(list(converged = FALSE))
  expect_false(slot_old$fit_failed)
  expect_match(slot_old$message, "reported no convergence")
})

test_that("summary() marks the random-effects table of a failed fit as not valid", {
  suppressWarnings(fit <- failed_fit_gaussian(loglik = NaN, fit_failed = TRUE))
  fit$sdpars <- list(mu = c("(1 | g)" = 0.5))
  out <- paste(testthat::capture_messages(print(summary(fit))), collapse = "\n")
  expect_match(
    out, "Random effects (SD, response scale) -- NOT VALID",
    fixed = TRUE
  )
  good <- failed_fit_gaussian()
  good$sdpars <- fit$sdpars
  gout <- paste(testthat::capture_messages(print(summary(good))), collapse = "\n")
  expect_match(gout, "Random effects (SD, response scale):", fixed = TRUE)
  expect_false(grepl("NOT VALID", gout))
})

test_that("braces in the Julia message are shown, not evaluated", {
  expect_warning(
    failed_fit_gaussian(
      loglik = NaN, fit_failed = TRUE,
      fit_failed_message = "bad {no_such_object} {.code"
    ),
    "bad {no_such_object} {.code",
    fixed = TRUE
  )
})

# Run the helper exactly as drm_julia_setup() registers it, with a stub in place
# of the Julia package. Each case is the stubbed fit_mixed_family() return.
run_emitted_xfam_helper <- function(julia) {
  script <- withr::local_tempfile(fileext = ".jl")
  writeLines(enc2utf8(c(
    "module drmTMB_backend",
    "Gaussian() = 1; Poisson() = 2",
    "const fit = Ref{Any}()",
    "fit_mixed_family(; kwargs...) = fit[]",
    "end",
    drmTMB:::drm_julia_xfam_helper_source(),
    "function run_case(case, loglik, converged)",
    "    drmTMB_backend.fit[] = (; rho_latent = 0.2,",
    "        rho_ci_wald = (-0.1, 0.45), rho_ci_profile = (-0.08, 0.42),",
    "        \u03b21 = [0.4, 0.7], \u03b22 = [0.2, -0.3],",
    "        \u03b2\u03c31 = [-0.5], \u03b2\u03c32 = Float64[],",
    "        \u03bb1 = 0.35, \u03bb2 = -0.25, \u03c31 = 0.6, \u03c32 = NaN,",
    "        loglik = loglik, converged = converged, iterations = 7)",
    "    x = zeros(2, 1)",
    "    out = drmTMB_mixed_family([0.0, 1.0], x, \"gaussian\", [0.0, 1.0], x, \"poisson\", x, x)",
    "    for (k, v) in out",
    "        println(case, '\\t', k, '\\t', v isa AbstractString ? v : join(vcat(v), ','))",
    "    end",
    "end",
    "run_case(\"good\", -23.75, true)",
    "run_case(\"penalty\", -1.0e10, true)",
    "run_case(\"nonfinite\", -Inf, false)",
    "run_case(\"sentinel_old\", -1.0e18, true)",
    "@eval drmTMB_backend _loglik_is_failed(loglik, converged) = loglik == -1.0e18",
    "run_case(\"sentinel\", -1.0e18, true)"
  )), script, useBytes = TRUE)
  lines <- system2(julia, c("--startup-file=no", shQuote(script)), stdout = TRUE)
  parts <- strsplit(lines, "\t", fixed = TRUE)
  cases <- vapply(parts, `[[`, character(1L), 1L)
  lapply(split(parts, cases), function(rows) {
    out <- lapply(rows, function(row) {
      key <- row[[2L]]
      value <- if (length(row) >= 3L) row[[3L]] else ""
      if (identical(key, "fit_failed_message")) {
        value
      } else if (value %in% c("true", "false")) {
        identical(value, "true")
      } else {
        as.numeric(strsplit(value, ",", fixed = TRUE)[[1L]])
      }
    })
    stats::setNames(out, vapply(rows, `[[`, character(1L), 2L))
  })
}

test_that("the emitted cross-family helper sends the failure keys", {
  source <- drmTMB:::drm_julia_xfam_helper_source()
  expect_match(source, "\"fit_failed\"", fixed = TRUE)
  expect_match(source, "\"fit_failed_message\"", fixed = TRUE)

  # Needs only a julia binary: no packages and no DRModels checkout.
  skip_on_cran()
  julia <- unname(Sys.which("julia"))
  skip_if_not(nzchar(julia), "julia is not on the PATH")
  results <- run_emitted_xfam_helper(julia)

  for (case in c("penalty", "nonfinite", "sentinel")) {
    expect_warning(
      fit <- xfam_fit_from(results[[case]]),
      "non-finite or hit its failure value"
    )
    expect_true(fit$fit_failed, info = case)
    expect_true(is.nan(fit$logLik), info = case)
    expect_identical(fit$opt$convergence, 1L, info = case)
    out <- paste(testthat::capture_messages(print(summary(fit))), collapse = "\n")
    expect_match(out, "NOT VALID", info = case)
  }
  expect_no_warning(good <- xfam_fit_from(results$good))
  expect_false(good$fit_failed)
  expect_equal(good$logLik, -23.75)
  # A backend without _loglik_is_failed() is still read, not an error.
  expect_false(results$sentinel_old$fit_failed)
})
