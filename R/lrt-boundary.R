#' Boundary-corrected likelihood-ratio test for variance components
#'
#' `chibar_pvalue()` and `lrt_boundary()` are the chi-bar-square (\eqn{\bar\chi^2})
#' boundary-corrected likelihood-ratio machinery for testing `q` **variance
#' components = 0**, ported term-for-term from `DRM.jl`'s `src/chibar.jl`
#' (`chibar_pvalue`, lines 83-95; `lrt_boundary`, lines 134-140, at DRM.jl
#' pin `430ef64cc`). Testing a variance at zero is a *boundary* problem: the
#' null value sits on the edge of the parameter space, so the usual
#' \eqn{\chi^2(q)} reference for `2 * (logLik(full) - logLik(reduced))` is
#' wrong and **conservative** (its p-values are too large, so the test loses
#' power). Under the regularity conditions of Self and Liang (1987) and Stram
#' and Lee (1994) the statistic follows a mixture of \eqn{\chi^2}
#' distributions instead:
#'
#' * `q = 1` (one boundary parameter, e.g. dropping one `(1 | g)`): the null
#'   is \eqn{0.5\,\chi^2_0 + 0.5\,\chi^2_1}, so `p = 0.5 * P(chisq_1 > stat)`.
#'   At `stat = 0` this is `0.5`; for `stat > 0` it is exactly half the naive
#'   \eqn{\chi^2_1} p-value.
#' * `q = 2` (two **independent** boundary parameters): the null is
#'   \eqn{0.25\,\chi^2_0 + 0.5\,\chi^2_1 + 0.25\,\chi^2_2}, so
#'   `p = 0.5 * P(chisq_1 > stat) + 0.25 * P(chisq_2 > stat)`. At `stat = 0`
#'   this is `0.75`.
#'
#' `confint(method = "wald")` only *flags* a variance component at its
#' boundary (`conf.status = "wald_at_boundary"`); this pair computes a p-value
#' that is correct there. [anova.drmTMB()] uses `lrt_boundary()`'s p-value
#' automatically when exactly one or two standard deviations are added, and
#' when a Poisson fit is compared with a nested NB2 fit that adds only the
#' `sigma` intercept (#1557). The mixture is a large-sample result. In small
#' samples (few observations for Poisson against NB2, few groups for a
#' random-effect standard deviation) it is conservative: the test rejects a
#' true null less often than the stated level. [anova.drmTMB()] gives the
#' rates measured for Poisson against NB2. `anova(..., test = "bootstrap")` and
#' `drm_lrtest(..., test = "bootstrap")` replace the mixture with a
#' parametric null simulated from the reduced fit.
#'
#' @section Assumptions:
#' * The `q` parameters dropped between `full` and `reduced` are variances
#'   tested at the boundary `0`, and `reduced` is `full` with exactly those
#'   components removed (nested models, same data).
#' * For `q = 2` the two components are independent (zero information
#'   correlation). With correlated components the 0.25/0.5/0.25 weights
#'   depend on the information matrix and this mixture is only approximate.
#' * All other parameters are interior, so the standard asymptotic expansion
#'   holds for them.
#' * Maximum-likelihood fits. REML log-likelihoods are comparable only across
#'   variance structures with the same fixed effects, so `lrt_boundary()`
#'   aborts when either fit is REML and the two mean structures differ, or
#'   when one fit is REML and the other ML. A penalized (`penalty =
#'   drm_phylo_penalty(...)`, MAP) comparison warns and then aborts because its
#'   variance components
#'   are shrunk by the prior, so the likelihood ratio has no chi-square
#'   reference. Experimental MSPL fits abort as for every likelihood method.
#'
#' A negative statistic (the reduced model fit *better*, which signals
#' non-nested models or a fit that did not converge) is returned as-is but is
#' clamped to `0` inside both p-values, which then take their boundary values
#' (`0.5` for `q = 1`, `0.75` for `q = 2`; `1` for the naive p-value). Inspect
#' `statistic` directly in that case.
#'
#' @param statistic Likelihood-ratio statistic(s),
#'   `2 * (logLik(full) - logLik(reduced))`. Vectorised; `NA` propagates.
#' @param q Number of variance components tested at zero (the mixture
#'   order). Only `1` and `2` are supported; any other value aborts, as in
#'   `DRM.jl`.
#' @param full A `drmTMB` fit carrying the `q` variance component(s).
#' @param reduced The same model with those component(s) removed.
#'
#' @return `chibar_pvalue()` returns a numeric vector of upper-tail p-values
#'   the length of `statistic`.
#'
#'   `lrt_boundary()` returns a list of class `drm_lrt_boundary` with
#'   elements `statistic` (`2 * (logLik(full) - logLik(reduced))`), `q`,
#'   `pvalue`, `pvalue_naive`, and `df` (`df(full) - df(reduced)`, the number
#'   of extra parameters in `full`; `DRM.jl` does not report it). Let
#'   `r = df - q` be the number of additional regular (interior) restrictions.
#'   `q` must satisfy `1 <= q <= df`. When `r == 0`, `pvalue` is
#'   `chibar_pvalue(statistic, q)`; when `r > 0`, the same binomial weights
#'   sit on \eqn{\chi^2(r + k)} for \eqn{k = 0, \dots, q} (Self & Liang 1987;
#'   Stram & Lee 1994), matching `DRModels.jl`. `pvalue_naive` is the
#'   \eqn{\chi^2(\text{df})} upper tail at `max(statistic, 0)` (always
#'   `pvalue <= pvalue_naive`). The two fits must be on the same observations.
#'   For `engine = "julia"` fits only the number of observations is checked,
#'   not which rows they are.
#'
#' @references
#' Self, S. G. and Liang, K.-Y. (1987). Asymptotic properties of maximum
#' likelihood estimators and likelihood ratio tests under nonstandard
#' conditions. *Journal of the American Statistical Association*, 82,
#' 605-610.
#'
#' Stram, D. O. and Lee, J. W. (1994). Variance components testing in the
#' longitudinal mixed effects model. *Biometrics*, 50, 1171-1177.
#'
#' @examples
#' chibar_pvalue(3.5, q = 1)
#' chibar_pvalue(3.5, q = 1) == 0.5 * pchisq(3.5, 1, lower.tail = FALSE)
#' chibar_pvalue(0, q = 1)   # 0.5, the boundary point mass
#' chibar_pvalue(0, q = 2)   # 0.75
#'
#' # Random intercept vs no random effect: dropping (1 | g) removes ONE
#' # variance, so q = 1.
#' set.seed(20260610)
#' G <- 30; m <- 12
#' g <- factor(rep(seq_len(G), each = m))
#' x <- rnorm(G * m)
#' b <- 0.8 * rnorm(G)
#' dat <- data.frame(y = 0.5 - 0.4 * x + b[g] + 0.7 * rnorm(G * m), x = x, g = g)
#' full <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(), data = dat)
#' reduced <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
#' lrt_boundary(full, reduced, q = 1)
#' @name lrt-boundary
NULL

