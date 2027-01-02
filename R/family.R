# The per-family `links = c(...)` fields in the constructors below are family
# constructor metadata. The canonical *runtime* link table is `drm_dpar_link()`
# in R/methods.R, keyed by model_type; every runtime link query routes through
# it (issue #713.2). When you add or change a family's links here, mirror the
# change in that switch so the constructor metadata and the runtime table stay
# consistent. See the header comment on `drm_dpar_link()` for why the two are
# documented-not-refactored rather than unified into a single source.

#' Bivariate Gaussian response family
#'
#' `biv_gaussian()` defines a two-response Gaussian distribution with formulas
#' for both locations, both residual standard deviations, and residual
#' correlation `rho12`. The residual-correlation link is recorded as
#' `"atanh_guarded"` because fitted response-scale correlations use
#' `rho12 = 0.999999 * tanh(eta_rho12)`.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' biv_gaussian()
biv_gaussian <- function() {
  structure(
    list(
      name = "biv_gaussian",
      family = "biv_gaussian",
      n_response = 2L,
      dpars = c("mu1", "mu2", "sigma1", "sigma2", "rho12"),
      links = c(
        mu1 = "identity",
        mu2 = "identity",
        sigma1 = "log",
        sigma2 = "log",
        rho12 = "atanh_guarded"
      )
    ),
    class = "drm_family"
  )
}

#' Bivariate lognormal response family
#'
#' `biv_lognormal()` defines an exact two-response lognormal distribution.
#' Its `rho12` is the residual correlation on the log-response scale, not a
#' raw-response correlation and not the frozen-margin association `eta`.
#' Use `missing = miss_control(response = "include")`
#' to retain one-sided observations in unweighted fixed-effect fits.
#' Use complete predictor columns and at least one complete response pair.
#' Native maximum-likelihood fits also allow one matched labelled
#' random-intercept block, such as `(1 | p | site)` in both `mu1` and `mu2`,
#' with intercept-only `sigma1`, `sigma2`, and `rho12` and complete response
#' pairs. This models correlated site deviations in the two log-response
#' locations.
#' Fixed-effect `biv_lognormal()` models are admitted through
#' `engine = "julia"`; see `vignette("julia-engine", package = "drmTMB")`.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' biv_lognormal()
biv_lognormal <- function() {
  structure(
    list(
      name = "biv_lognormal",
      family = "biv_lognormal",
      n_response = 2L,
      dpars = c("mu1", "mu2", "sigma1", "sigma2", "rho12"),
      links = c(
        mu1 = "identity", mu2 = "identity", sigma1 = "log",
        sigma2 = "log", rho12 = "atanh_guarded"
      )
    ),
    class = "drm_family"
  )
}

#' Bivariate Student-t response family
#'
#' `biv_student()` defines an exact two-response elliptical Student-t
#' distribution with one shared degrees-of-freedom parameter `nu`. Its
#' `sigma1` and `sigma2` parameters are Student-t scales, and `rho12` is the
#' residual scatter correlation. The response covariance exists because the
#' fitted transform enforces `nu > 2`; its marginal standard deviations are
#' `sigma_j * sqrt(nu / (nu - 2))`.
#'
#' The current model allows fixed effects in `mu1` and `mu2`, with
#' intercept-only `sigma1`, `sigma2`, shared `nu`, and `rho12`. Random effects,
#' parameter predictors outside the locations and
#' interval inference are not supported.
#' Use `missing = miss_control(response = "include")`
#' to retain one-sided observations in unweighted fixed-effect fits.
#' Use complete predictor columns and at least one complete response pair.
#' Fixed-effect `biv_student()` models
#' are admitted through `engine = "julia"`; see
#' `vignette("julia-engine", package = "drmTMB")`.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' biv_student()
biv_student <- function() {
  structure(
    list(
      name = "biv_student",
      family = "biv_student",
      n_response = 2L,
      dpars = c("mu1", "mu2", "sigma1", "sigma2", "nu", "rho12"),
      links = c(
        mu1 = "identity", mu2 = "identity", sigma1 = "log",
        sigma2 = "log", nu = "logm2", rho12 = "atanh_guarded"
      )
    ),
    class = "drm_family"
  )
}

#' Student-t response family
#'
#' `student()` defines a one-response Student-t distribution with formulas for
#' location `mu`, residual scale `sigma`, and degrees of freedom `nu`.
#'
#' Here `sigma` is the Student-t **scale**, not the response standard deviation.
#' The density is the location-scale t evaluated at `z = (y - mu) / sigma`, so the
#' standard deviation of `y` is `SD[y] = sigma * sqrt(nu / (nu - 2))` for `nu > 2`
#' and is strictly larger than `sigma` (about 73% larger at `nu = 3`, shrinking to
#' `sigma` as `nu -> Inf`). The Student-t family uses this scale because the
#' location-scale t has no closed-form standard-deviation parameterization, and
#' both `drmTMB` and its `DRM.jl` twin fit `sigma` as the scale.
#'
#' The `nu` parameter uses a log link with a lower bound of 2:
#' `nu = 2 + exp(eta_nu)`. This keeps the fitted distribution in the
#' finite-variance region (`nu > 2`) while still allowing heavy tails. The lower
#' bound is a deliberate design choice, not a standard-deviation requirement: it
#' guarantees a finite variance and a well-defined `SD[y]`. The model therefore
#' **cannot** represent the very heavy tails of `nu <= 2` (for example a
#' Cauchy-like `nu = 1`); data that genuinely need `nu <= 2` would require lifting
#' the floor, which is not implemented. `check_drm()` warns when the fitted `nu`
#' approaches the boundary at 2, where the slant of the likelihood in `nu` is
#' weakly identified.
#' Ordinary `mu` random intercepts and independent numeric slopes such as
#' `(1 | id)` and `(0 + x | id)` are supported. One complete-data unlabelled
#' correlated intercept-slope block `(1 + x | id)` in `mu` is also supported as
#' the only random or structured effect (point fit only; interval coverage has
#' not been studied), with an optional `sd(id, dpar = "mu", coef = "x") ~ w`
#' formula for either or both standard deviations; labels, more than one slope, and `engine = "julia"`
#' are refused. `REML = TRUE` is accepted for this block as an experimental
#' fit, but not together with an `sd()` formula. Other correlated slopes,
#' `sigma` random effects, and `nu` random effects are not supported.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' student()
student <- function() {
  structure(
    list(
      name = "student",
      family = "student",
      n_response = 1L,
      dpars = c("mu", "sigma", "nu"),
      links = c(mu = "identity", sigma = "log", nu = "logm2")
    ),
    class = "drm_family"
  )
}

#' Skew-normal response family
#'
#' `skew_normal()` defines a one-response skew-normal distribution with
#' formulas for location `mu`, residual standard deviation `sigma`, and
#' residual slant `nu`.
#'
#' The implemented family is univariate:
#' `mu = eta_mu`, `log(sigma) = eta_sigma`, and `nu = eta_nu`. The likelihood
#' transforms internally to the native Azzalini location `xi`, scale `omega`,
#' and slant `alpha = nu`, but user-facing methods keep the public moment
#' parameterization: [fitted()] returns `E[y] = mu`, [stats::sigma()] returns
#' `SD[y] = sigma`, and `predict(..., dpar = "nu")` returns the residual slant.
#' Positive `nu` gives right-skewed residuals, negative `nu` gives left-skewed
#' residuals, and `nu = 0` reduces to the Gaussian location-scale likelihood.
#' When `nu` carries covariates (`nu ~ x`), Wald standard errors on those
#' slopes are unreliable near the Gaussian null because the information matrix
#' is singular at `nu = 0`. [check_drm()] records a note on such fits; compare
#' a Gaussian model. Profile and likelihood-ratio inference do not reliably fix
#' this. On either engine, [check_drm()] warns, and a Wald [confint()] for `nu`
#' warns, when the fit is compatible with `nu = 0`: every fitted `|nu|` is
#' below 0.5, or a 95% Wald test that the `nu` coefficients are all zero does
#' not reject.
#'
#' Ordinary unlabelled random intercepts and independent numeric slopes such as
#' `(1 | id)` and `(0 + x | id)` may enter `mu`. Correlated or labelled `mu`
#' slopes, `sigma` or `nu` random effects, `sd(group)` scale formulas, structured
#' effects, known sampling covariance, bivariate skew-normal models, residual
#' `rho12`, and latent `skew(id)` syntax remain unsupported. Fixed-effect
#' `skew_normal()` models are admitted through `engine = "julia"`; see
#' `vignette("julia-engine", package = "drmTMB")`.
#'
#' The score in `nu` is zero at `nu = 0`, so the Gaussian fit is always a
#' stationary point of the skew-normal likelihood. A fit could stop there
#' although a better fit exists, because the starting sign of the slant is taken
#' from the skewness of preliminary residuals, which can have the wrong sign when
#' the model has random effects or predictors for `sigma`. Every fit that
#' estimates `nu` is therefore rerun twice from its own estimates, with the `nu`
#' intercept at 2 and at -2, or with one slant of 2 or -2 in every row when `nu`
#' has no intercept, as in `nu ~ 0 + f`. A rerun replaces the first fit only when
#' its log-likelihood is higher by more than `1e-5`, its optimiser converged and
#' no fitted slant is above 100 in absolute value; a warning is given when a clearly better
#' rerun is turned down for this. The choice does not depend on
#' `se`. The three attempts are listed in `fit$slant_restart_attempts`. The reruns
#' make a skew-normal fit take about two to five times as long. They are skipped
#' when [drm_control()] is given `start` or `multi_start` above 1. Two reruns do
#' not prove that the best fit was found, in particular when `nu` has predictors.
#' When the residual SD of the response is very small (about 0.001), the Hessian
#' can fail and [convergence_status()] is then `"degenerate"`; express such a
#' response in a smaller unit.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' skew_normal()
skew_normal <- function() {
  structure(
    list(
      name = "skew_normal",
      family = "skew_normal",
      n_response = 1L,
      dpars = c("mu", "sigma", "nu"),
      links = c(mu = "identity", sigma = "log", nu = "identity")
    ),
    class = "drm_family"
  )
}