#' @rdname lrt-boundary
#' @export
chibar_pvalue <- function(statistic, q = 1L) {
  drm_validate_chibar_q(q)
  if (!is.numeric(statistic)) {
    cli::cli_abort("{.arg statistic} must be numeric.")
  }
  # Boundary clamp, as DRM.jl `chibar.jl:84`: a negative statistic returns the
  # boundary value. `pmax()` keeps NA as NA.
  s <- pmax(as.numeric(statistic), 0)
  p <- 0.5 * stats::pchisq(s, df = 1, lower.tail = FALSE)
  if (q == 2L) {
    p <- p + 0.25 * stats::pchisq(s, df = 2, lower.tail = FALSE)
  }
  p
}

# Same binomial weights as `chibar_pvalue()`, on chisq(r + k) for k = 0..q.
# `r = 0` stays in `chibar_pvalue()` so the chisq(0) atom is kept.
drm_chibar_shifted_pvalue <- function(statistic, q, r) {
  r <- as.integer(r)
  if (r <= 0L) {
    return(chibar_pvalue(statistic, q))
  }
  drm_validate_chibar_q(q)
  s <- pmax(as.numeric(statistic), 0)
  if (as.integer(q) == 1L) {
    0.5 * stats::pchisq(s, df = r, lower.tail = FALSE) +
      0.5 * stats::pchisq(s, df = r + 1L, lower.tail = FALSE)
  } else {
    0.25 * stats::pchisq(s, df = r, lower.tail = FALSE) +
      0.5 * stats::pchisq(s, df = r + 1L, lower.tail = FALSE) +
      0.25 * stats::pchisq(s, df = r + 2L, lower.tail = FALSE)
  }
}