#' Lognormal response family
#'
#' `lognormal()` defines a one-response positive continuous distribution with
#' formulas for log-location `mu` and log-scale `sigma`.
#'
#' The model is defined on the log response scale:
#' `log(y) ~ Normal(mu, sigma^2)`. The fitted distributional parameter `mu` is
#' therefore the mean of `log(y)`, not the arithmetic mean of `y`.
#' Ordinary `mu` random intercepts such as `(1 | id)` are supported in the
#' current positive-continuous mixed model; the independent numeric slope
#' `(0 + x | id)` also fits but is a recovery-grade route only (trust the
#' point estimate, not the interval). One complete-data ordinary unlabelled
#' correlated intercept-slope block `(1 + x | id)` is also supported. Only its
#' point-estimate recovery has been checked; do not treat its intervals as
#' coverage-validated. It estimates group-level `sd0`, `sd1`, and `rho_re`
#' (never residual `rho12`).
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' lognormal()
lognormal <- function() {
  structure(
    list(
      name = "lognormal",
      family = "lognormal",
      n_response = 1L,
      dpars = c("mu", "sigma"),
      links = c(mu = "identity", sigma = "log")
    ),
    class = "drm_family"
  )
}

#' Tweedie response family
#'
#' `tweedie()` defines a one-response Tweedie compound Poisson-Gamma
#' distribution for non-negative continuous responses with exact zeros.
#'
#' The implemented contract is univariate:
#' `log(mu) = eta_mu`, `log(sigma) = eta_sigma`,
#' `nu = 1 + plogis(eta_nu)`, `phi = sigma^2`, `E[y] = mu`, and
#' `Var(y) = sigma^2 * mu^nu`, with `1 < nu < 2`. The public `sigma`
#' parameter is therefore the square root of the usual Tweedie dispersion
#' `phi`. Ordinary unlabelled random intercepts and independent numeric slopes
#' such as `(1 | id)` and `(0 + x | id)` may enter `mu`. Correlated or labelled
#' `mu` slopes, `sigma` or `nu` random effects, predictor-dependent `nu`,
#' bivariate Tweedie models, structured effects, zero-inflation aliases, and
#' hurdle aliases remain unsupported.
#'
#' A power `nu` near 2 makes the likelihood slow, and the fit often returns
#' `convergence_status()` `"degenerate"`. In a stress grid, powers near 2 took
#' about 20 to 90 seconds per fit. Keep the power `nu` nearer 1.5. When the
#' response has no exact zeros, fit `Gamma(link = "log")` instead.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' tweedie()
tweedie <- function() {
  structure(
    list(
      name = "tweedie",
      family = "tweedie",
      n_response = 1L,
      dpars = c("mu", "sigma", "nu"),
      links = c(mu = "log", sigma = "log", nu = "logit12")
    ),
    class = "drm_family"
  )
}

#' Beta response family
#'
#' `beta_family()` defines a one-response distribution for continuous proportions
#' strictly inside `(0, 1)`, with formulas for mean `mu` and scale `sigma`.
#' Write `family = beta_family()`. Unqualified `beta()` is [base::beta()],
#' the Euler beta function, and is not a drmTMB family.
#'
#' The implemented contract is
#' `logit(mu) = eta_mu`, `log(sigma) = eta_sigma`, and internal precision
#' `phi = 1 / sigma^2`. Larger `sigma` therefore means more variation around
#' the mean, not more precision.
#' Ordinary unlabelled random intercepts and independent numeric slopes such as
#' `(1 | id)` and `(0 + x | id)` may enter the logit-`mu` predictor; `sigma`
#' remains fixed-effect in this first slice. One complete-data unlabelled
#' correlated intercept-slope block `(1 + x | id)` in `mu` is also supported as
#' the only random or structured effect (point fit only; interval coverage has
#' not been studied), with an optional `sd(id, dpar = "mu", coef = "x") ~ w`
#' formula for either or both standard deviations; labels, more than one slope, and `engine = "julia"`
#' are refused. `REML = TRUE` is accepted for this block as an experimental
#' fit, but not together with an `sd()` formula.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' beta_family()
beta_family <- function() {
  structure(
    list(
      name = "beta",
      family = "beta",
      n_response = 1L,
      dpars = c("mu", "sigma"),
      links = c(mu = "logit", sigma = "log")
    ),
    class = "drm_family"
  )
}

#' @keywords internal
#' @describeIn beta_family Deprecated alias; use [beta_family()] instead.
#'   Not exported (it would mask [base::beta()]). Call `drmTMB:::beta()` only
#'   if an old script still needs the alias.
beta <- function() {
  lifecycle::deprecate_warn("0.7.1", "beta()", "beta_family()")
  beta_family()
}

drm_family_call_parts <- function(fun) {
  if (is.symbol(fun) && identical(fun, quote(beta))) {
    return(list(pkg = NULL, name = "beta"))
  }
  if (
    is.call(fun) &&
      length(fun) == 3L &&
      (identical(fun[[1L]], quote(`::`)) || identical(fun[[1L]], quote(`:::`)))
  ) {
    return(list(
      pkg = as.character(fun[[2L]]),
      name = as.character(fun[[3L]]),
      ns_op = as.character(fun[[1L]])
    ))
  }
  NULL
}

drm_is_bare_euler_beta_call <- function(expr) {
  if (!is.call(expr) || length(expr) != 1L) {
    return(FALSE)
  }
  info <- drm_family_call_parts(expr[[1L]])
  if (is.null(info) || !identical(info$name, "beta")) {
    return(FALSE)
  }
  if (identical(info$pkg, "drmTMB")) {
    return(FALSE)
  }
  is.null(info$pkg) || info$pkg %in% c("base", "stats")
}

drm_is_unexported_drmtmb_beta_call <- function(expr) {
  if (!is.call(expr) || length(expr) != 1L) {
    return(FALSE)
  }
  info <- drm_family_call_parts(expr[[1L]])
  !is.null(info) &&
    identical(info$name, "beta") &&
    identical(info$pkg, "drmTMB") &&
    identical(info$ns_op, "::")
}

drm_abort_base_beta_as_family <- function() {
  cli::cli_abort(
    c(
      "{.code family = beta()} is {.code base::beta()}, the Euler beta function, not a {.pkg drmTMB} family.",
      "x" = "Unqualified {.code beta()} stopped masking {.code base::beta()} in 0.7.1.",
      "i" = "Use {.code family = beta_family()} for continuous proportions in (0, 1)."
    ),
    class = "drmTMB_base_beta_family_error"
  )
}

#' @keywords internal
drm_foreign_stats_family_constructors <- function() {
  c(
    nbinom2 = "nbinom2",
    truncated_nbinom2 = "truncated_nbinom2",
    tweedie = "tweedie",
    beta = "beta_family",
    lognormal = "lognormal"
  )
}

#' @keywords internal
drm_stats_family_source_package <- function(family) {
  fns <- list(family$variance, family$dev.resids)
  for (fn in fns) {
    if (!is.function(fn) || is.null(environment(fn))) {
      next
    }
    # `topenv()` stops at the defining namespace or the global environment, so
    # a user-built family is never attributed to an attached package.
    top <- topenv(environment(fn))
    if (isNamespace(top)) {
      nm <- unname(getNamespaceName(top))
      if (!nm %in% c("base", "stats")) {
        return(nm)
      }
    }
  }
  NULL
}

#' @keywords internal
drm_maybe_abort_foreign_stats_family <- function(family) {
  if (!inherits(family, "family") || inherits(family, "drm_family")) {
    return(invisible(NULL))
  }
  fname <- family$family
  if (!is.character(fname) || length(fname) != 1L || is.na(fname)) {
    return(invisible(NULL))
  }
  constructors <- drm_foreign_stats_family_constructors()
  if (!fname %in% names(constructors)) {
    return(invisible(NULL))
  }
  drm_fun <- constructors[[fname]]
  src <- drm_stats_family_source_package(family)
  received <- if (!is.null(src)) {
    cli::format_inline("{.fn {src}::{drm_fun}}")
  } else {
    cli::format_inline(
      "a stats {.code family} object with {.code family = \"{fname}\"}"
    )
  }
  cli::cli_abort(c(
    "Received {received}, which is not a {.pkg drmTMB} family.",
    "x" = "{.pkg drmTMB} requires its own {.code drm_family} constructors, not stats {.code family} objects from other packages.",
    "i" = "Use {.code drmTMB::{drm_fun}()} instead."
  ))
}

drm_foreign_near_name_constructor <- function(name) {
  if (!is.character(name) || length(name) != 1L || is.na(name)) {
    return(NULL)
  }
  key <- gsub("[^a-z0-9]", "", tolower(name))
  switch(
    key,
    betabinomial = "beta_binomial",
    skewnormal = "skew_normal",
    NULL
  )
}

drm_maybe_abort_foreign_near_name_family <- function(family) {
  if (!inherits(family, "family") || inherits(family, "drm_family")) {
    return(invisible(NULL))
  }
  hint <- drm_foreign_near_name_constructor(family$family)
  if (is.null(hint)) {
    return(invisible(NULL))
  }
  cli::cli_abort(
    c(
      "Family {.val {family$family}} is not a {.pkg drmTMB} family.",
      "i" = "Use {.code drmTMB::{hint}()}."
    ),
    class = "drmTMB_foreign_near_name_family"
  )
}

#' Foreign zero-inflated, hurdle, and truncated families
#'
#' `drmTMB()` and [impute_model()] refuse stats `family` objects from other
#' packages that encode zero inflation, a hurdle, or truncation in the family
#' itself. The usual example is `glmmTMB::ziGamma()`, whose `family` component
#' is `"Gamma"`: without this check, that object would be fitted as a plain
#' `Gamma(link = "log")` model and the zero inflation would be dropped without
#' a message.
#'
#' Zero-inflated counts use a supported count family plus a `zi ~ ...`
#' formula. Hurdle counts use [truncated_nbinom2()] plus `hu ~ ...`. There
#' is no zero-inflated or hurdle Gamma family; for a plain Gamma mean-CV
#' model use `Gamma(link = "log")`.
#'
#' The error has class `drmTMB_foreign_inflation_family`.
#'
#' @name foreign-inflation-families
#' @seealso [truncated_nbinom2()], [nbinom2()]
NULL

# glmmTMB::ziGamma() keeps `family = "Gamma"`; only its `initialize` expression
# names `ziformula`. glmmTMB::beta_family() and glmmTMB::lognormal() name it too
# without being zero-inflated, so callers must also check the family name.
#' @keywords internal
drm_initialize_references_ziformula <- function(family) {
  "ziformula" %in% all.names(family$initialize)
}