#' @rdname lrt-boundary
#' @export
lrt_boundary <- function(full, reduced, q = 1L) {
  drm_validate_chibar_q(q)
  drm_validate_lrt_boundary_fit(full, "full")
  drm_validate_lrt_boundary_fit(reduced, "reduced")
  drm_lrt_boundary_map_guard(full, reduced)
  drm_lrt_boundary_reml_guard(full, reduced)

  ll_full <- as.numeric(drm_stored_loglik(full))
  ll_reduced <- as.numeric(drm_stored_loglik(reduced))
  df_full <- as.numeric(full$df)
  df_reduced <- as.numeric(reduced$df)
  if (isTRUE(df_full <= df_reduced)) {
    cli::cli_abort(c(
      "{.arg full} must have more parameters than {.arg reduced} (df {df_full} vs {df_reduced}).",
      "i" = "Did you pass the arguments as {.code lrt_boundary(reduced, full)}? The order is {.code lrt_boundary(full, reduced, q)}."
    ))
  }

  n_full <- as.numeric(stats::nobs(full))
  n_reduced <- as.numeric(stats::nobs(reduced))
  if (!isTRUE(all.equal(n_full, n_reduced))) {
    cli::cli_abort(c(
      "{.arg full} and {.arg reduced} must be fitted to the same observations (nobs {n_full} vs {n_reduced}).",
      "i" = "Nested models are compared on one data set; check for rows dropped by missing values in one fit only."
    ))
  }
  drm_abort_unless_same_likelihood_rows(full, reduced, "lrt_boundary")
  drm_lrtest_weights_guard(reduced, full, fn = "lrt_boundary")
  df <- df_full - df_reduced
  if (q > df) {
    cli::cli_abort(c(
      "{.fn lrt_boundary}: {.arg q} must satisfy {.code 1 <= q <= df} (got {.code q = {q}}, {.code df = {df}}).",
      "i" = "{.arg full} has only {df} more parameter{?s} than {.arg reduced}, so at most {df} boundary variance component{?s} can be tested."
    ))
  }

  statistic <- 2 * (ll_full - ll_reduced)
  q_int <- as.integer(q)
  r <- df - q_int
  out <- list(
    statistic = statistic,
    q = q_int,
    pvalue = drm_chibar_shifted_pvalue(statistic, q_int, r),
    pvalue_naive = stats::pchisq(max(statistic, 0), df = df, lower.tail = FALSE),
    df = df
  )
  class(out) <- "drm_lrt_boundary"
  out
}

#' @export
print.drm_lrt_boundary <- function(x, ...) {
  cat("Boundary-corrected likelihood-ratio test (chi-bar-square mixture)\n")
  cat(sprintf(
    "  statistic = %.4f on %d boundary variance component%s (df = %g)\n",
    x$statistic, x$q, if (x$q == 1L) "" else "s", x$df
  ))
  cat(sprintf("  p-value (chi-bar-square) = %s\n", format.pval(x$pvalue, digits = 4)))
  cat(sprintf("  p-value (naive chisq_%g)   = %s\n", x$df, format.pval(x$pvalue_naive, digits = 4)))
  if (x$statistic < 0) {
    cat("  note: negative statistic clamped to 0 in both p-values; check that the models are nested and converged.\n")
  }
  invisible(x)
}