#' @keywords internal
drm_foreign_zi_family_name <- function(fname) {
  # Match DRModels.jl's _bridge_mixture_family_hint for long count names.
  # Other response types should not receive the count-specific zi advice.
  grepl("^zi([A-Z_])", fname) ||
    grepl("^zi(pois|nb|bin|gamma)", fname, ignore.case = TRUE) ||
    tolower(trimws(fname)) %in% c(
      "zero_inflated_poisson", "zero_inflated_nbinom2",
      "zero_inflated_negbinomial2", "zero_inflated_negative_binomial_2"
    )
}

# Refuse a stats `family` object that carries zero inflation, a hurdle or
# truncation, alone or inside a two-family list (#1716). Names that have a
# drmTMB constructor, such as "truncated_nbinom2", pass through here and get
# their hint from drm_maybe_abort_foreign_stats_family().
#' @keywords internal
drm_maybe_abort_foreign_inflation_family <- function(family) {
  composed <- drm_composed_families(family)
  if (!is.null(composed)) {
    lapply(composed, drm_maybe_abort_foreign_inflation_family)
    return(invisible(NULL))
  }
  if (!is_r_family_object(family) || inherits(family, "drm_family")) {
    return(invisible(NULL))
  }
  fname <- family$family
  if (is.na(fname)) {
    return(invisible(NULL))
  }
  zi_gamma <- identical(fname, "Gamma") &&
    drm_initialize_references_ziformula(family)
  zero_inflated <- drm_foreign_zi_family_name(fname)
  hurdle <- grepl("^hurdle", fname, ignore.case = TRUE)
  truncated <- grepl("^truncated_", fname) &&
    !fname %in% names(drm_foreign_stats_family_constructors())
  if (!zi_gamma && !zero_inflated && !hurdle && !truncated) {
    return(invisible(NULL))
  }
  received <- if (zi_gamma) {
    cli::format_inline(
      "a zero-inflated Gamma {.code family} object, such as {.code glmmTMB::ziGamma()}"
    )
  } else {
    cli::format_inline(
      "a stats {.code family} object with {.code family = \"{fname}\"}"
    )
  }
  hints <- if (zi_gamma || grepl("gamma", fname, ignore.case = TRUE)) {
    c(
      "i" = "{.pkg drmTMB} has no zero-inflated or hurdle Gamma family.",
      "i" = "Use {.code Gamma(link = \"log\")} for a plain Gamma model without zero inflation."
    )
  } else if (zero_inflated) {
    c("i" = "For zero-inflated counts use {.code poisson(link = \"log\")} or {.fn nbinom2} plus a {.code zi ~ ...} formula.")
  } else {
    c("i" = "For zero-truncated counts use {.fn truncated_poisson} or {.fn truncated_nbinom2}; for hurdle counts add a {.code hu ~ ...} formula to it.")
  }
  cli::cli_abort(
    c(
      "Received {received}, which is not supported in {.pkg drmTMB}.",
      "x" = "{.pkg drmTMB} does not accept zero inflation, a hurdle or truncation built into another package's {.code family} object.",
      hints
    ),
    class = "drmTMB_foreign_inflation_family"
  )
}

drm_eval_family_arg <- function(expr, env) {
  if (drm_is_bare_euler_beta_call(expr)) {
    drm_abort_base_beta_as_family()
  }
  if (drm_is_unexported_drmtmb_beta_call(expr)) {
    cli::cli_abort(
      c(
        "{.code drmTMB::beta()} is not an exported object.",
        "x" = "The 0.7.1 rename left the old constructor unexported so it would not mask {.code base::beta()}.",
        "i" = "Use {.code family = beta_family()}."
      ),
      class = "drmTMB_base_beta_family_error"
    )
  }
  family <- eval(expr, envir = env)
  if (is.function(family) && identical(family, base::beta)) {
    drm_abort_base_beta_as_family()
  }
  drm_maybe_abort_foreign_inflation_family(family)
  family
}

#' Zero-one beta response family
#'
#' `zero_one_beta()` defines a one-response distribution for continuous
#' proportions on `[0, 1]` when exact zeroes or ones are structural outcomes
#' rather than binomial denominator outcomes.
#'
#' The implemented fixed-effect contract is `logit(mu) = eta_mu`,
#' `log(sigma) = eta_sigma`, `logit(zoi) = eta_zoi`, and
#' `logit(coi) = eta_coi`. Here `zoi` is the probability that an observation
#' is exactly 0 or 1, and `coi` is the conditional probability of an exact 1
#' given that the observation is on the boundary. Interior observations follow
#' the same beta mean-scale contract as [beta_family()], with internal precision
#' `phi = 1 / sigma^2`.
#'
#' `fitted()` returns the unconditional response mean
#' `(1 - zoi) * mu + zoi * coi`. Ordinary unlabelled random intercepts and
#' independent numeric slopes such as `(1 | id)` and `(0 + x | id)` may enter
#' `mu`. One complete-data unlabelled correlated intercept-slope block
#' `(1 + x | id)` in `mu` is also supported as the only random or structured
#' effect (point fit only; interval coverage has not been studied), with an
#' optional `sd(id, dpar = "mu", coef = "x") ~ w` formula for either or both
#' standard deviations; labels, more than one slope, and `engine = "julia"`
#' are refused. `REML = TRUE` is accepted for this block as an experimental
#' fit, but not together with an `sd()` formula. Point-estimate-only support additionally includes one ordinary
#' intercept-only random effect in `sigma`, `zoi`, or `coi`, separately, plus
#' one ordinary slope-only effect in any one of those parameters when the fixed
#' and random terms use the same raw symbol. Examples are
#' `zoi ~ x + (0 + x | id)` and `coi ~ x + (0 + x | id)`. The exact `coi`
#' admissions are that slope form and `coi ~ 1 + (1 | id)`, both with fixed
#' `sigma ~ 1` and `zoi ~ 1`. All of these routes have point-estimate
#' recovery evidence only. The two `sigma` routes now admit direct profiling, so
#' `confint(method = "profile")` reaches their SD target; that makes an
#' interval computable, not calibrated, and no interval, coverage, or broader
#' recovery claim is established for them. For the `zoi` and `coi` routes,
#' direct profiling, intervals, coverage, and broader recovery claims remain
#' unavailable. In the retained `coi` recovery rung (`M = 64`, 50 observations
#' per group), population-level point recovery remained stable when a few groups
#' had fewer than two observed zeroes or ones, but those groups can have weakly
#' identified conditional modes; inspect the within-group atom counts before
#' interpreting individual modes. Other correlated or labelled effects,
#' intercept-plus-slope atom effects, transformed or mismatched `zoi` or `coi`
#' slope symbols, structured atom effects,
#' other covariance blocks, and denominator syntax remain unsupported. One further
#' point-fit-only structured route is
#' available: an unlabelled q1 `phylo(1 | group, tree = tree)` intercept in
#' `mu`. It does not license other providers, slopes, labels, covariance,
#' q2-plus structured effects, profiling, intervals, coverage, or inference
#' claims.
#'
#' Estimating `coi` needs both kinds of boundary value. If the response has
#' exact zeroes but no exact ones (or exact ones but no exact zeroes), the
#' `coi` likelihood is maximised at its boundary: the `coi` coefficient runs
#' towards minus (or plus) infinity with a huge standard error, [check_drm()]
#' reports the fit as `degenerate`, and [is_converged()] returns `FALSE`.
#' `coi` cannot be dropped, because an omitted `coi` formula means `coi ~ 1`.
#' The likelihood factorises into the interior beta part, the boundary
#' probability `zoi`, and `coi`, so for such data fit the same model as two
#' parts instead: `beta_family()` for the values strictly inside `(0, 1)` and
#' `binomial()` for the indicator of an exact boundary value. The two parts
#' give the same `mu`, `sigma`, and `zoi` estimates without the unidentified
#' parameter. drmTMB has no ordered-beta family.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' zero_one_beta()
zero_one_beta <- function() {
  structure(
    list(
      name = "zero_one_beta",
      family = "zero_one_beta",
      n_response = 1L,
      dpars = c("mu", "sigma", "zoi", "coi"),
      links = c(mu = "logit", sigma = "log", zoi = "logit", coi = "logit")
    ),
    class = "drm_family"
  )
}

#' Beta-binomial response family
#'
#' `beta_binomial()` defines a one-response denominator-aware distribution for
#' successes out of known trials. Use it with two-column count responses such as
#' `bf(cbind(successes, failures) ~ x, sigma ~ z)`, where
#' `trials_i = successes_i + failures_i`.
#'
#' The implemented contract is `logit(mu) = eta_mu`,
#' with optional ordinary unlabelled `mu` random intercepts,
#' `log(sigma) = eta_sigma`, and internal beta precision
#' `phi = 1 / sigma^2`. Conditional on a latent success probability
#' `p_i ~ Beta(mu_i * phi_i, (1 - mu_i) * phi_i)`, the observed successes
#' follow `Binomial(trials_i, p_i)`. Larger `sigma` means more extra-binomial
#' variation around the mean probability.
#'
#' Mixed-model support includes ordinary `mu` random intercepts and
#' independent numeric slopes such as
#' `bf(cbind(successes, failures) ~ x + (1 | id) + (0 + x | id),
#' sigma ~ z)`. One unlabelled q1 `phylo(1 | species, tree = tree)`,
#' `relmat(1 | id, K = K)` or `animal(1 | id, A = A)` intercept is also admitted
#' on `mu`. `phylo()` can be combined with the ordinary terms above; `relmat()`
#' can be combined with one ordinary random intercept when no response is
#' missing; `animal()` cannot be combined with ordinary terms. No SD formula is
#' fitted in a model with `phylo()` or `relmat()`. When `mu` has fixed effects
#' only, `sigma` can have one ordinary random intercept or independent numeric
#' slope. One complete-data unlabelled correlated intercept-slope block
#' `(1 + x | id)` in `mu` is also supported as the only random or structured
#' effect (point fit only; interval coverage has not been studied), with an
#' optional `sd(id, dpar = "mu", coef = "x") ~ w` formula for either or both
#' standard deviations; labels, more than one slope, and `engine = "julia"`
#' are refused. `REML = TRUE` is accepted for this block as an experimental
#' fit, but not together with an `sd()` formula. Other correlated slopes, labelled covariance
#' blocks, `zoi`/`coi`, `meta_V(V = V)`, spatial terms, structured slopes,
#' bivariate beta-binomial models, and a `successes/trials` response alias are
#' not implemented.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' beta_binomial()
beta_binomial <- function() {
  structure(
    list(
      name = "beta_binomial",
      family = "beta_binomial",
      n_response = 1L,
      dpars = c("mu", "sigma"),
      links = c(mu = "logit", sigma = "log")
    ),
    class = "drm_family"
  )
}