drm_validate_chibar_q <- function(q) {
  ok <- is.numeric(q) && length(q) == 1L && !is.na(q) && q %in% c(1, 2)
  if (!ok) {
    cli::cli_abort(c(
      "{.arg q} must be 1 or 2 (the number of boundary variance components).",
      "i" = "For q = 1 the mixture is 0.5 chisq_0 + 0.5 chisq_1; for q = 2 (independent components) it is 0.25 chisq_0 + 0.5 chisq_1 + 0.25 chisq_2."
    ))
  }
  invisible(TRUE)
}

drm_validate_lrt_boundary_fit <- function(fit, arg) {
  if (!inherits(fit, c("drmTMB", "drmTMB_julia"))) {
    cli::cli_abort("{.arg {arg}} must be a {.cls drmTMB} fit.")
  }
  drm_abort_mspl_inference(fit, "lrt_boundary")
  invisible(TRUE)
}

drm_lrt_boundary_estimator <- function(fit) {
  if (is.null(fit$estimator)) "ML" else as.character(fit$estimator)
}

# Penalized (MAP) fits shrink their variance components toward zero, so the
# likelihood ratio of two such fits has no chi-square (or chi-bar-square)
# reference. Mirrors DRM.jl's `_map_compare_guard` (src/comparison.jl:151-158),
# which `lrtest` applies; note DRM.jl's own `lrt_boundary` does not, so this
# is a deliberate tightening on the R side.
drm_lrt_boundary_map_guard <- function(full, reduced) {
  penalized <- vapply(
    list(full, reduced),
    function(f) identical(drm_lrt_boundary_estimator(f), "MAP") || !is.null(f$penalty),
    logical(1L)
  )
  if (any(penalized)) {
    drm_lrtest_map_warning("lrt_boundary")
    cli::cli_abort(c(
      "{.fn lrt_boundary} cannot compare penalized (MAP) fits.",
      "i" = "A penalized fit optimizes a prior-adjusted objective, so the likelihood-ratio statistic has no standard chi-square reference. Refit both without priors or penalties."
    ))
  }
  invisible(TRUE)
}

# Mean-structure fingerprint for the REML guard: the coefficient names of every
# mean block (`mu`, or `mu1`/`mu2` for bivariate fits). Mirrors DRM.jl's
# `_mean_structure` (src/comparison.jl:117-125).
drm_lrt_boundary_mean_structure <- function(fit) {
  coefs <- fit$coefficients
  blocks <- names(coefs)[grepl("^mu", names(coefs))]
  unlist(lapply(blocks, function(b) paste(b, names(coefs[[b]]), sep = ":")))
}

# REML guard, as DRM.jl `_reml_compare_guard` (src/comparison.jl:133-142):
# restricted likelihoods are built on the error contrasts of the fixed-effect
# design, so they are comparable only across variance structures with the same
# mean structure. DRM.jl only checks the mean structure when either fit is
# REML; drmTMB additionally refuses an ML-vs-REML pair, whose likelihoods are
# on different scales whatever the mean structure.
drm_lrt_boundary_reml_guard <- function(full, reduced) {
  reml <- c(isTRUE(full$REML), isTRUE(reduced$REML))
  if (!any(reml)) {
    return(invisible(TRUE))
  }
  if (!all(reml)) {
    cli::cli_abort(c(
      "{.fn lrt_boundary} cannot compare an ML fit with a REML fit.",
      "i" = "Refit both with the same {.arg REML} setting."
    ))
  }
  if (!identical(
    drm_lrt_boundary_mean_structure(full),
    drm_lrt_boundary_mean_structure(reduced)
  )) {
    cli::cli_abort(c(
      "{.fn lrt_boundary} cannot compare REML fits with different fixed-effect (mean) structures.",
      "i" = "REML log-likelihoods are comparable only across variance structures with the same mean structure. Refit both with {.code REML = FALSE} for a cross-mean-structure test."
    ))
  }
  invisible(TRUE)
}