#' Cumulative logit ordinal response family
#'
#' `cumulative_logit()` defines a one-response ordinal model for ordered
#' categories, with a location formula `mu ~ ...`, ordered cutpoints, and an
#' optional discrimination (scale) formula `disc ~ ...`. The location
#' intercept is dropped internally, as in standard cumulative-link models,
#' because a free location intercept and free cutpoints are not jointly
#' identifiable. At least two ordered categories are needed; with exactly two
#' the model is the binary logit with one cutpoint, so [binomial()] is the
#' more direct choice for a plain binary response.
#'
#' The implemented contract is
#' `Pr(y_i <= k) = logit^-1(disc_i * (theta_k - mu_i))`, with
#' `mu_i = X_mu[i, ] beta_mu`, `log(disc_i) = Z[i, ] gamma`, and
#' `theta[1] < theta[2] < ... < theta[K - 1]`. Without a `disc` formula, or
#' with `disc ~ 1`, `disc_i = 1` and the model is the proportional-odds
#' cumulative logit model exactly. `fitted()` returns the expected
#' ordered-category score, `sum_k k * Pr(y_i = k)`. Fixed-effect
#' `cumulative_logit()` models without a `disc` predictor are admitted
#' through `engine = "julia"`; see
#' `vignette("julia-engine", package = "drmTMB")`. The Julia route refuses
#' a `disc` formula.
#'
#' @section Identifiability of `disc`:
#' The intercept of the `disc` formula is fixed at `log(disc) = 0` and dropped
#' from `Z`. The latent logistic variable behind a cumulative-link model has
#' no natural unit: multiplying every cutpoint, every location coefficient,
#' and the latent scale `1 / disc` by the same positive constant leaves every
#' category probability unchanged. Fixing the reference discrimination at 1
#' removes that one degree of freedom, so each `disc` coefficient is a
#' log-ratio of discrimination relative to the reference row (`z = 0`, or the
#' first level of a factor). A `disc` coefficient of `0.4` means the
#' categories are `exp(0.4) = 1.49` times more sharply separated per unit of
#' `z`; equivalently, the latent residual scale returned by `sigma()` is
#' `1 / disc`. This is the same constraint as the `scale` formula of
#' `ordinal::clm()`, whose scale coefficients equal `-gamma`. The `disc`
#' formula cannot remove its intercept (`disc ~ 0 + z`) and does not yet
#' accept random effects, structured terms, or offsets.
#'
#' The response may be an ordered factor or an integer-coded category. Integer
#' codes are used at face value in increasing numeric order; `drmTMB` cannot
#' infer whether those numbers represent the scientific ordering the analyst
#' intended. Use an ordered factor when labels carry the biological ordering.
#'
#' @section Twin note (minimum category count):
#' `drmTMB` accepts two or more ordered categories (\eqn{K \ge 2}), as the
#' Julia twin DRModels.jl does (#1714). With two categories the model is the
#' binary logit with one cutpoint, and a `disc` formula with predictors is
#' refused: the single logit is `disc * (theta - mu)`, so the `disc` and `mu`
#' coefficients are not separately identified. [stats::binomial()] is the
#' more direct choice for a plain binary response.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' cumulative_logit()
#'
#' set.seed(1)
#' dat <- data.frame(x = rnorm(300), z = rnorm(300))
#' latent <- 0.8 * dat$x + rlogis(300) / exp(0.4 * dat$z)
#' dat$score <- cut(latent, c(-Inf, -1, 0, 1, Inf), ordered_result = TRUE)
#' fit <- drmTMB(
#'   bf(score ~ x, disc ~ z),
#'   family = cumulative_logit(),
#'   data = dat
#' )
#' coef(fit, "disc")
cumulative_logit <- function() {
  structure(
    list(
      name = "cumulative_logit",
      family = "cumulative_logit",
      n_response = 1L,
      dpars = c("mu", "disc"),
      links = c(mu = "identity", disc = "log")
    ),
    class = "drm_family"
  )
}

#' Negative binomial 2 response family
#'
#' `nbinom2()` defines a one-response count distribution with formulas for the
#' mean `mu` and overdispersion scale `sigma`.
#'
#' The implemented contract is
#' `log(mu) = eta_mu`, `log(sigma) = eta_sigma`, and
#' `Var(y) = mu + sigma^2 * mu^2`. Thus larger `sigma` means greater
#' extra-Poisson variation. Internally this is equivalent to the usual NB2
#' size parameter `size = 1 / sigma^2`. Ordinary non-zero-inflated NB2 models
#' also support one complete-data unlabelled `(1 + x | id)` ML-Laplace
#' correlated intercept-slope block on the log-mean. Only point-estimate recovery
#' has been checked for this block; do not treat its intervals as
#' coverage-validated. Random intercepts on the log-`sigma` predictor are supported,
#' such as `bf(count ~ x, sigma ~ z + (1 | id))`. Structured `sigma` effects
#' (`phylo`/`spatial`/`animal`/`relmat`) also fit as a point-recovery route
#' (trust the point estimate, not the interval; not yet coverage-verified).
#' NB2 `sigma` random slopes are not supported. Zero-inflated NB2 supports only
#' the point-fit-only IID control `bf(count ~ fixed_effects, sigma ~ 1 +
#' (1 | group), zi ~ 1)` under ML with complete responses; zero-inflated
#' sigma predictors, slopes, labels, and other random-effect combinations
#' remain unsupported.
#'
#' NB2 models overdispersion only: `sigma` is positive, so the variance
#' cannot fall below the Poisson limit `Var(y) = mu`. Counts that are
#' underdispersed (variance smaller than the mean) push `sigma` to that
#' boundary (limit) rather than to a sub-Poisson variance. A fixed-effect fit
#' that reaches it (`log(sigma)` at or below -8 and negligible excess
#' variance, for all rows or for the rows of one `sigma` group) reports
#' [convergence_status()] `"boundary"`; a fit that stops short of -8, or has
#' random effects on `sigma`, can still read `"degenerate"`. drmTMB has no
#' underdispersed count family. For such
#' data use `glmmTMB::compois()` (Conway-Maxwell-Poisson) or
#' `glmmTMB::genpois()` (generalised Poisson).
#'
#' @return A `drm_family` object.
#' @seealso [foreign-inflation-families]
#' @export
#'
#' @examples
#' nbinom2()
nbinom2 <- function() {
  structure(
    list(
      name = "nbinom2",
      family = "nbinom2",
      n_response = 1L,
      dpars = c("mu", "sigma"),
      links = c(mu = "log", sigma = "log")
    ),
    class = "drm_family"
  )
}

#' Zero-truncated Poisson response family
#'
#' `truncated_poisson()` defines a one-response positive-count distribution:
#' the Poisson distribution conditional on `y > 0`, with a formula for the
#' untruncated Poisson mean `mu`.
#'
#' Adding `hu ~ predictors` to the model formula fits the corresponding hurdle
#' Poisson model: `hu` is the probability of a hurdle zero, and nonzero counts
#' are drawn from the zero-truncated Poisson component. This is the Poisson
#' analogue of the hurdle NB2 route (`truncated_nbinom2()` plus `hu`). Without
#' `hu`, the response must be strictly positive. The zero-inflated Poisson
#' model is a different model, fitted with [poisson()] and a `zi` formula.
#'
#' The implemented contract is `log(mu) = eta_mu` and, when `hu` is present,
#' `logit(hu) = eta_hu`. The positive-count log-density is
#' `y * log(mu) - mu - lgamma(y + 1) - log(1 - exp(-mu))`. The response mean is
#' `(1 - hu) * mu / (1 - exp(-mu))`, which is what [fitted()] returns;
#' `predict(dpar = "mu", type = "response")` returns the untruncated component
#' mean `mu`, as for the other hurdle and zero-inflated count routes. The
#' Poisson family has no `sigma`; use [truncated_nbinom2()] for overdispersed
#' positive or hurdle counts.
#'
#' This first slice is fixed-effect only: random effects, structured effects,
#' offsets, missing-response masking, and `mi()` predictors are not
#' implemented and are refused with a message.
#'
#' @return A `drm_family` object.
#' @export
#'
#' @examples
#' truncated_poisson()
truncated_poisson <- function() {
  structure(
    list(
      name = "truncated_poisson",
      family = "truncated_poisson",
      n_response = 1L,
      dpars = "mu",
      links = c(mu = "log")
    ),
    class = "drm_family"
  )
}

#' Zero-truncated negative binomial 2 response family
#'
#' `truncated_nbinom2()` defines a one-response positive-count distribution
#' with formulas for the untruncated NB2 mean `mu` and overdispersion scale
#' `sigma`.
#'
#' Adding `hu ~ predictors` to the model formula fits the corresponding hurdle
#' NB2 model: `hu` is the probability of a hurdle zero, and nonzero counts are
#' drawn from the zero-truncated NB2 component.
#'
#' The implemented contract is
#' `log(mu) = eta_mu`, `log(sigma) = eta_sigma`, and the count response is
#' distributed as NB2 conditional on being greater than zero. The untruncated
#' NB2 variance is `Var(y) = mu + sigma^2 * mu^2`, with internal
#' `size = 1 / sigma^2`.
#'
#' Ordinary zero-truncated NB2 models support unlabelled random intercepts and
#' independent numeric slopes in the log-mean predictor, such as
#' `bf(count ~ x + (1 | id) + (0 + x | id), sigma ~ z)`. Hurdle NB2 random
#' effects, correlated zero-truncated slopes, structured effects, and
#' overdispersion-side random effects are not supported.
#'
#' @return A `drm_family` object.
#' @seealso [foreign-inflation-families]
#' @export
#'
#' @examples
#' truncated_nbinom2()
truncated_nbinom2 <- function() {
  structure(
    list(
      name = "truncated_nbinom2",
      family = "truncated_nbinom2",
      n_response = 1L,
      dpars = c("mu", "sigma"),
      links = c(mu = "log", sigma = "log")
    ),
    class = "drm_family"
  )
}
