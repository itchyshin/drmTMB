#' Check convergence and diagnostic flags for a drmTMB fit
#'
#' `check_drm()` runs a compact set of model-fit diagnostics. It is intended as
#' a first-pass guardrail before interpreting distributional models, especially
#' fits with random effects, known sampling covariance, phylogenetic location
#' effects, or bivariate residual correlation `rho12`.
#'
#' The current checks cover the four-valued `convergence_status`
#' (`ok` for `"converged"`; `warning` for `"not_converged"`, `"boundary"` and
#' `"degenerate"`), optimizer convergence, finite objective values,
#' optimizer evaluation counts, fixed-parameter gradients including the largest
#' gradient component label, whether
#' [TMB::sdreport()] was computed, skipped, or failed, Hessian status from
#' [TMB::sdreport()], the fixed-effect Hessian's minimum eigenvalue and
#' condition number at the optimum (`hessian_conditioning`; a comparable, but
#' not numerically identical, read of the same object underlying `pdHess`).
#' `hessian_conditioning` is computed from
#' [TMB::sdreport()]'s already-materialized fixed-effect covariance
#' (`sdr$cov.fixed`; the condition number uses its correlation form, so it does
#' not depend on parameter units, except for MSPL fits, which use the raw outer
#' Hessian), never by evaluating the TMB C++ object directly, so it
#' is available for random-effect and REML fits (where the underlying
#' Hessian is Laplace-marginalized) and for a fit restored via `saveRDS()`/
#' `readRDS()`, and reports a `note` with a stated reason, not a bare `NA`,
#' only when `sdr$cov.fixed` itself is absent or incomplete (for example
#' `drm_control(se = FALSE)`, or a failed `sdreport()`), finite fixed-effect standard errors, standard errors that
#' are finite but inflated relative to the others despite a positive-definite
#' Hessian (a weakly identified, near-flat direction such as a boundary
#' correlation; for this check a slope is read as the change in the linear
#' predictor per standard deviation of its design column, or across the range
#' of a column with two or three distinct values, and an intercept as the
#' linear predictor at the column means, so the result does not depend on
#' the origin or the units of a predictor that enters as a single column;
#' each column is taken on its own, so an interaction or a polynomial of an
#' uncentred predictor, for example `y ~ year * f` or
#' `y ~ year + I(year^2)` with a raw calendar year, is nearly collinear
#' as it stands and can still be reported, and centring the predictor is the
#' remedy; when no standard error is below 50 on that scale, all are reported
#' as inflated), whether a finite binomial,
#' Poisson, or NB2 MLE exists
#' (screened on the fixed-effect design, including for fits with ordinary
#' random effects) and whether a continuous location-scale likelihood is unbounded
#' (`mle_existence`; a `"note"` with value `"inconclusive"`
#' when the separation check stops before it can decide), dropped rows,
#' positive scale parameters, random-effect standard deviations near the lower
#' boundary, bivariate residual-correlation `rho12` values near the boundary,
#' Student-t `nu` boundary behaviour, skew-normal `nu` finite-value and
#' near-Gaussian checks (see [skew_normal()]),
#' a flag-only note when at least two quantile residuals and more than 1% lie
#' beyond |3|
#' (`residual_outliers`, a sign of a damaged response such as a sentinel code;
#' it changes no estimate and never flips `attr(x, "ok")`),
#' known sampling covariance summaries,
#' dense known-covariance storage scale, dense fixed-effect design size and
#' density, random-effect replication, and random-slope design variation. If a
#' univariate Gaussian fit includes one or more matched labelled
#' `mu`/`sigma` random-intercept covariance blocks, `check_drm()` also reports
#' group replication and whether either component is tiny relative to its
#' interpretation scale for each independent block. If a bivariate Gaussian fit
#' includes one or more matched same-response labelled `mu`/`sigma`
#' random-intercept covariance blocks, `check_drm()` reports one row per block.
#' If a bivariate Gaussian fit includes a matched
#' labelled `mu1`/`mu2` random-intercept covariance block, `check_drm()` reports
#' group replication and whether either group-level SD is tiny relative to the
#' matching residual scale. For a matched labelled `sigma1`/`sigma2` block, it
#' reports group replication and whether either log-`sigma` random-effect SD is
#' tiny. If a bivariate Gaussian fit includes an ordinary all-four q=4
#' `mu1`/`mu2`/`sigma1`/`sigma2` block, it reports group replication, location
#' SDs relative to residual scales, log-`sigma` SDs, and whether any latent
#' correlation is near the boundary. If a bivariate Gaussian fit includes
#' matching `mu1`/`mu2` phylogenetic location effects, `check_drm()` also reports
#' whether the fitted phylogenetic mean-mean correlation is near the boundary,
#' whether either phylogenetic SD is tiny relative to the matching residual
#' scale, and whether an ordinary group-level covariance block uses the same
#' grouping factor. Matching bivariate coordinate-spatial q=2, `animal()`, and
#' `relmat()` q=2 location effects receive the corresponding structured
#' replication, SD-ratio, and boundary-correlation diagnostics. If a bivariate
#' Gaussian fit includes a
#' phylogenetic, coordinate-spatial, animal-model, or `relmat()` q=4
#' `mu1`/`mu2`/`sigma1`/`sigma2` block, it reports level replication, location
#' SDs relative to residual scales, log-`sigma` SDs, and whether any latent
#' structured correlation is near the boundary. If a univariate
#' Gaussian fit includes `phylo(1 | species, tree = tree)` or
#' `phylo(1 + x | species, tree = tree)` in `mu`, it reports species
#' replication, the fitted phylogenetic SDs, and whether the smallest
#' phylogenetic SD is tiny relative to the residual scale. If a univariate
#' Gaussian fit includes `spatial(1 | site, coords = coords)` or
#' `spatial(1 + x | site, coords = coords)` in `mu`, it reports site
#' replication, fitted coordinate range, the spatial SDs, and whether the
#' smallest spatial SD is tiny relative to the residual scale. An SD of a
#' phylogenetic, coordinate-spatial, animal-model, or `relmat()` field on
#' `sigma` is on the log-`sigma` scale: it is not compared with the residual
#' scale, and the row is a `note` when it is below 0.05. The same holds for a
#' direct-SD surface such as
#' `sd(g, level = "phylogenetic", dpar = "sigma") ~ w`, where the row reports
#' the range of the per-group SDs and is a `note` when any of them is below
#' 0.05. An SD of such a field on `zoi`, `coi`, `hu` or another distributional
#' parameter other than `mu` is on that parameter's link scale and gets the same
#' 0.05 `note`. A structured row with more than one direct-SD surface (an
#' intercept and a slope, or `mu1` and `mu2`) pools their SDs: it reports the
#' number of groups, `n_surface`, and a `pooled_` range and median. In a
#' bivariate fit with a surface for only one of `mu1` and `mu2`, the row also
#' pools the other response's scalar SD, counted in `n_scalar_sd`. If a Gaussian
#' fit includes `sd_phylo(species) ~ x_species`,
#' `sd_phylo1(species) ~ x_species`, or
#' `sd_phylo2(species) ~ x_species`, it reports species replication and the
#' fitted direct-SD surface range. When that phylogenetic SD depends on
#' covariates (for example `sd(species, level = "phylogenetic") ~ x_species`),
#' the `phylo_sd_shared_shift` row reports `z_shared`, the size of any common
#' shift in the fitted phylogenetic effects in prior-SD units. Such a shift
#' adds shift x SD to every mean, a curved function of the SD covariates, so it
#' can stand in for curvature missing from the location formula and give the
#' likelihood more than one optimum. The row is a `note` when
#' `abs(z_shared) >= 2` and a `warning` when `abs(z_shared) >= 3`; then check
#' the mean for missing curvature, refit from other starting values, and
#' interpret location coefficients with care. If a univariate Gaussian fit used
#' `drm_control(aggregate_gaussian = TRUE)`, it reports original rows,
#' aggregation cells, compression ratio, and largest cell size. If a fit was
#' stored with
#' `drm_control(keep_tmb_object = FALSE)`, the
#' fixed-gradient check is reported as a note because the TMB
#' automatic-differentiation object is not available. If a fit used
#' `drm_control(se = FALSE)`, the `sdreport_status`, Hessian, and
#' finite-standard-error checks are reported as notes. If `sdreport()` was
#' requested but failed, those rows are warnings. For Gaussian temporal fits,
#' `temporal_mean_wald` separately records whether mean-coefficient Wald
#' inference is available for this fit, unavailable because its full observed
#' Hessian is not usable, or intentionally deferred for OU. The separate
#' `temporal_mean_profile` row records whether fixed-effect profile intervals
#' can be computed and whether the fitted Hessian makes their nuisance
#' parameters locally irregular. `temporal_boundary` warns when residual
#' `sigma` collapses below 1e-3 of the response SD, an OU decay leaves
#' correlation at about 1 or 0 at every observed lag, or AR1 persistence
#' exceeds 0.999 in absolute value; such fits report
#' `convergence_status() == "boundary"`.
#'
#' Use `check_drm()` before interpreting coefficients, fitted values, or
#' response-scale quantities. A `note` records something to inspect, such as
#' dropped rows or a singly observed random-effect level. A `warning` means the
#' fitted model may still be useful but needs inspection before inference. An
#' `error` means at least one basic diagnostic failed. A Hessian or
#' `sdreport()` warning is therefore an inference and identifiability signal,
#' not automatic proof that fitted point estimates are unusable. For
#' programmatic checks, the returned object has `attr(x, "ok") == TRUE` only
#' when no rows have `warning` or `error` status.
#'
#' For native `drmTMB` fits, this is a stable reader schema: the
#' `drm_check` data frame has, in order, the character columns `check`,
#' `status`, `value`, and `message`. `status` is one of `"ok"`, `"note"`,
#' `"warning"`, or `"error"`. Its `"ok"` attribute is `TRUE` exactly when
#' no row has status `"warning"` or `"error"`.
#'
#' @section Fits from `engine = "julia"`:
#'
#' A fit produced by the DRM.jl bridge (`engine = "julia"`, class
#' `drmTMB_julia`) dispatches through this same generic and returns the same
#' four-column `drm_check` schema, but it reports a deliberately **different
#' and much shorter** set of rows. Almost every check listed above reads a
#' `TMB` object or a [TMB::sdreport()] that a bridge fit does not have, so a
#' clean `engine = "julia"` table is a narrower claim than a clean
#' `engine = "tmb"` table on the same model. The rows are:
#'
#' \describe{
#'   \item{`engine_route`}{Always a `note`. Names the engine, the DRM.jl
#'     route, and the estimator (`"engine=julia; route=<route>;
#'     estimator=<ML|REML>"`), and its message lists the native
#'     `engine = "tmb"` checks that did not run. Being a `note`, it never
#'     flips `attr(x, "ok")`: reporting which machinery ran is not itself a
#'     fault.}
#'   \item{`optimizer_convergence`}{Whether DRM.jl reported convergence. This
#'     is DRM.jl's own convergence flag, not `nlminb()`'s `convergence` code,
#'     and the two are not claimed to agree.}
#'   \item{`fixed_gradient`}{Route-aware. Only some DRM.jl routes store a
#'     gradient callback, and the bridge omits the gradient entirely rather
#'     than sending a fabricated one on a route without it; on such a route
#'     this row is a `note` naming the route, stationarity is **not** scored,
#'     and `attr(x, "ok")` does not reflect it. When a gradient is present the
#'     row reports `max|gradient|` and the largest component. In both cases the
#'     value string carries `source=`, naming which producer made the number in
#'     DRM.jl's own `grad_source` vocabulary (`"locscale"`, `"stored"`,
#'     `"forward"`, `"finite"`, `"none"`, `"unavailable"`) so that an exact
#'     analytic gradient, an automatic-differentiation gradient, and a finite
#'     difference accurate only to roughly `1e-6` relative do not print
#'     identically. The current bridge payload has exactly one gradient
#'     producer, the fit's own stored callback, so a gradient that crossed the
#'     bridge is reported as `source=stored`. When no gradient crossed, the
#'     bridge does not report which of the remaining five cases applies, so the
#'     row records `source=unknown` -- deliberately not one of DRM.jl's six
#'     values -- and points you at DRM.jl's own `check_drm(fit)` in Julia,
#'     whose `grad_source` field tells them apart. This is not TMB's
#'     `sdreport()` gradient and the two engines are not claimed to agree
#'     numerically. A source outside that vocabulary, or one that contradicts
#'     the payload (a producer named when no gradient crossed, or `"none"` /
#'     `"unavailable"` alongside one that did), aborts rather than being
#'     printed.}
#'   \item{`bridge_covariance`}{The DRM.jl analogue of `sdreport_status`:
#'     whether the fixed-effect covariance the bridge marshalled back is
#'     complete (`ok`), partial (some distributional parameters finite, others
#'     not, which some structured routes produce by design), or unavailable.
#'     [TMB::sdreport()] is not run for a bridge fit.}
#'   \item{`bridge_standard_errors`}{The DRM.jl analogue of
#'     `standard_errors_finite`: whether every fixed-effect standard error
#'     implied by that covariance is a finite real number. A complete
#'     covariance can still carry a negative variance on the diagonal, which
#'     `bridge_covariance` cannot see.}
#' }
#'
#' The `gradient_tolerance` argument applies as it does for a native fit; the
#' `rho_boundary` and `sd_boundary` arguments do not, because the
#' corresponding rows are not computed for a bridge fit.
#'
#' @param object A `drmTMB` fit.
#' @param gradient_tolerance Maximum absolute fixed-parameter gradient treated
#'   as acceptable. For Gaussian, Student-t (univariate or bivariate) and
#'   skew-normal fits with `sd(y)` below 0.01 or above 100 that were neither
#'   internally rescaled nor fitted with `condition_mu_fe`, a gradient above
#'   the tolerance still passes when one more Newton step would move no estimate
#'   by more than 0.001 standard errors.
#' @param rho_boundary Absolute residual or structured correlation value above
#'   which a fit receives a near-boundary warning, including residual `rho12`
#'   on bivariate families and random-effect covariance correlations (for
#'   example between `mu` and `sigma`) on univariate and bivariate fits.
#' @param sd_boundary Random-effect standard deviation below which a fit
#'   receives a warning that the variance component is near the lower
#'   boundary. For identity-link location terms the SD is compared as a
#'   fraction of the response SD, so the cut-off does not depend on the
#'   units of `y`.
#' @param ... Reserved for future diagnostic options.
#'
#' @return A `drm_check` data frame. Its stable native reader columns are, in
#'   order, `check`, `status`, `value`, and `message`, all character. `status`
#'   uses only `"ok"`, `"note"`, `"warning"`, and `"error"`; its `"ok"`
#'   attribute is `TRUE` exactly when no row has status `"warning"` or
#'   `"error"`.
#' @export
#'
#' @examples
#' set.seed(1)
#' dat <- data.frame(y = rnorm(40), x = rnorm(40))
#' fit <- drmTMB(drm_formula(y ~ x, sigma ~ x), data = dat)
#' check_drm(fit)
check_drm <- function(object, ...) {
  UseMethod("check_drm")
}

#' Check whether a fit converged
#'
#' `is_converged()` is a compact programmatic flag for workflows that need a
#' yes/no answer before comparing, displaying, or post-processing a `drmTMB`
#' fit. It is `TRUE` exactly when [convergence_status()] is `"converged"`.
#' `"not_converged"`, `"boundary"` and `"degenerate"` all return `FALSE`; use
#' [convergence_status()], [convergence_info()] or [check_drm()] when the
#' status is needed. `converged()` is the same predicate under the name DRModels.jl
#' also exports. A fit can therefore report optimizer code `0` while still
#' returning `FALSE` here.
#'
#' Set `include_hessian = TRUE` when the next step needs Wald-style
#' uncertainty. In that mode, `is_converged()` also requires successful
#' [TMB::sdreport()] output with `pdHess = TRUE` on top of the default
#' [convergence_status()] requirements. A fit can therefore be `"converged"` while
#' still returning `FALSE` with `include_hessian = TRUE`; this marks an
#' inference-readiness problem, not automatic proof that point estimates are
#' unusable.
#'
#' Use [check_drm()] when you need the full diagnostic table and messages.
#'
#' @aliases is_converged.drmTMB_julia is_converged.drmTMB_julia_xfam
#' @usage is_converged(object, ...)
#' \method{is_converged}{drmTMB_julia}(object, include_hessian = FALSE, ...)
#' \method{is_converged}{drmTMB_julia_xfam}(object, include_hessian = FALSE, ...)
#' @param object A `drmTMB` fit or an existing Julia-backed fit.
#' @param include_hessian Logical; require a positive-definite
#'   [TMB::sdreport()] Hessian in addition to optimizer convergence.
#'   On Julia-backed fits, the method instead requires retained uncertainty
#'   status `ok` and a positive-definite stored covariance matrix.
#' @param ... Reserved for future convergence options.
#'
#' @return A single logical value.
#' @export
#'
#' @examples
#' set.seed(20260531)
#' dat <- data.frame(y = rnorm(30), x = rnorm(30))
#' fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
#' is_converged(fit)
#' converged(fit)
#' is_converged(fit, include_hessian = TRUE)
is_converged <- function(object, ...) {
  UseMethod("is_converged")
}

#' @rdname is_converged
#' @export
converged <- function(object, ...) {
  is_converged(object, ...)
}

#' @rdname is_converged
#' @export
is_converged.default <- function(object, ...) {
  cli::cli_abort("{.fn is_converged} is implemented for {.cls drmTMB} fits.")
}

#' @rdname is_converged
#' @export
is_converged.drmTMB <- function(object, include_hessian = FALSE, ...) {
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort(
      "{.arg ...} is reserved for future {.fn is_converged} options."
    )
  }
  if (
    !is.logical(include_hessian) ||
      length(include_hessian) != 1L ||
      is.na(include_hessian)
  ) {
    cli::cli_abort("{.arg include_hessian} must be `TRUE` or `FALSE`.")
  }

  status <- convergence_status(object)
  if (!identical(status, "converged")) {
    return(FALSE)
  }
  if (!include_hessian) {
    return(TRUE)
  }

  if (drm_is_mspl(object)) {
    return(isTRUE(object$mspl$numerical$hessian_positive_definite))
  }

  identical(drm_uncertainty_status(object), "ok") &&
    !is.null(object$sdr) &&
    isTRUE(object$sdr$pdHess)
}

#' Convergence status for a drmTMB fit
#'
#' `convergence_status()` returns a short character label for programmatic
#' workflows. A fit is `"converged"` only at an interior optimum with usable
#' standard errors. Statuses are tested in this order and the first match
#' wins; every non-converged status is a warning, never an error:
#'
#' \describe{
#'   \item{`"not_converged"`}{The optimizer did not finish, the
#'     log-likelihood is not finite, or the Newton step in SE units from the
#'     stored gradient, `max_i |(H^-1 g)_i| / SE_i`, exceeds 1e-3.}
#'   \item{`"boundary"`}{The optimizer finished but a random-effect SD is
#'     near zero, a residual correlation is near +/-1, a temporal parameter
#'     is at its limit, or the residual SD has collapsed (the Heywood case).
#'     A correlation between random effects, for example between intercepts
#'     and slopes, also gives this status when its estimate is above 0.98 or
#'     below -0.98: it is then at or close to the limit, not always exactly
#'     at +/-1. Expect this often when the data say little about the
#'     correlation (few groups, few rows per group, or low counts), even if
#'     the true correlation is weak. Expect it also when the true correlation
#'     is strong and there are about 20 groups. A correlation near the
#'     cut-off, such as 0.95, can get the label often with 60 groups too.
#'     This is tested before the Hessian, so a flat Hessian at a boundary does
#'     not read `"degenerate"`. Random-effect SDs on the response scale are compared
#'     with the response SD, so the cut-off does not depend on the units of
#'     `y`. A fixed-effect `nbinom2()` fit is also a boundary fit when
#'     `sigma`, or a `sigma` coefficient such as the one of a group, is at
#'     the Poisson limit: in the rows it describes `log(sigma)` is at or
#'     below -8 and the excess variance over Poisson, `sigma^2 * mu`, is
#'     below 1e-3, and the other rows do not determine it. A `student()` or
#'     `biv_student()` fit is a boundary fit when every fitted `nu` is above
#'     1000, the Gaussian limit, unless the fixed-effect design is aliased or
#'     the likelihood has no finite maximiser; with `nu ~ x`, a fit with only
#'     some rows above 1000 keeps its status. These two steps are not applied
#'     to `engine = "julia"` fits.}
#'   \item{`"degenerate"`}{The Hessian is singular, a standard error is
#'     non-finite or inflated, the fixed-effect design is aliased, or the
#'     likelihood has no finite maximiser (separation, Poisson / NB2 rays,
#'     unbounded location-scale). For a prior fit this also includes missing
#'     gradient or covariance information needed for the Newton-step check.
#'     One case is tested before `"boundary"`: a `gaussian()`, `student()` or
#'     `tweedie()` fit whose observed responses are all the same value (all
#'     zero, for example) and are reproduced exactly by the location model.
#'     Its likelihood has no finite maximum. This case is not applied to
#'     `engine = "julia"` fits, prior fits or fits with `meta_V()`.}
#' }
#'
#' A fit whose optimizer reported success but whose Newton step is above the
#' limit, or whose gradient is not finite or could not be evaluated, also warns
#' when it is fitted, with class `drmTMB_gradient_not_small_warning`. The warning
#' names the largest gradient component.
#'
#' At the `nbinom2()` Poisson limit the likelihood is flat in the `sigma`
#' coefficients named in `boundary_params`, so [vcov.drmTMB()],
#' [summary.drmTMB()] and Wald [confint.drmTMB()] return `NA` for them. The
#' estimates are kept. The same holds when the optimizer stopped early with
#' `sigma` already at that limit; the status is then `"not_converged"` and
#' `boundary_params` is empty.
#'
#' [is_converged()] and [converged()] are `TRUE` only for `"converged"`.
#' Boundary fits are valid estimates: summaries that compare engines or
#' recover variances should filter on the status rather than drop them.
#' [convergence_info()] returns the full set of fields, including
#' `boundary_params` (name and kind). Numeric predicates are shared with
#' DRModels.jl (`docs/design/278-twin-convergence-status.md`).
#' For prior fits, the gradient and covariance describe the penalized
#' objective. Unpenalized curvature is reported separately.
#'
#' Cross-family Julia fits (`drmTMB_julia_xfam`) are point-estimate only and
#' carry no covariance matrix, so the standard-error rules do not apply to
#' them. Their status is `"not_converged"` when the optimizer failed or the
#' log-likelihood is not finite, `"boundary"` when the latent correlation is
#' beyond +/-0.98 or DRModels.jl reports a boundary, `"degenerate"` when
#' DRModels.jl flags the likelihood geometry, and `"converged"` otherwise.
#' `"converged"` never means that standard errors or intervals exist;
#' `is_converged(include_hessian = TRUE)` stays `FALSE` for these fits.
#'
#' @param object A `drmTMB` fit.
#' @param ... Reserved for future options.
#'
#' @return One of `"converged"`, `"not_converged"`, `"boundary"`, or
#'   `"degenerate"`.
#' @export
#'
#' @examples
#' set.seed(20260916)
#' dat <- data.frame(y = rnorm(40), x = rnorm(40))
#' fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
#' convergence_status(fit)
convergence_status <- function(object, ...) {
  UseMethod("convergence_status")
}

#' @rdname convergence_status
#' @export
convergence_status.default <- function(object, ...) {
  cli::cli_abort(
    "{.fn convergence_status} is implemented for {.cls drmTMB} and {.cls drmTMB_julia} fits."
  )
}

#' @rdname convergence_status
#' @export
convergence_status.drmTMB <- function(object, ...) {
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort(
      "{.arg ...} is reserved for future {.fn convergence_status} options."
    )
  }
  drm_convergence_info(object)$convergence_status
}

# Scale-relative stationarity cut. Same value as DRModels.jl
# `_TWIN_RELATIVE_GRADIENT_TOLERANCE`. `drm_sd_prior_check_score()` rejects
# an optimiser-successful SD-prior fit when
# `drm_convergence_relative_gradient()` is above this cut.
# `convergence_status()` does not use it; that status cuts the Newton step
# in SE units at `drm_newton_step_se_tol` (1e-3).
drm_twin_relative_gradient_tolerance <- 1e-4

drm_convergence_relative_gradient <- function(gradient, par, objective) {
  if (
    !is.numeric(gradient) || length(gradient) == 0L ||
      !is.numeric(par) || length(par) != length(gradient) ||
      any(!is.finite(gradient)) || any(!is.finite(par)) ||
      length(objective) != 1L || !is.finite(objective)
  ) {
    return(Inf)
  }
  max(abs(gradient) * pmax(1, abs(par))) / max(1, abs(objective))
}

drm_convergence_status_from_parts <- function(
  optimizer_ok,
  relative_gradient,
  at_boundary,
  pd_hessian,
  gradient_tolerance = 1e-3
) {
  if (
    !isTRUE(optimizer_ok) || length(relative_gradient) != 1L ||
      !is.finite(relative_gradient) || relative_gradient > gradient_tolerance
  ) {
    return("not_converged")
  }
  if (isTRUE(at_boundary)) return("boundary")
  if (!isTRUE(pd_hessian)) return("degenerate")
  "converged"
}

drm_convergence_at_boundary <- function(object) {
  logsigma <- check_logsigma_clamp_active(object)
  logsigma_value <- if (!is.null(logsigma) &&
    identical(logsigma$check, "logsigma_clamp_active") &&
    length(logsigma$value) == 1L) {
    suppressWarnings(as.numeric(logsigma$value))
  } else {
    NA_real_
  }
  logsigma_at_boundary <- length(logsigma_value) == 1L &&
    is.finite(logsigma_value)
  rows <- list(
    check_rho12_boundary(object, drm_twin_rho12_boundary),
    check_random_effect_sd_boundary(object, drm_twin_re_sd_boundary),
    check_tweedie_eta_nu_cap(object),
    check_temporal_boundary(object)
  )
  logsigma_at_boundary || any(vapply(rows, function(row) {
    !is.null(row) && any(row$status %in% c("warning", "error"))
  }, logical(1L)))
}

drm_prior_held_parameters <- function(
  penalized_hessian,
  unpenalized_hessian,
  parameter_names,
  tolerance = 1e-8
) {
  empty <- data.frame(name = character(), kind = character())
  if (
    !is.matrix(penalized_hessian) || !is.matrix(unpenalized_hessian) ||
      nrow(penalized_hessian) == 0L ||
      !identical(dim(penalized_hessian), dim(unpenalized_hessian)) ||
      nrow(penalized_hessian) != length(parameter_names) ||
      any(!is.finite(penalized_hessian)) ||
      any(!is.finite(unpenalized_hessian))
  ) {
    return(empty)
  }
  penalty_symmetric <- (penalized_hessian + t(penalized_hessian)) / 2
  likelihood_symmetric <- (unpenalized_hessian + t(unpenalized_hessian)) / 2
  penalty_eigen <- tryCatch(
    eigen(penalty_symmetric, symmetric = TRUE),
    error = function(e) NULL
  )
  likelihood_eigen <- tryCatch(
    eigen(likelihood_symmetric, symmetric = TRUE),
    error = function(e) NULL
  )
  if (is.null(penalty_eigen) || is.null(likelihood_eigen)) return(empty)
  penalty_scale <- max(1, max(abs(penalty_eigen$values)))
  likelihood_scale <- max(1, max(abs(likelihood_eigen$values)))
  if (min(penalty_eigen$values) <= tolerance * penalty_scale) {
    return(empty)
  }
  # A genuinely indefinite data Hessian is not evidence that the prior alone
  # held a parameter. Treat only a numerically positive-semidefinite Hessian
  # with near-zero eigenvalues as prior-held.
  if (min(likelihood_eigen$values) < -tolerance * likelihood_scale) {
    return(empty)
  }
  null <- which(likelihood_eigen$values <= tolerance * likelihood_scale)
  if (length(null) == 0L) {
    return(empty)
  }
  implicated <- rowSums(likelihood_eigen$vectors[, null, drop = FALSE]^2) > tolerance
  names <- as.character(parameter_names[implicated])
  counts <- ave(seq_along(parameter_names), parameter_names, FUN = seq_along)
  names <- paste0(names, "[", counts[implicated], "]")
  kinds <- ifelse(
    grepl("^beta_mu", names), "fixed_effect",
    ifelse(grepl("^log_sd_", names), "random_effect_sd",
      ifelse(grepl("^eta_cor_", names), "random_effect_correlation",
        ifelse(grepl("^beta_sigma", names), "residual_sd_coefficient",
          ifelse(grepl("^beta_rho", names), "residual_correlation_coefficient", "other")))))
  data.frame(name = names, kind = kinds, stringsAsFactors = FALSE)
}

#' @rdname convergence_status
#' @export
convergence_status.drmTMB_julia <- function(object, ...) {
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort(
      "{.arg ...} is reserved for future {.fn convergence_status} options."
    )
  }
  bridge_status <- as.character(object$bridge[["convergence_status"]])
  if (identical(bridge_status, "not_converged")) {
    return("not_converged")
  }
  status <- drm_twin_convergence_status_from_parts(
    optimizer_ok = drm_julia_optimizer_ok(object),
    loglik = object$logLik,
    vcov = object$vcov,
    design_rank_deficient = FALSE,
    mle_nonexistent = drm_julia_bridge_degenerate(object),
    re_sd_values = unlist(object$sdpars, use.names = TRUE),
    rho12_values = tryCatch(
      as.numeric(drm_julia_rho12_values(object)),
      error = function(e) numeric()
    )
  )
  # A Julia-side "boundary" (DRModels.jl adopting the same rule) outranks
  # degenerate: boundary is tested before the Hessian steps. It also outranks
  # converged: Julia flags a residual SD at its log-SD floor, which none of the
  # parts above can see (#2067).
  if (
    identical(bridge_status, "boundary") &&
      status %in% c("converged", "degenerate")
  ) {
    return("boundary")
  }
  status
}

#' @rdname convergence_status
#' @export
convergence_status.drmTMB_julia_xfam <- function(object, ...) {
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort(
      "{.arg ...} is reserved for future {.fn convergence_status} options."
    )
  }
  # Cross-family fits are point-estimate only: the bridge returns no
  # coefficient covariance, so the twin rules (which read "no standard errors"
  # as degenerate) cannot apply. The order is the shared one: not_converged,
  # then boundary, then degenerate (here only the Julia geometry flag). The
  # status never certifies uncertainty; `is_converged(include_hessian = TRUE)`
  # stays FALSE.
  bridge_status <- as.character(object$bridge[["convergence_status"]])
  loglik <- object$logLik
  if (
    !drm_julia_optimizer_ok(object) ||
      !isTRUE(is.finite(loglik)) ||
      isTRUE(loglik <= drm_twin_sentinel_loglik) ||
      identical(bridge_status, "not_converged")
  ) {
    return("not_converged")
  }
  rho <- suppressWarnings(as.numeric(object$rho_latent))
  if (
    identical(bridge_status, "boundary") ||
      (length(rho) == 1L && is.finite(rho) && abs(rho) > drm_twin_rho12_boundary)
  ) {
    return("boundary")
  }
  if (drm_julia_bridge_degenerate(object)) {
    return("degenerate")
  }
  "converged"
}

# Twin-contract numeric predicates. Keep bitwise identical to
# DRModels.jl `src/convergence_status.jl` and
# `docs/design/278-twin-convergence-status.md`.
drm_twin_rank_tol <- 1e-8
drm_twin_inflated_se_floor <- 50
drm_twin_inflated_se_ratio <- 1000
drm_twin_re_sd_boundary <- 1e-4
drm_twin_rho12_boundary <- 0.98
drm_twin_sentinel_loglik <- -1e15

drm_julia_optimizer_ok <- function(object) {
  identical(as.integer(object$opt$convergence), 0L) &&
    isTRUE(is.finite(object$logLik))
}

# Step 2 for Julia-engine fits. The bridge does not ship `DrmFit.geometry`
# itself; its `convergence_status` string (DRModels.jl #1129) is the only wire
# signal for the Julia geometry screen (Poisson / NB2 cone, Gaussian all-sigma
# collapse), so a Julia "degenerate" fills the geometry slot. The string also
# carries Julia's covariance steps on the full bridge covariance, including
# variance-component coordinates that `object$vcov` drops. A bridge without
# the key (an older DRModels.jl) leaves the slot FALSE.
drm_julia_bridge_degenerate <- function(object) {
  identical(as.character(object$bridge[["convergence_status"]]), "degenerate")
}

drm_standard_errors_from_vcov <- function(vcov) {
  if (is.null(vcov) || !is.matrix(vcov) || nrow(vcov) == 0L) {
    return(numeric())
  }
  variances <- diag(vcov)
  standard_errors <- rep(NA_real_, length(variances))
  non_negative <- is.finite(variances) & variances >= 0
  standard_errors[non_negative] <- sqrt(variances[non_negative])
  standard_errors
}

drm_twin_vcov_positive_definite <- function(vcov) {
  if (is.null(vcov) || !is.matrix(vcov) || nrow(vcov) == 0L) {
    return(FALSE)
  }
  if (!all(is.finite(vcov))) {
    return(FALSE)
  }
  ev <- tryCatch(
    eigen(vcov, symmetric = TRUE, only.values = TRUE)$values,
    error = function(e) NA_real_
  )
  isTRUE(all(is.finite(ev)) && min(ev) > 0)
}

# Unit-free: each SE is divided by `se_scale` (its parameter's reference scale,
# default 1) before the absolute floor and the median ratio are applied, so
# rescaling y by c rescales identity-link location SEs and their scale alike.
drm_twin_inflated_se_is_true <- function(standard_errors, se_scale = 1) {
  standard_errors <- standard_errors / se_scale
  finite_standard_errors <- standard_errors[is.finite(standard_errors)]
  if (length(finite_standard_errors) == 0L) {
    return(FALSE)
  }
  reference_se <- finite_standard_errors[
    finite_standard_errors < drm_twin_inflated_se_floor
  ]
  median_se <- if (length(reference_se) == 0L) {
    min(finite_standard_errors)
  } else {
    stats::median(reference_se)
  }
  any(
    is.finite(standard_errors) &
      standard_errors >= drm_twin_inflated_se_floor &
      standard_errors >= drm_twin_inflated_se_ratio * median_se
  )
}

drm_twin_convergence_status_from_parts <- function(
  optimizer_ok,
  loglik,
  vcov,
  design_rank_deficient,
  mle_nonexistent,
  re_sd_values,
  rho12_values,
  re_sd_scale = 1
) {
  # Converged rule (SHINICHI-1753-1118). First match wins:
  # not_converged, then boundary (before any Hessian step), then degenerate.
  if (
    !isTRUE(optimizer_ok) ||
      !isTRUE(is.finite(loglik)) ||
      isTRUE(loglik <= drm_twin_sentinel_loglik)
  ) {
    return("not_converged")
  }
  boundary <- drm_boundary_params_from_values(
    re_sd_values = re_sd_values,
    rho12_values = rho12_values,
    re_sd_scale = re_sd_scale
  )
  if (nrow(boundary) > 0L) {
    return("boundary")
  }
  standard_errors <- drm_standard_errors_from_vcov(vcov)
  if (
    isTRUE(mle_nonexistent) ||
      isTRUE(design_rank_deficient) ||
      !drm_twin_vcov_positive_definite(vcov) ||
      length(standard_errors) == 0L ||
      !all(is.finite(standard_errors)) ||
      drm_twin_inflated_se_is_true(standard_errors)
  ) {
    return("degenerate")
  }
  "converged"
}

drm_empty_boundary_params <- function() {
  data.frame(
    name = character(),
    kind = character(),
    stringsAsFactors = FALSE
  )
}

# Unit-free boundary rule. A random-effect SD on the response scale is
# compared with `re_sd_scale` (the response SD for identity-link location
# terms, 1 for link-scale terms), so the cut-off does not change when y is
# multiplied by a constant (drmTMB #1751). Random-effect and residual
# correlations share the absolute correlation boundary (drmTMB #2083).
drm_boundary_params_from_values <- function(
  re_sd_values,
  rho12_values,
  re_sd_scale = 1,
  re_cor_values = numeric()
) {
  out <- drm_empty_boundary_params()
  if (length(re_sd_values) > 0L) {
    if (is.null(names(re_sd_values))) {
      names(re_sd_values) <- paste0("sd", seq_along(re_sd_values))
    }
    scale <- rep_len(re_sd_scale, length(re_sd_values))
    scale[!is.finite(scale) | scale <= 0] <- 1
    relative <- re_sd_values / scale
    hit <- is.finite(relative) & relative < drm_twin_re_sd_boundary
    if (any(hit)) {
      out <- rbind(out, data.frame(
        name = names(re_sd_values)[hit],
        kind = "re_sd",
        stringsAsFactors = FALSE
      ))
    }
  }
  if (length(re_cor_values) > 0L) {
    cor_names <- names(re_cor_values)
    if (is.null(cor_names)) {
      cor_names <- rep("", length(re_cor_values))
    }
    missing_names <- is.na(cor_names) | !nzchar(cor_names)
    cor_names[missing_names] <- paste0("cor", seq_along(re_cor_values))[missing_names]
    names(re_cor_values) <- cor_names
    hit <- is.finite(re_cor_values) &
      abs(re_cor_values) > drm_twin_rho12_boundary
    if (any(hit)) {
      out <- rbind(out, data.frame(
        name = names(re_cor_values)[hit],
        kind = "re_cor",
        stringsAsFactors = FALSE
      ))
    }
  }
  if (length(rho12_values) > 0L) {
    if (is.null(names(rho12_values))) {
      names(rho12_values) <- paste0("rho12", seq_along(rho12_values))
    }
    hit <- is.finite(rho12_values) &
      abs(rho12_values) > drm_twin_rho12_boundary
    if (any(hit)) {
      out <- rbind(out, data.frame(
        name = unique(names(rho12_values)[hit]),
        kind = "rho12",
        stringsAsFactors = FALSE
      ))
    }
  }
  rownames(out) <- NULL
  out
}

#' Full convergence report for a drmTMB fit
#'
#' `convergence_info()` returns every field behind [convergence_status()]:
#' `converged`, `convergence_status`, `boundary_params` (a data frame with
#' `name` and `kind`; kinds are `"re_sd"`, `"re_cor"`, `"rho12"`, `"heywood"`,
#' `"temporal"`, `"dispersion"`, `"gaussian_limit"`), `pd_hessian`, `max_gradient`,
#' `optimizer_code` and `optimizer_message`. `max_gradient` is the Newton step
#' in SE units, `max_i |(H^-1 g)_i| / SE_i`, which is the quantity the
#' not-converged rule cuts at 1e-3; it is `NA` when no positive-definite
#' Hessian is stored. See [convergence_status()] for
#' the rule and its order.
#'
#' @param object A native `drmTMB` fit.
#' @return A named list.
#' @export
#'
#' @examples
#' set.seed(20260916)
#' dat <- data.frame(y = rnorm(40), x = rnorm(40))
#' fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
#' convergence_info(fit)$convergence_status
convergence_info <- function(object) {
  if (!inherits(object, "drmTMB")) {
    cli::cli_abort("{.fn convergence_info} is implemented for native {.cls drmTMB} fits.")
  }
  drm_convergence_info(object)
}

# Reference scale that turns a random-effect SD into a unit-free ratio.
# Identity-link location terms (mu, mu1, mu2) live on the response scale, so
# they are divided by the SD of that response; link-scale terms are already
# unit-free and keep scale 1. Families whose location lives on the log or latent
# scale (lognormal, biv_lognormal, cumulative_logit) also keep scale 1, with no
# division by sd(y) (SHINICHI-0724-1120, item 2).
drm_re_sd_reference_scale <- function(object, dpar) {
  if (!is.character(dpar) || length(dpar) != 1L || is.na(dpar) || !nzchar(dpar)) {
    return(1)
  }
  if (isTRUE(object$model$model_type %in% c("lognormal", "biv_lognormal", "cumulative_logit"))) {
    return(1)
  }
  response <- switch(
    dpar,
    mu = object$model$y,
    mu1 = object$model$y1,
    mu2 = object$model$y2,
    NULL
  )
  if (is.null(response) || !is.numeric(response)) {
    return(1)
  }
  family <- object$family
  link <- if (!is.null(family$links)) {
    if (dpar %in% names(family$links)) family$links[[dpar]] else NULL
  } else {
    family$link
  }
  if (!identical(as.character(link), "identity")) {
    return(1)
  }
  response_sd <- stats::sd(response, na.rm = TRUE)
  if (is.finite(response_sd) && response_sd > 0) response_sd else 1
}

# Map a stored SD term under `object$sdpars[[dpar]]` to its distributional
# parameter. Bivariate fits store `mu1:*` and `mu2:*` (and, for structured
# `biv_gaussian`, `sigma1:*`/`sigma2:*`) under `sdpars$mu`, so using the outer
# list key alone would miss `y1`/`y2` and fall back to scale 1 (Refs #2211).
drm_re_sd_term_dpar <- function(dpar, term_name = NULL) {
  if (
    is.character(term_name) &&
      length(term_name) == 1L &&
      !is.na(term_name) &&
      nzchar(term_name)
  ) {
    m <- regexec("^(mu[12]?|sigma[12]?|nu|zi|hu|zoi|coi|rho12):", term_name)
    hit <- regmatches(term_name, m)[[1L]]
    if (length(hit) >= 2L && nzchar(hit[[2L]])) {
      return(hit[[2L]])
    }
  }
  dpar
}

drm_re_sd_reference_scales <- function(object, dpar, values) {
  n <- length(values)
  if (n == 0L) {
    return(numeric())
  }
  term_names <- names(values)
  if (is.null(term_names)) {
    term_names <- rep("", n)
  }
  vapply(
    term_names,
    function(term_name) {
      drm_re_sd_reference_scale(object, drm_re_sd_term_dpar(dpar, term_name))
    },
    numeric(1L),
    USE.NAMES = FALSE
  )
}

drm_native_boundary_params <- function(object) {
  out <- drm_empty_boundary_params()
  sd_values <- numeric()
  sd_scale <- numeric()
  sdpars_names <- names(object$sdpars)
  for (i in seq_along(object$sdpars)) {
    dpar <- if (!is.null(sdpars_names)) sdpars_names[[i]] else ""
    if (is.na(dpar)) {
      dpar <- ""
    }
    values <- object$sdpars[[i]]
    if (length(values) == 0L) {
      next
    }
    if (is.null(names(values))) {
      names(values) <- paste0(dpar, ":sd", seq_along(values))
    }
    sd_values <- c(sd_values, values)
    sd_scale <- c(sd_scale, drm_re_sd_reference_scales(object, dpar, values))
  }
  # Temporal correlations have their own boundary findings below (#2083).
  cor_values <- numeric()
  corpars <- object$corpars
  for (i in seq_along(corpars)) {
    dpar <- names(corpars)[i]
    if (is.null(dpar) || is.na(dpar) || !nzchar(dpar)) {
      dpar <- paste0("re", i)
    }
    if (dpar == "temporal") {
      next
    }
    values <- corpars[[i]]
    if (length(values) == 0L) {
      next
    }
    value_names <- names(values)
    if (is.null(value_names)) {
      value_names <- rep("", length(values))
    }
    missing_names <- is.na(value_names) | !nzchar(value_names)
    value_names[missing_names] <- paste0(dpar, ":cor", seq_along(values))[missing_names]
    names(values) <- value_names
    cor_values <- c(cor_values, values)
  }
  rho_values <- tryCatch(
    if (
      object$model$model_type %in%
        c("biv_gaussian", "biv_lognormal", "biv_student")
    ) {
      stats::setNames(as.numeric(rho12(object)), rep("rho12", length(rho12(object))))
    } else {
      numeric()
    },
    error = function(e) numeric()
  )
  out <- drm_boundary_params_from_values(
    re_sd_values = sd_values,
    rho12_values = rho_values,
    re_sd_scale = sd_scale,
    re_cor_values = cor_values
  )
  # Temporal boundaries are already relative to the response SD or to the
  # observed lags. A collapsed residual SD is the Heywood case.
  if (isTRUE(drm_has_temporal_mu(object))) {
    for (item in drm_temporal_boundary_findings(object)) {
      key <- sub("=.*$", "", item)
      out <- rbind(out, data.frame(
        name = key,
        kind = if (identical(key, "sigma_ratio")) "heywood" else "temporal",
        stringsAsFactors = FALSE
      ))
    }
  }
  # Tweedie nu link predictor in the saturated soft-clamp tail (#1468): an
  # artificial boundary, so it counts as boundary like main's #1795 rule.
  tweedie_row <- check_tweedie_eta_nu_cap(object)
  if (!is.null(tweedie_row) && identical(tweedie_row$status, "warning")) {
    out <- rbind(out, data.frame(
      name = "tweedie_eta_nu_cap",
      kind = "tweedie_eta_nu_cap",
      stringsAsFactors = FALSE
    ))
  }
  nb2_limit <- drm_nb2_poisson_limit_params(object)
  if (length(nb2_limit) > 0L) {
    out <- rbind(out, data.frame(
      name = nb2_limit,
      kind = "dispersion",
      stringsAsFactors = FALSE
    ))
  }
  if (drm_student_gaussian_limit(object)) {
    out <- rbind(out, data.frame(
      name = "nu",
      kind = "gaussian_limit",
      stringsAsFactors = FALSE
    ))
  }
  rownames(out) <- NULL
  out
}

# Student-t df -> infinity is the Gaussian limit: a boundary of the nu
# parameter, not a degenerate likelihood. The nu direction is flat there, so
# the Hessian and standard-error screens would otherwise read the fit as
# "degenerate". The fit is at the limit only when EVERY fitted nu is above the
# cut: with `nu ~ x`, rows below it still identify the nu coefficients. An
# aliased design or a non-existent MLE stays "degenerate".
drm_student_nu_infinity <- 1e3

drm_student_nu_all_above <- function(nu, cut = drm_student_nu_infinity) {
  nu <- suppressWarnings(as.numeric(nu))
  nu <- nu[!is.na(nu)]
  length(nu) > 0L && all(nu > cut)
}

drm_student_gaussian_limit <- function(object) {
  if (!isTRUE(object$model$model_type %in% c("student", "biv_student"))) {
    return(FALSE)
  }
  nu <- tryCatch(
    suppressWarnings(predict(object, dpar = "nu")),
    error = function(e) NA_real_
  )
  drm_student_nu_all_above(nu) &&
    !drm_fixed_effect_rank_deficient(object) &&
    !drm_mle_nonexistent_is_true(object)
}

# NB2 Poisson limit (#1535, #1496; rule of 18 Nov 2026 on #1554: a dispersion
# at its limit is boundary, tested before the Hessian). Var(y) = mu +
# sigma^2 * mu^2, so the excess over Poisson is the factor sigma^2 * mu. A
# small sigma alone is not the limit: with large counts it can be real,
# well-estimated overdispersion. A row is therefore at the limit only when
# log sigma <= -8 and the excess is negligible at its fitted mean.
drm_nb2_poisson_limit_log_sigma <- -8
drm_nb2_poisson_limit_excess <- 1e-3

drm_nb2_poisson_limit_rows <- function(eta_sigma, eta_mu) {
  out <- eta_sigma <= drm_nb2_poisson_limit_log_sigma &
    exp(2 * eta_sigma + eta_mu) < drm_nb2_poisson_limit_excess
  out[is.na(out)] <- FALSE
  out
}

# A basis of the null space of X, one column per direction (none when X has
# full column rank, all of them when X has no rows).
drm_design_null_space <- function(X) {
  p <- ncol(X)
  if (nrow(X) == 0L) {
    return(diag(p))
  }
  decomposition <- svd(X, nu = 0L, nv = p)
  d <- c(decomposition$d, rep(0, p - length(decomposition$d)))
  decomposition$v[, d <= drm_twin_rank_tol * max(d), drop = FALSE]
}

# Columns of X that its rows do not determine: those with a non-zero entry in
# the null space of X. With no rows, every column.
drm_design_undetermined_columns <- function(X) {
  rowSums(abs(drm_design_null_space(X)) > drm_twin_rank_tol) > 0
}

# Names of the sigma coefficients of a fixed-effect nbinom2 fit that sit at
# the Poisson limit: the coefficients that the rows away from the limit do
# not determine. With `sigma ~ 1` that is the whole dispersion (name
# "sigma") when every row is at the limit; with `sigma ~ group` it is the
# coefficient of a group at the limit under treatment coding, and can be
# every sigma coefficient under sum coding. Rows at the limit that leave all
# coefficients determined (a continuous sigma predictor, say) name nothing.
# The sigma predictor is read as X %*% beta, so a sigma offset or a random
# effect gives no rows. A rank-deficient design and a non-existent MLE stay
# "degenerate": boundary is tested first, so they are excluded here.
drm_nb2_poisson_limit_params <- function(object) {
  limit <- drm_nb2_poisson_limit_design(object)
  if (is.null(limit)) {
    return(character())
  }
  X_sigma <- object$model$X[["sigma"]]
  if (ncol(X_sigma) == 1L && isTRUE(all(X_sigma[, 1L] == 1))) {
    return("sigma")
  }
  labels <- colnames(X_sigma)
  if (is.null(labels)) {
    labels <- as.character(seq_len(ncol(X_sigma)))
  }
  paste0("sigma:", labels[limit$undetermined])
}

# The rule behind drm_nb2_poisson_limit_params(): NULL when no sigma
# coefficient is at the limit, otherwise `undetermined` (one logical per sigma
# coefficient) and `X_away`, the sigma design of the rows away from the limit.
drm_nb2_poisson_limit_design <- function(object) {
  model <- object$model
  if (!identical(model$model_type, "nbinom2")) {
    return(NULL)
  }
  par <- object$opt$par
  par_names <- names(par)
  if (
    is.null(par_names) ||
      !all(par_names %in% c("beta_mu", "beta_sigma"))
  ) {
    return(NULL)
  }
  beta_sigma <- unname(par[par_names == "beta_sigma"])
  beta_mu <- unname(par[par_names == "beta_mu"])
  X_sigma <- model$X[["sigma"]]
  X_mu <- model$X[["mu"]]
  if (
    !is.matrix(X_sigma) || !is.matrix(X_mu) || nrow(X_sigma) == 0L ||
      nrow(X_mu) != nrow(X_sigma) ||
      length(beta_sigma) == 0L || ncol(X_sigma) != length(beta_sigma) ||
      ncol(X_mu) != length(beta_mu) || !all(is.finite(c(beta_sigma, beta_mu)))
  ) {
    return(NULL)
  }
  sigma_offset <- model$offset[["sigma"]]
  if (length(sigma_offset) > 0L && !isTRUE(all(sigma_offset == 0))) {
    return(NULL)
  }
  eta_sigma <- as.numeric(X_sigma %*% beta_sigma)
  eta_mu <- as.numeric(X_mu %*% beta_mu)
  offset_mu <- model$offset[["mu"]]
  if (length(offset_mu) == length(eta_mu)) {
    eta_mu <- eta_mu + offset_mu
  }
  at_limit <- drm_nb2_poisson_limit_rows(eta_sigma, eta_mu)
  if (!any(at_limit)) {
    return(NULL)
  }
  undetermined <- drm_design_undetermined_columns(
    X_sigma[!at_limit, , drop = FALSE]
  )
  if (
    !any(undetermined) ||
      drm_fixed_effect_rank_deficient(object) ||
      drm_mle_nonexistent_is_true(object)
  ) {
    return(NULL)
  }
  list(
    undetermined = undetermined,
    X_away = X_sigma[!at_limit, , drop = FALSE]
  )
}

# Which rows of `X`, a design for the sigma linear predictor, have a value that
# the rows away from the limit do not determine. The coefficient rule above is
# the same test applied to the rows of an identity matrix.
drm_nb2_poisson_limit_undetermined_rows <- function(object, X) {
  limit <- drm_nb2_poisson_limit_design(object)
  if (is.null(limit)) {
    return(rep(FALSE, nrow(X)))
  }
  null <- drm_design_null_space(limit$X_away)
  rowSums(abs(X %*% null) > drm_twin_rank_tol) > 0
}

# Which rows of a profile-target table are read from a sigma coefficient at the
# limit: the coefficient itself and, for `sigma ~ 1`, the response-scale sigma.
drm_nb2_poisson_limit_targets <- function(object, targets) {
  limit <- drm_nb2_poisson_limit_design(object)
  if (is.null(limit)) {
    return(rep(FALSE, nrow(targets)))
  }
  at_limit <- which(limit$undetermined)
  targets$tmb_parameter %in% "beta_sigma" & targets$index %in% at_limit
}

drm_nb2_poisson_limit <- function(object) {
  length(drm_nb2_poisson_limit_params(object)) > 0L
}

# Newton step in SE units (CONV-GRADIENT-CUT, Shinichi 19 Nov 2026):
# max_i |(H^{-1} g)_i| / SE_i with SE_i = sqrt((H^{-1})_ii). H^{-1} is the
# fixed-effect covariance stored by sdreport. Unit-free: rescaling a parameter
# rescales the step and its SE alike. Returns NA when no usable covariance is
# stored (skipped uncertainty, non-PD Hessian, or non-finite entries);
# those fits are screened by the degenerate steps, not here. Inf when the
# gradient itself is non-finite.
drm_newton_step_se <- function(object) {
  gradient <- object[["gradient"]]
  if (is.null(gradient) || length(gradient) == 0L) {
    return(NA_real_)
  }
  gradient <- as.numeric(gradient)
  if (!all(is.finite(gradient))) {
    return(Inf)
  }
  cov_fixed <- object[["convergence_covariance"]]
  sdr <- object[["sdr"]]
  if (is.null(cov_fixed) && !is.null(sdr) && isTRUE(sdr$pdHess)) {
    cov_fixed <- sdr$cov.fixed
  }
  if (
    !is.matrix(cov_fixed) ||
      nrow(cov_fixed) != length(gradient) ||
      ncol(cov_fixed) != length(gradient) ||
      !all(is.finite(cov_fixed))
  ) {
    return(NA_real_)
  }
  variances <- diag(cov_fixed)
  if (any(variances <= 0)) {
    return(NA_real_)
  }
  step <- as.numeric(cov_fixed %*% gradient)
  max(abs(step) / sqrt(variances))
}

drm_newton_step_se_tol <- 1e-3

# Converged rule (SHINICHI-1753-1118). First match wins and every non-converged
# status is a warning, never an error:
#   not_converged: optimiser did not finish, non-finite likelihood, or a Newton step
#                  above 1e-3 SE;
#   degenerate:    constant response reproduced exactly (Gaussian, Student-t,
#                  Tweedie; not prior or MSPL fits), so no finite MLE;
#   boundary:      SD ~ 0, |rho12| or a random-effect correlation above 0.98,
#                  Heywood (collapsed residual SD), temporal limits; tested
#                  before the Hessian;
#   degenerate:    non-PD Hessian, non-finite or inflated SEs, aliased design,
#                  no finite MLE.
drm_convergence_info <- function(object) {
  has_gradient_error <- !is.null(object[["fixed_gradient_error"]])
  optimizer_ok <- !has_gradient_error && drm_optimizer_converged(object)
  newton_step <- if (has_gradient_error) NA_real_ else drm_newton_step_se(object)
  boundary <- if (optimizer_ok) {
    drm_native_boundary_params(object)
  } else {
    drm_empty_boundary_params()
  }
  status <- if (
    !optimizer_ok ||
      (is.finite(newton_step) && newton_step > drm_newton_step_se_tol) ||
      identical(newton_step, Inf)
  ) {
    "not_converged"
  } else if (
    !drm_is_mspl(object) &&
      !isTRUE(object$penalised) &&
      !is.null(drm_constant_response(object))
  ) {
    "degenerate"
  } else if (nrow(boundary) > 0L) {
    "boundary"
  } else if (drm_is_mspl(object)) {
    if (isTRUE(object$mspl$numerical$hessian_positive_definite)) {
      "converged"
    } else {
      "degenerate"
    }
  } else if (isTRUE(object$penalised)) {
    if (isTRUE(object$pd_hessian_penalised) && is.finite(newton_step)) {
      "converged"
    } else {
      "degenerate"
    }
  } else if (
    identical(object$pd_hessian, FALSE) ||
      drm_inference_degenerate(object) ||
      drm_fixed_effect_rank_deficient(object) ||
      drm_standard_errors_pathological(object) ||
      drm_mle_nonexistent_is_true(object)
  ) {
    "degenerate"
  } else {
    "converged"
  }
  pd_hessian <- if (identical(object$control$se, FALSE)) {
    NA
  } else if (drm_is_mspl(object)) {
    isTRUE(object$mspl$numerical$hessian_positive_definite)
  } else {
    !is.null(object$sdr) && isTRUE(object$sdr$pdHess)
  }
  list(
    converged = identical(status, "converged"),
    convergence_status = status,
    boundary_params = boundary,
    pd_hessian = pd_hessian,
    max_gradient = newton_step,
    optimizer_code = object$opt$convergence,
    optimizer_message = as.character(object$opt$message)[1L]
  )
}

drm_optimizer_converged <- function(object) {
  objective_values <- if (drm_is_mspl(object)) {
    c(object$opt$objective, object$mspl$unpenalized_laplace_objective)
  } else {
    c(object$opt$objective, object$logLik)
  }
  identical(as.integer(object$opt$convergence), 0L) &&
    isTRUE(all(is.finite(objective_values)))
}

drm_inference_degenerate <- function(object) {
  if (identical(as.integer(object$opt$convergence), 7L)) {
    return(TRUE)
  }
  if (!drm_optimizer_converged(object)) {
    return(FALSE)
  }
  if (identical(object$control$se, FALSE)) {
    return(FALSE)
  }
  if (identical(object$uncertainty$status, "skipped")) {
    return(FALSE)
  }
  if (is.null(object$sdr) || !isTRUE(object$sdr$pdHess)) {
    return(TRUE)
  }
  vcov <- tryCatch(drm_check_covariance(object), error = function(e) NULL)
  if (is.null(vcov) || !is.matrix(vcov)) {
    return(TRUE)
  }
  if (nrow(vcov) == 0L) {
    # `y ~ 0 + (1 | g)` with `sigma ~ 0` has no fixed coefficient, so there is
    # no standard error to miss; the Hessian was checked above.
    return(length(coefficient_labels(object)) > 0L)
  }
  variances <- diag(vcov)
  standard_errors <- rep(NA_real_, length(variances))
  non_negative <- is.finite(variances) & variances >= 0
  standard_errors[non_negative] <- sqrt(variances[non_negative])
  !all(is.finite(standard_errors))
}

drm_standard_errors_pathological <- function(object) {
  row <- check_standard_errors_inflated(object)
  !is.null(row) && grepl("n_inflated=[1-9]", row$value, perl = TRUE)
}

drm_twin_rank_tol <- 1e-8

drm_fixed_effect_rank_deficient <- function(object) {
  X <- drm_fixed_effect_design_matrices(object)
  if (is.null(X) || length(X) == 0L) {
    return(FALSE)
  }
  for (block in X) {
    if (
      is.null(block) ||
        (!is.matrix(block) && !inherits(block, "Matrix"))
    ) {
      next
    }
    dims <- dim(block)
    if (is.null(dims) || length(dims) != 2L || dims[[2L]] <= 0L) {
      next
    }
    block_rank <- qr(block, tol = drm_twin_rank_tol)$rank
    if (block_rank < dims[[2L]]) {
      return(TRUE)
    }
  }
  FALSE
}

drm_fixed_effect_design_matrices <- function(object) {
  X <- object$model$X
  if (is.null(X) || length(X) == 0L || is.null(names(X))) {
    return(X)
  }
  random_scale <- object$model$random_scale
  if (!is.list(random_scale)) {
    return(X)
  }
  for (dpar in c("mu", "sigma")) {
    design_name <- paste0("sd_", dpar)
    sd_model <- random_scale[[dpar]]
    if (
      design_name %in% names(X) &&
        is.list(sd_model) &&
        length(sd_model$n_models) == 1L &&
        !is.na(sd_model$n_models) &&
        sd_model$n_models == 0L
    ) {
      X[[design_name]] <- NULL
    }
  }
  X
}

#' @rdname check_drm
#' @export
check_drm.drmTMB <- function(
  object,
  gradient_tolerance = 1e-3,
  rho_boundary = 0.98,
  sd_boundary = 1e-4,
  ...
) {
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort(
      "{.arg ...} is reserved for future {.fn check_drm} diagnostic options."
    )
  }
  validate_check_scalar(gradient_tolerance, "gradient_tolerance", lower = 0)
  validate_check_scalar(rho_boundary, "rho_boundary", lower = 0, upper = 1)
  validate_check_scalar(sd_boundary, "sd_boundary", lower = 0)

  rows <- list(
    check_optimizer_convergence(object),
    check_convergence_status(object),
    check_optimizer_budget(object),
    check_finite_objective(object),
    check_logsigma_clamp_active(object),
    check_fixed_gradient(object, gradient_tolerance = gradient_tolerance),
    check_sdreport_status(object),
    check_hessian(object),
    check_hessian_conditioning(object),
    check_standard_errors_finite(object),
    check_standard_errors_inflated(object),
    check_weakly_identified_fixed_effects(object),
    check_mle_existence(object),
    check_observations_per_parameter(object),
    check_fixed_effect_design_collinearity(object),
    check_fixed_effect_rank_deficiency(object),
    check_dropped_rows(object),
    check_scale_positive(object),
    check_random_effect_sd_boundary(object, sd_boundary = sd_boundary),
    check_prior_held_params(object),
    check_interval_reliability_scope(object),
    check_temporal_boundary(object),
    check_temporal_mean_wald(object),
    check_temporal_mean_profile(object),
    check_rho12_boundary(object, rho_boundary = rho_boundary),
    check_student_nu(object),
    check_tweedie_eta_nu_cap(object),
    check_beta_binomial_sigma_boundary(object),
    check_skew_normal_nu(object),
    check_residual_outliers(object),
    check_known_v(object),
    check_fixed_effect_design_size(object),
    check_gaussian_aggregation(object),
    check_random_effect_replication(object, "mu"),
    check_random_effect_replication(object, "sigma"),
    check_random_effect_design(object, "mu"),
    check_random_effect_design(object, "sigma"),
    check_mu_sigma_random_effect_covariance(
      object,
      rho_boundary = rho_boundary
    ),
    check_biv_mu_sigma_random_effect_covariance(
      object,
      rho_boundary = rho_boundary
    ),
    check_biv_mu_random_effect_covariance(
      object,
      rho_boundary = rho_boundary
    ),
    check_biv_sigma_random_effect_covariance(
      object,
      rho_boundary = rho_boundary
    ),
    check_biv_q4_random_effect_covariance(
      object,
      rho_boundary = rho_boundary
    ),
    check_phylo_replication(object),
    check_phylo_mu_diagnostics(object),
    check_spatial_mu_diagnostics(object),
    check_mesh_spatial_mu_diagnostics(object),
    check_known_relatedness_mu_diagnostics(object),
    check_phylo_direct_sd_model(object),
    check_phylo_sd_shared_shift(object),
    check_biv_phylo_mu_covariance(object, rho_boundary = rho_boundary),
    check_biv_structured_q2_covariance(object, rho_boundary = rho_boundary),
    check_biv_structured_q4_covariance(object, rho_boundary = rho_boundary),
    check_scale_phylo_identifiability(object),
    check_penalized_fit(object)
  )
  rows <- Filter(Negate(is.null), rows)
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  class(out) <- c("drm_check", "data.frame")
  attr(out, "ok") <- !any(out$status %in% c("warning", "error"))
  attr(out, "n_checks_total") <- nrow(out)
  out
}

#' @rdname check_drm
#' @aliases [.drm_check
#' @usage \method{[}{drm_check}(x, i, j, drop = FALSE)
#' @param x A diagnostic table returned by [check_drm()].
#' @param i,j Row and column indices, as for data-frame subsetting.
#' @param drop Logical; whether to simplify a single selected column.
#' @section Subsetting diagnostics:
#' Data-frame subsets retain the `drm_check` class and the original overall
#' `ok` flag. The `n_checks_total` attribute retains the original check count,
#' using `nrow(x)` when that attribute is absent. A simplified non-data-frame
#' result is returned unchanged.
#' @export
`[.drm_check` <- function(x, i, j, drop = FALSE) {
  n_total <- attr(x, "n_checks_total")
  if (is.null(n_total)) {
    n_total <- nrow(x)
  }
  out <- NextMethod("[", drop = drop)
  if (!is.data.frame(out)) {
    return(out)
  }
  class(out) <- c("drm_check", "data.frame")
  attr(out, "n_checks_total") <- n_total
  attr(out, "ok") <- attr(x, "ok")
  out
}

#' @export
print.drm_check <- function(x, ...) {
  n_total <- attr(x, "n_checks_total")
  if (!is.null(n_total) && nrow(x) < n_total) {
    cat(sprintf("<drm_check: %d of %d checks shown>\n", nrow(x), n_total))
  } else {
    cat(sprintf("<drm_check: %d checks>\n", nrow(x)))
  }
  n_warn <- sum(x$status == "warning")
  n_error <- sum(x$status == "error")
  n_note <- sum(x$status == "note")
  cli::cli_text(
    "  ok: {sum(x$status == 'ok')}; notes: {n_note}; warnings: {n_warn}; errors: {n_error}"
  )
  print.data.frame(x, row.names = FALSE, ...)
  invisible(x)
}

check_row <- function(check, status, value, message) {
  data.frame(
    check = check,
    status = status,
    value = as.character(value),
    message = as.character(message),
    stringsAsFactors = FALSE,
    check.names = FALSE
  )
}

# Honest guidance for a weakly identified scale-side phylogenetic field.
# Returns NULL unless the model places a phylogenetic field on the scale (sigma);
# emits an "ok" row when the fit reached a positive-definite Hessian and a "note"
# (not a warning -- the Hessian check already warns) steering the user to a
# fixed-effect scale otherwise. See
# docs/design/171-scale-side-phylo-identifiability-model-a.md.
check_scale_phylo_identifiability <- function(object) {
  phylo_mu <- object$model$structured$phylo_mu
  if (is.null(phylo_mu) || !isTRUE(phylo_mu$has)) {
    return(NULL)
  }
  endpoints <- phylo_mu_endpoint_dpars(phylo_mu)
  has_scale_phylo <- any(sub("[0-9]+$", "", endpoints) == "sigma")
  if (!has_scale_phylo) {
    return(NULL)
  }
  pd_hess <- object$sdr$pdHess
  if (is.null(pd_hess)) {
    return(NULL)
  }
  if (isTRUE(pd_hess)) {
    return(check_row(
      "scale_phylo_identifiability",
      "ok",
      "scale-side phylogenetic field; pdHess = TRUE",
      "A phylogenetic field on the scale converged with a positive-definite Hessian."
    ))
  }
  check_row(
    "scale_phylo_identifiability",
    "note",
    "scale-side phylogenetic field; pdHess not TRUE",
    paste0(
      "This fit places a phylogenetic field on the scale (sigma) but did not reach ",
      "a positive-definite Hessian. A scale-side phylogenetic field is often weakly ",
      "identified, especially with about one observation per group. Consider ",
      "modelling the scale with fixed effects only while keeping phylogeny on the ",
      "mean, or supplying more observations per group. See ",
      "docs/design/171-scale-side-phylo-identifiability-model-a.md."
    )
  )
}

check_penalized_fit <- function(object) {
  if (drm_has_fixed_priors(object)) {
    return(check_row("penalized_map", "note", "fixed-effect or SD priors",
      paste(
        "Point estimates use the penalized objective. Covariance is local",
        "penalized-Hessian curvature; ordinary confidence intervals are not",
        "implemented. AIC, BIC, and AICc are warning-labeled diagnostics,",
        "while likelihood-ratio tests warn and are refused for penalized fits."
      )))
  }
  if (is.null(object$penalty)) {
    return(NULL)
  }
  check_row(
    "penalized_map",
    "note",
    "penalized / MAP estimator (prior on the phylogenetic SD)",
    paste0(
      "This fit uses a penalized / maximum-a-posteriori estimator: a prior ",
      "regularises the phylogenetic SD. Standard errors are ",
      "credible-interval-shaped, and likelihood-ratio tests or AIC across ",
      "penalized fits are not standard. logLik() returns the unpenalized data ",
      "log-likelihood; the penalty contribution is stored as fit$phylo_penalty."
    )
  )
}

check_prior_held_params <- function(object) {
  if (!isTRUE(object$penalised)) return(NULL)
  held <- object$prior_held_params
  if (is.data.frame(held) && nrow(held) > 0L) {
    labels <- paste0(held$name, " (", held$kind, ")")
    return(check_row(
      "prior_held_params",
      "note",
      paste(labels, collapse = ", "),
      paste(
        "The unpenalized data Hessian is singular in these directions;",
        "the penalized Hessian supports them only through prior curvature.",
        "Treat their estimates as prior-held, not as data-identified."
      )
    ))
  }
  check_row(
    "prior_held_params",
    "ok",
    "none",
    "No parameter direction is held only by prior curvature according to the unpenalized Hessian."
  )
}

validate_check_scalar <- function(x, name, lower = -Inf, upper = Inf) {
  if (
    !is.numeric(x) ||
      length(x) != 1L ||
      is.na(x) ||
      !is.finite(x) ||
      x <= lower ||
      x >= upper
  ) {
    cli::cli_abort(
      "{.arg {name}} must be a finite numeric scalar between {lower} and {upper}."
    )
  }
  invisible(x)
}

check_optimizer_name <- function(object) {
  method <- object$optimizer_used[["optimizer"]]
  if (is.null(method)) {
    method <- object$control$optimizer_method
  }
  if (is.null(method)) "nlminb" else method
}

check_optimizer_convergence <- function(object) {
  convergence <- object$opt$convergence
  ok <- identical(as.integer(convergence), 0L)
  method <- check_optimizer_name(object)
  message <- if (ok) {
    paste0(method, " convergence code is 0.")
  } else {
    paste(method, "convergence message:", object$opt$message)
  }
  check_row(
    "optimizer_convergence",
    if (ok) "ok" else "warning",
    convergence,
    message
  )
}

check_optimizer_budget <- function(object) {
  iterations <- object$opt$iterations
  evaluations <- object$opt$evaluations
  function_evaluations <- optimizer_evaluation_count(evaluations, "function")
  gradient_evaluations <- optimizer_evaluation_count(evaluations, "gradient")
  control <- object$optimizer_used$control
  if (is.null(control)) {
    control <- object$control$optimizer
  }
  if (is.null(control)) {
    control <- list()
  }
  value <- paste0(
    "iterations=", format_optimizer_count(iterations),
    "; function=", format_optimizer_count(function_evaluations),
    "; gradient=", format_optimizer_count(gradient_evaluations)
  )
  method <- check_optimizer_name(object)
  if (!identical(method, "nlminb")) {
    limit <- optimizer_budget_limit(control, "maxit")
    hit_budget <- identical(as.integer(object$opt$convergence), 1L)
    message <- if (hit_budget) {
      paste0(method, " stopped at its maxit budget (optim convergence code 1); ",
             "inspect gradients and the model before increasing maxit.")
    } else {
      paste0(method, " does not report iteration counts; function and gradient ",
             "evaluations are not iteration counts. Supplied maxit=",
             format_optimizer_count(limit), ".")
    }
    return(check_row("optimizer_budget", if (hit_budget) "warning" else "note", value, message))
  }
  iter_max <- optimizer_budget_limit(control, "iter.max")
  eval_max <- optimizer_budget_limit(control, "eval.max")
  hit_iter <- optimizer_budget_reached(iterations, iter_max)
  hit_eval <- optimizer_budget_reached(function_evaluations, eval_max)
  hit_budget <- hit_iter || hit_eval
  converged <- identical(as.integer(object$opt$convergence), 0L)
  message <- if (hit_budget) {
    paste(
      "Optimizer reached a supplied evaluation or iteration limit;",
      "inspect convergence, gradients, and model structure before increasing",
      "`eval.max` or `iter.max`."
    )
  } else if (length(control) > 0L) {
    "Optimizer stayed below supplied evaluation and iteration limits."
  } else {
    "Optimizer evaluation counts recorded; no eval.max or iter.max control was supplied."
  }
  check_row(
    "optimizer_budget",
    if (hit_budget && !converged) "warning" else if (hit_budget) "note" else "ok",
    value,
    message
  )
}

optimizer_evaluation_count <- function(evaluations, name) {
  if (is.null(evaluations) || is.null(evaluations[[name]])) {
    return(NA_real_)
  }
  as.numeric(evaluations[[name]])
}

optimizer_budget_limit <- function(control, name) {
  if (is.null(control[[name]])) {
    return(NA_real_)
  }
  as.numeric(control[[name]])
}

optimizer_budget_reached <- function(count, limit) {
  length(count) == 1L &&
    length(limit) == 1L &&
    is.finite(count) &&
    is.finite(limit) &&
    count >= limit
}

format_optimizer_count <- function(x) {
  if (length(x) != 1L || !is.finite(x)) {
    return("NA")
  }
  as.character(as.integer(x))
}

check_finite_objective <- function(object) {
  values <- if (drm_is_mspl(object)) {
    c(object$opt$objective, object$mspl$unpenalized_laplace_objective)
  } else {
    c(object$opt$objective, object$logLik)
  }
  ok <- all(is.finite(values))
  check_row(
    "finite_objective",
    if (ok) "ok" else "error",
    format_check_number(object$opt$objective),
    if (ok) {
      if (drm_is_mspl(object)) {
        "Penalized and separately evaluated unpenalized Laplace objectives are finite."
      } else {
        "Objective and log-likelihood are finite."
      }
    } else {
      if (drm_is_mspl(object)) {
        "The penalized or unpenalized Laplace objective is not finite."
      } else {
        "Objective or log-likelihood is not finite."
      }
    }
  )
}

# Diagnostic-surface complement to the fit-time clamp-active warning: flag when
# the log(sigma) soft-clamp is active at the optimum, where the fit may have
# converged artificially on the flat saturated tail.
check_logsigma_clamp_active <- function(object) {
  spec <- object$model
  fields <- drm_active_logsigma_clamp_fields(spec)
  if (length(fields) == 0L) {
    return(check_row(
      "logsigma_clamp_active",
      "ok",
      NA,
      "The log-scale clamp does not apply to this model."
    ))
  }
  # This runs post-hoc on a stored fit, whose `obj$env$last.par` was left a
  # finite-difference step away from the optimum by `TMB::sdreport()` during the
  # fit. A bare `report()` defaults to `last.par`, so the clamp would be judged --
  # and its value printed -- off-optimum. Report at the fit's stored `tmb_state`,
  # which was captured before sdreport. Passing the parameter vector rather than
  # re-pinning matters: a pin would MUTATE the stored fit's TMB object as a side
  # effect of running a diagnostic, and a diagnostic must not change the object
  # it inspects.
  report <- tryCatch(
    object$obj$report(object$tmb_state$last.par.best),
    error = function(e) NULL
  )
  if (is.null(report)) {
    return(check_row(
      "logsigma_clamp_active",
      "note",
      NA,
      "Cannot check the log(sigma) clamp without the TMB object (keep_tmb_object = FALSE)."
    ))
  }
  info <- drm_logsigma_clamp_active(report, spec$tmb_data, fields = fields)
  if (is.null(info)) {
    return(check_row(
      "logsigma_clamp_active",
      "ok",
      NA,
      "The log-scale clamp is not active at the optimum."
    ))
  }
  if (identical(info$kind, "latent random-effect SD")) {
    if (identical(info$arm, "lower")) {
      return(check_row(
        "logsigma_clamp_active",
        "note",
        format_check_number(info$value),
        sprintf(
          "The fitted latent random-effect SD log predictor reached %.2f, below the clamp band lower bound %g; the SD may be near zero or weakly identified. Inspect the group-level design, replication, and SD profile before interpreting the scale contrast.",
          info$value, info$lo
        )
      ))
    }
    return(check_row(
      "logsigma_clamp_active",
      "warning",
      format_check_number(info$value),
      sprintf(
        "The fitted latent random-effect SD log predictor reached %.2f, above the clamp band upper bound %g; the scale fit may have converged artificially and estimates and SEs near the clamp are unreliable.",
        info$value, info$hi
      )
    ))
  }
  # Both clamp arms are reported (Dinnage audit C1). The upper arm keeps
  # warning strength: a scale running to +Inf is artificial convergence. The
  # lower arm is a note: sigma -> 0 is a legitimate result when the residual
  # scale is genuinely zero (for example a meta-analysis at tau = 0), but the
  # same arm also fires when the response sits on a very small numeric scale
  # and the scale coefficients are badly wrong, so it must not be silent.
  if (identical(info$arm, "lower")) {
    return(check_row(
      "logsigma_clamp_active",
      "note",
      format_check_number(info$value),
      sprintf(
        paste(
          "The fitted log(sigma) reached %.2f, below the clamp band lower bound %g;",
          "the scale ran to the lower clamp. This is expected when the residual",
          "scale is genuinely zero (for example a meta-analysis with tau = 0), but",
          "it also happens when the response is on a very small numeric scale and",
          "the scale coefficients are wrong: compare sigma() with the spread of the",
          "response and consider rescaling the response before refitting."
        ),
        info$value,
        info$lo
      )
    ))
  }
  check_row(
    "logsigma_clamp_active",
    "warning",
    format_check_number(info$value),
    sprintf(
      "The fitted log(sigma) reached %.2f, above the clamp band upper bound %g; the scale ran to the clamp and the fit may have converged artificially (estimates and SEs near the clamp are unreliable).",
      info$value,
      info$hi
    )
  )
}

# Scale-invariant outer gradient vector for the gradient check.
# Refs #2231.
# When a fit was optimized on internally standardized response units
# (`model$rescale_y`) or a conditioned mu design (`model$condition_mu_fe`),
# `object$gradient` already stores the exact internal-unit gradient the
# optimizer drove to zero, avoiding 1/s inflation (and original-scale numeric
# noise) on `beta_mu`. For legacy/synthetic rescaled objects without a stored
# gradient, or non-rescaled identity-link fits whose response sd(y) lies
# outside `drm_rescale_window`, apply the chain-rule factor `s` to the
# location block (`d(nll)/d(beta_mu*) = s * d(nll)/d(beta_mu)`).
drm_scale_fixed_gradient_for_response <- function(object, gradient) {
  par_names <- names(object$opt$par)
  if (is.null(par_names) || length(par_names) != length(gradient)) {
    return(gradient)
  }
  model <- object[["model"]]
  rescale_y <- if (is.list(model)) model[["rescale_y"]] else NULL
  if (
    is.list(rescale_y) &&
      is.numeric(rescale_y$scale) &&
      length(rescale_y$scale) == 1L &&
      is.finite(rescale_y$scale) &&
      rescale_y$scale > 0
  ) {
    hits <- par_names == "beta_mu"
    if (any(hits)) {
      gradient[hits] <- gradient[hits] * rescale_y$scale
    }
    return(gradient)
  }
  if (!is.list(model) || !is.list(model$tmb_data)) {
    return(gradient)
  }
  log_scale <- tryCatch(
    drm_reml_response_log_scale(model),
    error = function(e) NULL
  )
  if (is.null(log_scale)) {
    return(gradient)
  }
  window <- log(drm_rescale_window)
  blocks <- if (length(log_scale) == 1L) {
    "beta_mu"
  } else if (length(log_scale) == 2L) {
    c("beta_mu1", "beta_mu2")
  } else {
    character()
  }
  for (j in seq_along(blocks)) {
    ls <- log_scale[[j]]
    if (is.finite(ls) && (ls < window[[1L]] || ls > window[[2L]])) {
      hits <- par_names == blocks[[j]]
      if (any(hits)) {
        gradient[hits] <- gradient[hits] * exp(ls)
      }
    }
  }
  gradient
}

drm_check_fixed_gradient_vector <- function(object) {
  model <- object[["model"]]
  is_internal_scale <- is.list(model) &&
    (!is.null(model[["rescale_y"]]) || !is.null(model[["condition_mu_fe"]]))
  stored <- object[["gradient"]]
  if (
    is_internal_scale &&
      is.numeric(stored) &&
      length(stored) == length(object$opt$par)
  ) {
    return(as.numeric(stored))
  }
  gradient <- tryCatch(
    as.numeric(object$obj$gr(object$opt$par)),
    error = function(e) e
  )
  if (inherits(gradient, "error") || !all(is.finite(gradient))) {
    return(gradient)
  }
  drm_scale_fixed_gradient_for_response(object, gradient)
}

# A fit that was neither rescaled nor conditioned, with sd(y) outside
# `drm_rescale_window`, was optimized in the units of y and can stop above
# `gradient_tolerance` while at the optimum to well within a standard error.
# Judge it as convergence_status() does, with the raw gradient so that it shares
# the basis of the covariance. Refs #2231.
drm_fixed_gradient_step_passes <- function(object) {
  model <- object[["model"]]
  if (
    !is.list(model) ||
      !is.list(model$tmb_data) ||
      !is.null(model[["rescale_y"]]) ||
      !is.null(model[["condition_mu_fe"]]) ||
      is.null(drm_reml_response_log_scale(model))
  ) {
    return(FALSE)
  }
  step <- drm_newton_step_se(list(
    gradient = as.numeric(object$obj$gr(object$opt$par)),
    sdr = object[["sdr"]],
    convergence_covariance = object[["convergence_covariance"]]
  ))
  is.finite(step) && step <= drm_newton_step_se_tol
}

check_fixed_gradient <- function(object, gradient_tolerance) {
  gradient_error <- object[["fixed_gradient_error"]]
  if (!is.null(gradient_error)) {
    return(check_row(
      "fixed_gradient",
      "warning",
      NA_character_,
      paste("Could not evaluate TMB gradient:", gradient_error)
    ))
  }
  if (is.null(object$obj)) {
    return(check_row(
      "fixed_gradient",
      "note",
      NA_character_,
      paste(
        "TMB object was not retained;",
        "refit with drm_control(keep_tmb_object = TRUE) to check fixed gradients."
      )
    ))
  }
  gradient <- drm_check_fixed_gradient_vector(object)
  if (inherits(gradient, "error")) {
    return(check_row(
      "fixed_gradient",
      "warning",
      NA_character_,
      paste("Could not evaluate TMB gradient:", conditionMessage(gradient))
    ))
  }
  if (!all(is.finite(gradient))) {
    return(check_row(
      "fixed_gradient",
      "error",
      NA_character_,
      "At least one fixed-parameter gradient is not finite."
    ))
  }
  max_abs <- max(abs(gradient), 0)
  max_index <- if (length(gradient) > 0L) {
    which.max(abs(gradient))
  } else {
    NA_integer_
  }
  max_component <- fixed_gradient_component_label(object, gradient, max_index)
  ok <- max_abs <= gradient_tolerance
  if (!ok && drm_fixed_gradient_step_passes(object)) {
    return(check_row(
      "fixed_gradient",
      "ok",
      paste0(
        "max=",
        format_check_number(max_abs),
        "; component=",
        max_component
      ),
      paste0(
        "Maximum absolute fixed gradient is > ",
        gradient_tolerance,
        ", but one more Newton step would move no estimate by more than ",
        drm_newton_step_se_tol,
        " standard errors."
      )
    ))
  }
  check_row(
    "fixed_gradient",
    if (ok) "ok" else "warning",
    paste0(
      "max=",
      format_check_number(max_abs),
      "; component=",
      max_component
    ),
    if (ok) {
      paste0(
        "Maximum absolute fixed gradient is <= ",
        gradient_tolerance,
        "; largest component is ",
        max_component,
        "."
      )
    } else {
      paste0(
        "Maximum absolute fixed gradient is > ",
        gradient_tolerance,
        "; largest component is ",
        max_component,
        "."
      )
    }
  )
}

fixed_gradient_component_label <- function(object, gradient, index) {
  if (length(index) != 1L || is.na(index)) {
    return("none")
  }
  labels <- names(object$opt$par)
  if (is.null(labels) || length(labels) != length(gradient)) {
    labels <- names(gradient)
  }
  if (is.null(labels) || length(labels) != length(gradient)) {
    labels <- paste0("par", seq_along(gradient))
  }
  labels[is.na(labels) | !nzchar(labels)] <- paste0(
    "par",
    which(is.na(labels) | !nzchar(labels))
  )
  labels <- disambiguate_duplicate_labels(labels)
  labels[[index]]
}

disambiguate_duplicate_labels <- function(labels) {
  duplicated_labels <- labels %in% labels[duplicated(labels)]
  if (!any(duplicated_labels)) {
    return(labels)
  }
  sequence <- stats::ave(seq_along(labels), labels, FUN = seq_along)
  labels[duplicated_labels] <- paste0(
    labels[duplicated_labels],
    "[",
    sequence[duplicated_labels],
    "]"
  )
  labels
}

check_hessian <- function(object) {
  if (drm_is_mspl(object)) {
    pd_hess <- isTRUE(object$mspl$numerical$hessian_positive_definite)
    return(check_row(
      "hessian_positive_definite",
      if (pd_hess) "ok" else "warning",
      pd_hess,
      if (pd_hess) {
        "The separately evaluated MSPL outer Hessian is positive definite."
      } else {
        "The separately evaluated MSPL outer Hessian is not positive definite."
      }
    ))
  }
  if (is.null(object$sdr)) {
    return(check_row(
      "hessian_positive_definite",
      drm_uncertainty_check_status(object),
      NA_character_,
      paste(
        "Hessian status is unavailable because",
        drm_uncertainty_message(object)
      )
    ))
  }
  pd_hess <- isTRUE(object$sdr$pdHess)
  check_row(
    "hessian_positive_definite",
    if (pd_hess) "ok" else "warning",
    pd_hess,
    if (pd_hess) {
      "sdreport reports a positive-definite Hessian."
    } else {
      "sdreport does not report a positive-definite Hessian."
    }
  )
}

# Minimum eigenvalue and condition number of the fixed-effect Hessian at the
# optimum (drmTMB/DRM.jl issue #569). `check_hessian()` above reports only a
# bare `pdHess` boolean; this row makes "how near-singular" a comparable
# number rather than a yes/no. It is a genuinely different read of the same
# object than TMB's internal pdHess computation -- it is not claimed to be
# numerically identical, only comparable.
#
# THIS ROW NEVER CALLS THE TMB C++ OBJECT. An earlier version evaluated
# `object$obj$he(object$opt$par)` directly. That SEGFAULTED (uncatchable by
# `tryCatch()`, took the whole R session down) on any fit that had been
# through `saveRDS()`/`readRDS()`: the TMB external pointer reads dead on
# entry to `check_drm()` but is REVIVED before this row runs, and the
# revived pointer's AD tape is unusable for `he()` even though `gr()`
# tolerates it. Pointer-liveness is the wrong predicate to guard on (it
# reads live by the time this code runs), so no guard can fix it -- the only
# fix is to never make the call. Measured 2026-09-01/02 (see
# docs/dev-log/after-task/2026-09-01-b2-check-conditioning.md sec 13):
# `object$sdr$cov.fixed` is an already-materialized numeric matrix (no C++
# call at all), present after serialization, and gives the same condition
# number and an algebraically equivalent minimum eigenvalue to six
# significant figures on a well-conditioned fit (measured: cond(H) =
# 2.408905027 vs cond(cov) = 2.408903421; min_eig(H) = 180 vs
# 1/max_eig(cov) = 180.00012). This also closes what was a documented scope
# gap: `obj$he()` has no Laplace support, so this row was a permanent `note`
# with value `NA` for every random-effect or REML fit -- exactly the model
# class the R/Julia parity programme is mostly about. `sdr$cov.fixed` IS
# populated for those fits (measured on a random-intercept fit: 4x4,
# cond = 7.065, implied min_eig(H) = 39.908), so `hessian_conditioning` now
# reports a real number there too.
#
# For an MSPL fit, `hessian_conditioning_row()` still reuses the eigenvalues
# already computed by `drm_mspl_hessian_diagnostics()` (`optimHess()` on the
# unpenalized Laplace objective) -- that path was never the source of the
# crash and is unrelated to `sdr$cov.fixed`.
check_hessian_conditioning <- function(object) {
  if (drm_is_mspl(object)) {
    eig <- object$mspl$numerical$hessian_eigenvalues
    if (is.null(eig) || length(eig) == 0L || !all(is.finite(eig))) {
      return(check_row(
        "hessian_conditioning",
        "note",
        NA_character_,
        "Hessian eigenvalues are unavailable for this MSPL fit."
      ))
    }
    return(hessian_conditioning_row(
      eig,
      "the separately evaluated MSPL outer Hessian (optimHess on the unpenalized Laplace objective)"
    ))
  }
  if (is.null(object$sdr)) {
    return(check_row(
      "hessian_conditioning",
      "note",
      NA_character_,
      paste(
        "Hessian conditioning is unavailable because this fit has no",
        "TMB::sdreport() object: either drm_control(se = FALSE) was used, or",
        "sdreport() failed. If se = TRUE was already in force (the default),",
        "the design is usually rank-deficient: look for a duplicated predictor",
        "column or a factor level with no observations (drmTMB drops unused",
        "levels on entry since the Dinnage audit, Md-E), then refit."
      )
    ))
  }
  cov <- object$sdr$cov.fixed
  if (
    is.null(cov) ||
      !is.matrix(cov) ||
      nrow(cov) == 0L ||
      !all(is.finite(cov))
  ) {
    return(check_row(
      "hessian_conditioning",
      "note",
      NA_character_,
      paste(
        "Hessian conditioning is unavailable because sdr$cov.fixed is",
        "absent, empty, or contains non-finite entries (an incomplete",
        "sdreport() result); inspect sdreport_status and",
        "hessian_positive_definite before interpreting this fit's SEs."
      )
    ))
  }
  hessian_conditioning_cov_row(
    cov,
    "TMB's sdreport() fixed-effect covariance (sdr$cov.fixed), inverted"
  )
}

hessian_conditioning_ill_threshold <- 1e8

# Roundoff floor for TRUSTING the SIGN of `sdr$cov.fixed`'s most extreme
# (algebraically smallest) eigenvalue, in the COVARIANCE's own eigenvalue
# scale -- not the Hessian's. `cov.fixed` is an ordinary already-materialized
# double-precision matrix (TMB's own solve of the Hessian), decomposed here
# with `eigen()`, an ordinary dense symmetric LAPACK eigensolver -- the same
# kind of computation `check_known_v()` elsewhere in this file already
# tolerance-gates with a `sqrt(eps) * scale` floor for exactly this reason
# (backward-stability bounds eigenvalue error by a small multiple of
# `eps * ||matrix||_2` for this class of solver). Re-used here rather than
# the AD-Hessian-specific `eps`-only floor the earlier `obj$he()` version
# used: that floor was calibrated to AD's own (tighter) roundoff behaviour,
# which no longer applies once the matrix in hand is `cov.fixed`, not a
# freshly evaluated AD Hessian.
hessian_conditioning_cov_eps_multiplier <- sqrt(.Machine$double.eps)

# Computes the fixed-effect Hessian's conditioning FROM `sdr$cov.fixed`
# without ever forming or inverting the Hessian directly (no C++ call; see
# the comment above `check_hessian_conditioning()`).
#
# `cov.fixed`'s eigenvalues `mu_i` are the RECIPROCALS of the Hessian's
# eigenvalues (same eigenvectors, `H = cov^{-1}`, `mu_i = 1 / lambda_i`).
# Only the two ALGEBRAIC extremes of `mu` -- `mu_max` and `mu_min` -- can map
# to an extreme (smallest, most negative, or smallest positive) Hessian
# eigenvalue; every intermediate `mu` maps to an unremarkable, non-extreme
# Hessian eigenvalue and is never the one this diagnostic reports. That
# matters because the mapping is NOT scale-symmetric across a sign change:
# when `cov.fixed` has a genuinely negative eigenvalue (an indefinite
# Hessian; `pdHess = FALSE`), `mu_min` -- not `mu_max` -- is the one whose
# reciprocal exposes it, however small that reciprocal is in Hessian-scale
# (e.g. measured: `mu_min = -2.1e11` well beyond the tolerance floor below
# reciprocates to `min_eig(H) = -4.76e-12`, a numerically tiny value that
# would have been misread as roundoff dust had it been tested directly on
# the Hessian scale, exactly the failure this function avoids by testing
# reliability on `mu_min` BEFORE taking its reciprocal, not after).
#
# The reliability test is therefore on `mu_min` itself, at the covariance's
# own scale: only when `|mu_min|` clears `hessian_conditioning_cov_eps_multiplier
# * eps * max(|mu_max|, |mu_min|, 1)` is `mu_min`'s negative sign trusted; a
# `mu_min` at or below that floor is deferred to the ordinary `mu_max`-based
# (well-conditioned/positive-definite) formula, matching the same "unreliable
# sign, defer to ok" reasoning the earlier AD-Hessian version used, just
# anchored to the quantity that actually carries the roundoff here.
hessian_conditioning_cov_row <- function(cov, source) {
  eig_cov <- eigen(
    (cov + t(cov)) / 2,
    symmetric = TRUE,
    only.values = TRUE
  )$values
  mu_max <- max(eig_cov)
  mu_min <- min(eig_cov)
  max_abs_cov <- max(abs(eig_cov))
  min_abs_cov <- min(abs(eig_cov))
  tol_cov <- hessian_conditioning_cov_eps_multiplier *
    max(max_abs_cov, 1)

  mu_min_trusted_negative <- mu_min < -tol_cov
  min_eig <- if (mu_min_trusted_negative) 1 / mu_min else 1 / mu_max
  # Unit-free conditioning (#1251): rescale to the correlation form
  # D^{-1/2} cov D^{-1/2}, so a coefficient's units (e.g. an unscaled
  # predictor next to a log-scale intercept) cannot inflate the number.
  # `min_eig` stays on the raw Hessian scale; the sign test above is raw.
  # The raw condition number is kept when the correlation form is not finite
  # (a non-positive variance, or overflow for an indefinite covariance).
  condition <- if (min_abs_cov <= 0) Inf else max_abs_cov / min_abs_cov
  cor_min_trusted_negative <- FALSE
  diag_cov <- diag(cov)
  if (all(diag_cov > 0)) {
    cor_cov <- stats::cov2cor((cov + t(cov)) / 2)
    if (all(is.finite(cor_cov))) {
      eig_cor <- eigen(cor_cov, symmetric = TRUE, only.values = TRUE)$values
      max_abs_cor <- max(abs(eig_cor))
      min_abs_cor <- min(abs(eig_cor))
      condition <- if (min_abs_cor <= 0) Inf else max_abs_cor / min_abs_cor
      # A negative eigenvalue can sit inside the raw roundoff floor only
      # because another parameter has a large variance. The correlation form
      # shows it, and the absolute ratio alone would read as well conditioned.
      cor_min_trusted_negative <- min(eig_cor) <
        -hessian_conditioning_cov_eps_multiplier * max(max_abs_cor, 1)
    }
  }

  status <- if (mu_min_trusted_negative) {
    "warning"
  } else if (
    cor_min_trusted_negative || condition > hessian_conditioning_ill_threshold
  ) {
    "note"
  } else {
    "ok"
  }

  check_row(
    "hessian_conditioning",
    status,
    paste0(
      "min_eig=",
      format_check_number(min_eig),
      "; cond=",
      format_check_number(condition)
    ),
    paste0(
      "Minimum eigenvalue and condition number of ",
      source,
      ". These are a genuinely different read of the fit's conditioning than ",
      "TMB's internal pdHess flag -- comparable across fits, not claimed to be ",
      "numerically identical to any raw TMB gradient or Hessian quantity. ",
      "The condition number is computed on the correlation form when that is ",
      "finite, so it does not depend on parameter units. ",
      if (identical(status, "warning")) {
        paste(
          "The covariance's own smallest eigenvalue is negative well beyond",
          "the roundoff floor, so the implied minimum Hessian eigenvalue is",
          "trusted as genuinely negative -- matching a non-PD Hessian; treat",
          "standard errors and correlations among the affected parameters as",
          "unreliable."
        )
      } else if (cor_min_trusted_negative) {
        paste(
          "On the correlation form the smallest eigenvalue is clearly",
          "negative, although on the raw scale it is within the roundoff",
          "floor, so the covariance is not positive definite; treat standard",
          "errors and correlations among the affected parameters as",
          "unreliable."
        )
      } else if (identical(status, "note")) {
        paste0(
          "The condition number exceeds ",
          hessian_conditioning_ill_threshold,
          ", signalling a near-flat, weakly identified direction; a clean",
          " pdHess is necessary, not sufficient. Treat standard errors and",
          " correlations among the affected parameters with caution."
        )
      } else {
        "This fit's Hessian conditioning is within the requested threshold."
      }
    )
  )
}

# Reused only by the MSPL path above, whose eigenvalues come directly from
# `drm_mspl_hessian_diagnostics()`'s `optimHess()` call (a Hessian evaluated
# once at fit time and stored, not `obj$he()`), so it is unaffected by, and
# not part of, the `obj$he()` removal described above.
hessian_conditioning_eps_multiplier <- 100

hessian_conditioning_row <- function(eig, source) {
  min_eig <- min(eig)
  max_abs_eig <- max(abs(eig))
  tol <- hessian_conditioning_eps_multiplier *
    .Machine$double.eps *
    max(max_abs_eig, 1)

  # Three regimes, in order of how much the sign/magnitude of `min_eig` can
  # be trusted:
  # 1. `min_eig < -tol`: robustly, resolvably negative -- the same signal as
  #    a non-PD Hessian, so it is a "warning" like `check_hessian()`.
  # 2. `abs(min_eig) <= tol`: at the roundoff floor. Its sign is not
  #    trustworthy and any condition number computed by dividing by it would
  #    itself be roundoff-dominated. Reported as "ok": `pdHess` already
  #    covers whether TMB itself judged this fit positive-definite, and
  #    fabricating a numerically unstable condition number here would be
  #    decoration, not signal.
  # 3. `min_eig > tol`: resolvably positive. A positive but ill-conditioned
  #    Hessian is a different, milder signal than case 1: a near-flat,
  #    weakly identified direction (the same phenomenon
  #    `check_standard_errors_inflated()` reports as a "note" despite
  #    `pdHess = TRUE`, e.g. a poorly identified Student-t `nu`), so it is a
  #    "note" and does not flip the fit's overall `ok` status.
  if (min_eig < -tol) {
    status <- "warning"
    condition <- Inf
  } else if (abs(min_eig) <= tol) {
    status <- "ok"
    condition <- max_abs_eig / max(abs(min_eig), .Machine$double.eps)
  } else {
    condition <- max_abs_eig / min_eig
    status <- if (condition > hessian_conditioning_ill_threshold) {
      "note"
    } else {
      "ok"
    }
  }

  check_row(
    "hessian_conditioning",
    status,
    paste0(
      "min_eig=",
      format_check_number(min_eig),
      "; cond=",
      format_check_number(condition)
    ),
    paste0(
      "Minimum eigenvalue and condition number of ",
      source,
      ". These are a genuinely different read of the fit's conditioning than ",
      "TMB's internal pdHess flag -- comparable across fits, not claimed to be ",
      "numerically identical to any raw TMB gradient or Hessian quantity. ",
      if (identical(status, "warning")) {
        paste(
          "The minimum eigenvalue is negative well beyond the roundoff",
          "floor, matching a non-PD Hessian; treat standard errors and",
          "correlations among the affected parameters as unreliable."
        )
      } else if (abs(min_eig) <= tol) {
        paste0(
          "The minimum eigenvalue is within a machine-epsilon-scaled floor ",
          "of zero (|min_eig| <= ",
          format_check_number(tol),
          "); its sign and any condition number computed from it are not ",
          "reliable, so this is reported as ok and defers to pdHess."
        )
      } else if (identical(status, "note")) {
        paste0(
          "The condition number exceeds ",
          hessian_conditioning_ill_threshold,
          " with a resolvably positive minimum eigenvalue, signalling a ",
          "near-flat, weakly identified direction; a clean pdHess is ",
          "necessary, not sufficient. Treat standard errors and correlations ",
          "among the affected parameters with caution."
        )
      } else {
        "This fit's Hessian conditioning is within the requested threshold."
      }
    )
  )
}

check_sdreport_status <- function(object) {
  status <- drm_uncertainty_status(object)
  check_row(
    "sdreport_status",
    switch(
      status,
      ok = "ok",
      skipped = "note",
      unsupported = "note",
      failed = "warning",
      "warning"
    ),
    status,
    drm_uncertainty_message(object)
  )
}

# Covariance read by the convergence and standard-error checks. Temporal fits
# trim vcov() to the mean coefficients (the only Wald target they expose), so
# reading vcov() there would hide a pathological sigma, SD, or persistence
# direction. For temporal fits the checks read the full fixed-parameter
# covariance from sdreport() instead, with unique row names.
drm_check_covariance <- function(object) {
  # OU fits refuse vcov() by design (Wald inference is deferred); only that
  # call is skipped, and the same full covariance feeds the checks.
  if (!drm_has_temporal_mu(object)) {
    return(drm_vcov_allow_nan(object))
  }
  cov_fixed <- drm_sdreport_cov_fixed(object)
  labels <- make.unique(names(object$opt$par), sep = "_")
  if (length(labels) == nrow(cov_fixed)) {
    dimnames(cov_fixed) <- list(labels, labels)
  }
  cov_fixed
}

check_standard_errors_finite <- function(object) {
  vcov <- tryCatch(drm_check_covariance(object), error = function(e) e)
  if (inherits(vcov, "error")) {
    return(check_row(
      "standard_errors_finite",
      drm_uncertainty_check_status(object),
      NA_character_,
      paste(
        "Could not extract fixed-effect standard errors:",
        conditionMessage(vcov)
      )
    ))
  }

  if (nrow(vcov) == 0L && length(coefficient_labels(object)) == 0L) {
    return(check_row(
      "standard_errors_finite",
      "ok",
      "n=0",
      "The model has no fixed-effect coefficient, so there is no fixed-effect standard error to check."
    ))
  }

  variances <- diag(vcov)
  standard_errors <- rep(NA_real_, length(variances))
  non_negative <- is.finite(variances) & variances >= 0
  standard_errors[non_negative] <- sqrt(variances[non_negative])
  ok <- length(standard_errors) > 0L &&
    all(is.finite(standard_errors)) &&
    all(variances >= 0)
  # NA by design for a sigma coefficient at the nbinom2 Poisson limit (#1535).
  at_limit <- which(startsWith(rownames(vcov), "sigma:"))[
    drm_nb2_poisson_limit_design(object)$undetermined
  ]
  only_limit <- length(at_limit) > 0L &&
    all(is.finite(standard_errors[-at_limit]))
  finite_standard_errors <- standard_errors[is.finite(standard_errors)]
  value <- if (length(finite_standard_errors) == 0L) {
    NA_character_
  } else {
    paste0(
      "range=[",
      format_check_number(min(finite_standard_errors)),
      ",",
      format_check_number(max(finite_standard_errors)),
      "]"
    )
  }

  check_row(
    "standard_errors_finite",
    if (ok) "ok" else if (only_limit) "note" else "warning",
    value,
    if (ok) {
      "All fixed-effect standard errors are finite."
    } else if (only_limit) {
      "A `sigma` coefficient at the Poisson limit of `nbinom2()` has no standard error, because the likelihood is flat there; see ?convergence_status. All other fixed-effect standard errors are finite."
    } else {
      "At least one fixed-effect standard error is non-finite; inspect Hessian status, identifiability, and model scaling."
    }
  )
}

# Flag a finite-but-pathological standard error on a fit that TMB reports as
# converged with a positive-definite Hessian (issue #19; A. Mizuno's point 6). A
# clean `pdHess` is necessary, not sufficient: a near-flat, weakly identified
# direction (typically a correlation or SD running to a boundary) leaves the
# numerical Hessian barely positive-definite while the Wald SE explodes. A
# parameter is flagged only when its SE is BOTH absolutely large AND vastly
# larger than the typical parameter's SE, so ordinary well-identified fits do not
# trip it. Non-finite SEs and a non-positive-definite Hessian are owned by
# `check_standard_errors_finite` and `check_hessian`, so this check defers when
# those already carry the signal.
inflated_standard_error_floor <- drm_twin_inflated_se_floor
inflated_standard_error_ratio <- drm_twin_inflated_se_ratio

# Per-coefficient SE reference scale from vcov row labels "<dpar>:<term>":
# sd(y) for identity-link location terms (mu, mu1, mu2), 1 otherwise.
drm_se_reference_scales <- function(object, labels) {
  if (is.null(labels)) {
    return(1)
  }
  dpar <- sub(":.*$", "", labels)
  # Temporal fits label the full covariance with raw TMB names ("beta_mu",
  # "beta_mu_1", ...; see drm_check_covariance()).
  dpar <- sub("^beta_(mu[12]?)(_[0-9]+)?$", "\\1", dpar)
  vapply(
    dpar,
    function(d) drm_re_sd_reference_scale(object, d),
    numeric(1),
    USE.NAMES = FALSE
  )
}

# Map from the coefficients of one design block to coefficients that do not
# depend on the origin or the units of any design column (twin rule 8,
# docs/design/278-twin-convergence-status.md). With `lo_j`, `hi_j`, `m_j` and
# `s_j` the smallest value, the largest value, the mean and the standard
# deviation (divisor n) of column j:
#   a varying column (hi_j > lo_j):      gamma_j = u_j * beta_j, with
#     u_j = hi_j - lo_j when the column holds two or three distinct values (an
#     indicator, or a sum, Helmert or polynomial contrast of a three-level
#     factor), and u_j = s_j otherwise;
#   the first constant, non-zero column k (the intercept), if there is one:
#     gamma_k = lo_k * beta_k + sum over varying j of m_j * beta_j,
#     the linear predictor at the mean of every varying column;
#   any other column: unchanged.
# A 0/1 indicator has u_j = 1 and a standardised predictor has u_j = 1 (up to
# the n - 1 divisor), so their coefficients are unchanged, and without
# varying columns the intercept is unchanged.
drm_predictor_free_map <- function(X) {
  p <- ncol(X)
  A <- diag(p)
  lo <- apply(X, 2L, min)
  hi <- apply(X, 2L, max)
  if (!all(is.finite(lo)) || !all(is.finite(hi))) {
    return(A)
  }
  varying <- which(hi > lo)
  constant <- which(hi == lo & lo != 0)
  means <- colMeans(X)
  for (j in varying) {
    x <- X[, j]
    few_valued <- length(unique(x)) <= 3L
    A[j, j] <- if (few_valued) {
      hi[[j]] - lo[[j]]
    } else {
      sqrt(mean((x - means[[j]])^2))
    }
  }
  if (length(constant) > 0L) {
    k <- constant[[1L]]
    A[k, k] <- lo[[k]]
    A[k, varying] <- means[varying]
  }
  A
}

# Variances used by the inflated-SE rule: diag(A V A') block by block, with A
# from drm_predictor_free_map(). A block whose design or covariance rows
# cannot be matched keeps its ordinary variances.
drm_predictor_free_variances <- function(object, vcov) {
  variances <- diag(vcov)
  labels <- rownames(vcov)
  designs <- object$model$X
  if (is.null(labels) || !is.list(designs) || is.null(names(designs))) {
    return(variances)
  }
  for (dpar in names(designs)) {
    X <- designs[[dpar]]
    if (
      !is.matrix(X) || !is.numeric(X) || nrow(X) == 0L || ncol(X) == 0L ||
        is.null(colnames(X))
    ) {
      next
    }
    rows <- match(paste0(dpar, ":", colnames(X)), labels)
    if (anyNA(rows) || anyDuplicated(rows) > 0L) {
      next
    }
    block <- vcov[rows, rows, drop = FALSE]
    if (!all(is.finite(block))) {
      next
    }
    A <- drm_predictor_free_map(X)
    variances[rows] <- rowSums((A %*% block) * A)
  }
  variances
}

check_standard_errors_inflated <- function(object) {
  if (is.null(object$sdr) || !isTRUE(object$sdr$pdHess)) {
    return(NULL)
  }
  vcov <- tryCatch(drm_check_covariance(object), error = function(e) NULL)
  if (is.null(vcov) || !is.matrix(vcov) || nrow(vcov) == 0L) {
    return(NULL)
  }
  variances <- drm_predictor_free_variances(object, vcov)
  standard_errors <- rep(NA_real_, length(variances))
  non_negative <- is.finite(variances) & variances >= 0
  standard_errors[non_negative] <- sqrt(variances[non_negative])
  standard_errors <- standard_errors /
    drm_se_reference_scales(object, rownames(vcov))
  finite_standard_errors <- standard_errors[is.finite(standard_errors)]
  if (length(finite_standard_errors) == 0L) {
    return(NULL)
  }
  reference_se <- finite_standard_errors[
    finite_standard_errors < inflated_standard_error_floor
  ]
  # With no SE below the floor there is nothing sound to compare with: every
  # coefficient is flagged. (The earlier fallback compared with the smallest
  # SE, which can never flag a lone coefficient and let complete separation
  # read "converged".)
  if (length(reference_se) == 0L) {
    median_se <- min(finite_standard_errors)
    inflated <- is.finite(standard_errors)
  } else {
    median_se <- stats::median(reference_se)
    inflated <- is.finite(standard_errors) &
      standard_errors >= inflated_standard_error_floor &
      standard_errors >= inflated_standard_error_ratio * median_se
  }
  n_inflated <- sum(inflated)
  param_names <- rownames(vcov)
  if (is.null(param_names)) {
    param_names <- paste0("par", seq_along(standard_errors))
  }
  check_row(
    "standard_errors_inflated",
    if (n_inflated > 0L) "note" else "ok",
    paste0(
      "n_inflated=",
      n_inflated,
      "; max_se=",
      format_check_number(max(finite_standard_errors)),
      "; reference_median=",
      format_check_number(median_se),
      if (n_inflated > 0L) {
        paste0("; example=", param_names[which(inflated)[[1L]]])
      } else {
        ""
      }
    ),
    if (n_inflated > 0L) {
      paste(
        "At least one standard error is finite but extremely large despite a",
        "positive-definite Hessian (pdHess = TRUE), which signals a near-flat,",
        "weakly identified direction the Hessian did not resolve -- often a",
        "correlation or SD running to a boundary. Confirm with a likelihood",
        "profile (profile()) and consider a simpler model before interpreting",
        "the affected parameter; a clean Hessian is necessary, not sufficient."
      )
    } else {
      "No fixed-effect standard error is inflated relative to the others."
    }
  )
}

check_weakly_identified_fixed_effects <- function(object) {
  row <- check_standard_errors_inflated(object)
  if (is.null(row) || !grepl("n_inflated=[1-9]", row$value, perl = TRUE)) {
    return(NULL)
  }
  check_row(
    "weakly_identified_fixed_effects",
    "warning",
    row$value,
    paste(
      "At least one fixed-effect standard error is pathologically large",
      "relative to the reference scale; the fit is not identified enough for",
      "plain is_converged() to read TRUE and multi_start cannot clear this."
    )
  )
}

check_convergence_status <- function(object) {
  status <- convergence_status(object)
  check_row(
    "convergence_status",
    switch(
      status,
      converged = "ok",
      not_converged = "warning",
      boundary = "warning",
      degenerate = "warning",
      "note"
    ),
    status,
    switch(
      status,
      converged = paste(
        "Optimizer convergence and uncertainty diagnostics are consistent with",
        "a proper interior optimum."
      ),
      not_converged = paste(
        "The optimizer did not finish, the log-likelihood is not finite, or",
        "the Newton step is above 1e-3 standard errors.",
        "is_converged() and converged() are FALSE."
      ),
      boundary = paste(
        "The optimizer finished but variance-component, random-effect correlation,",
        "residual-correlation, Heywood (collapsed residual SD), temporal or",
        "dispersion parameters are at or close to the limit of their range;",
        "the Hessian was not consulted. See",
        "convergence_info()$boundary_params. The estimate is valid but is",
        "not counted as an interior optimum, so is_converged() is FALSE."
      ),
      degenerate = paste(
        "The optimizer reported success, but the curvature or identification",
        "diagnostics are not sufficient for an interior optimum. For prior",
        "fits, the gradient and covariance must also be available.",
        "is_converged() and converged() are FALSE."
      ),
      "Convergence status could not be classified."
    )
  )
}

observations_per_parameter_threshold <- 10

check_observations_per_parameter <- function(object) {
  n_obs <- object$nobs
  n_par <- object$df
  if (
    is.null(n_obs) ||
      is.null(n_par) ||
      length(n_obs) != 1L ||
      length(n_par) != 1L ||
      !is.finite(n_obs) ||
      !is.finite(n_par) ||
      n_par <= 0
  ) {
    return(NULL)
  }
  ratio <- n_obs / n_par
  low <- ratio < observations_per_parameter_threshold
  check_row(
    "observations_per_parameter",
    if (low) "note" else "ok",
    paste0(
      "n_obs=",
      n_obs,
      "; n_par=",
      n_par,
      "; ratio=",
      format_check_number(ratio)
    ),
    if (low) {
      # #1469: with so few observations per parameter the likelihood can have
      # two maxima, and a single start can stop on the lower one with status
      # "converged". Point at multi_start unless it was already used.
      multi_start_used <- isTRUE(object$control$multi_start > 1L)
      paste(
        "Fewer than",
        observations_per_parameter_threshold,
        "observations per estimated parameter; the diagnostic board does not",
        "become more cautious automatically at small n, so inspect effect",
        "sizes and uncertainty before interpreting tests.",
        if (!multi_start_used) {
          paste(
            "The likelihood can also be multimodal at this size; refit with",
            "drm_control(multi_start = 10) and compare the logLik values."
          )
        }
      )
    } else {
      paste(
        "Observations per estimated parameter are at or above the small-sample",
        "note threshold (",
        observations_per_parameter_threshold,
        ").",
        sep = ""
      )
    }
  )
}

fixed_effect_collinearity_threshold <- 0.99

check_fixed_effect_design_collinearity <- function(
  object,
  r_threshold = fixed_effect_collinearity_threshold
) {
  X <- object$model$X
  if (is.null(X) || length(X) == 0L) {
    return(NULL)
  }
  max_abs_r <- NA_real_
  example <- NA_character_
  for (block in X) {
    if (
      is.null(block) ||
        (!is.matrix(block) && !inherits(block, "Matrix"))
    ) {
      next
    }
    cols <- colnames(block)
    if (is.null(cols)) {
      cols <- paste0("col", seq_len(ncol(block)))
    }
    numeric_cols <- which(vapply(
      seq_len(ncol(block)),
      function(j) {
        xj <- block[, j, drop = TRUE]
        is.numeric(xj) && stats::var(xj, na.rm = TRUE) > 0
      },
      logical(1L)
    ))
    if (length(numeric_cols) < 2L) {
      next
    }
    for (i in seq_len(length(numeric_cols) - 1L)) {
      for (j in (i + 1L):length(numeric_cols)) {
        ci <- numeric_cols[[i]]
        cj <- numeric_cols[[j]]
        r <- stats::cor(block[, ci], block[, cj], use = "complete.obs")
        if (!is.finite(r)) {
          next
        }
        abs_r <- abs(r)
        if (!is.finite(max_abs_r) || abs_r > max_abs_r) {
          max_abs_r <- abs_r
          example <- paste0(cols[[ci]], "~", cols[[cj]])
        }
      }
    }
  }
  if (!is.finite(max_abs_r)) {
    return(NULL)
  }
  high <- max_abs_r > r_threshold
  check_row(
    "fixed_effect_collinearity",
    if (high) "note" else "ok",
    paste0(
      "max_abs_r=",
      format_check_number(max_abs_r),
      if (high) paste0("; pair=", example) else ""
    ),
    if (high) {
      paste(
        "At least one pair of fixed-effect design columns has absolute",
        "correlation above",
        r_threshold,
        "; standard errors may be inflated even when the Hessian is",
        "positive-definite."
      )
    } else {
      "No fixed-effect design column pair exceeds the collinearity note threshold."
    }
  )
}

check_fixed_effect_rank_deficiency <- function(object) {
  X <- drm_fixed_effect_design_matrices(object)
  if (is.null(X) || length(X) == 0L) {
    return(NULL)
  }
  deficient <- character()
  for (i in seq_along(X)) {
    block <- X[[i]]
    if (
      is.null(block) ||
        (!is.matrix(block) && !inherits(block, "Matrix"))
    ) {
      next
    }
    dims <- dim(block)
    if (is.null(dims) || length(dims) != 2L || dims[[2L]] <= 0L) {
      next
    }
    block_rank <- qr(block, tol = drm_twin_rank_tol)$rank
    if (block_rank < dims[[2L]]) {
      name <- names(X)[[i]]
      if (is.null(name) || !nzchar(name)) {
        name <- paste0("X", i)
      }
      deficient <- c(
        deficient,
        paste0(name, ":rank=", block_rank, "/ncol=", dims[[2L]])
      )
    }
  }
  if (length(deficient) == 0L) {
    return(NULL)
  }
  check_row(
    "fixed_effect_rank_deficiency",
    "warning",
    paste(deficient, collapse = "; "),
    paste(
      "At least one fixed-effect design matrix is rank-deficient;",
      "coefficients and standard errors are not identified even when the",
      "optimizer reports convergence."
    )
  )
}

empty_dropped_groups <- function() {
  data.frame(
    variable = character(),
    n_lost = integer(),
    example = character(),
    stringsAsFactors = FALSE
  )
}

check_fit_input_data <- function(object) {
  keep <- object$model$keep
  if (is.null(keep)) {
    return(NULL)
  }
  data <- object$model$input_data
  if (!is.data.frame(data) || nrow(data) != length(keep)) {
    return(NULL)
  }
  data
}

check_random_grouping_variables <- function(object) {
  random <- object$model$random
  if (!is.list(random)) {
    return(character())
  }
  vars <- character()
  for (block in random) {
    if (is.list(block) && length(block$group_names) > 0L) {
      vars <- c(vars, unique(as.character(block$group_names)))
    }
  }
  unique(vars[nzchar(vars)])
}

check_dropped_group_levels <- function(object) {
  empty <- empty_dropped_groups()
  keep <- object$model$keep
  if (is.null(keep)) {
    return(empty)
  }
  data <- check_fit_input_data(object)
  if (is.null(data)) {
    return(empty)
  }
  vars <- check_random_grouping_variables(object)
  if (length(vars) == 0L) {
    return(empty)
  }
  rows <- list()
  for (var in vars) {
    if (!var %in% names(data)) {
      next
    }
    g <- data[[var]]
    if (all(is.na(g))) {
      next
    }
    levels <- if (is.factor(g)) {
      levels(g)
    } else {
      unique(as.character(g[!is.na(g)]))
    }
    lost <- character()
    for (le in levels) {
      rows_le <- which(!is.na(g) & as.character(g) == le)
      if (length(rows_le) == 0L) {
        next
      }
      if (!any(keep[rows_le])) {
        lost <- c(lost, le)
      }
    }
    if (length(lost) > 0L) {
      rows[[length(rows) + 1L]] <- data.frame(
        variable = var,
        n_lost = length(lost),
        example = lost[[1L]],
        stringsAsFactors = FALSE
      )
    }
  }
  if (length(rows) == 0L) {
    return(empty)
  }
  do.call(rbind, rows)
}

check_dropped_rows <- function(object) {
  keep <- object$model$keep
  if (is.null(keep)) {
    return(check_row(
      "dropped_rows",
      "note",
      NA_character_,
      "Original row filter is not stored on this fit."
    ))
  }
  dropped <- sum(!keep)
  dropped_groups <- check_dropped_group_levels(object)
  n_groups_lost <- if (nrow(dropped_groups) > 0L) {
    sum(dropped_groups$n_lost)
  } else {
    0L
  }
  group_value <- if (n_groups_lost > 0L) {
    paste0("; groups_lost=", n_groups_lost)
  } else {
    ""
  }
  group_message <- if (n_groups_lost > 0L) {
    first <- dropped_groups[1L, , drop = FALSE]
    paste0(
      " At least one grouping variable lost every row for one or more levels: ",
      first$variable[[1L]],
      " lost ",
      first$n_lost[[1L]],
      " level",
      if (first$n_lost[[1L]] == 1L) "" else "s",
      if (nzchar(first$example[[1L]])) paste0(" (for example ", first$example[[1L]], ")") else "",
      "."
    )
  } else {
    ""
  }
  check_row(
    "dropped_rows",
    if (dropped == 0L && n_groups_lost == 0L) "ok" else "note",
    paste0("nobs=", object$nobs, "; dropped=", dropped, group_value),
    if (dropped == 0L && n_groups_lost == 0L) {
      "No rows were dropped by model-frame or known-covariance filtering."
    } else {
      paste0(
        "Rows were dropped by complete-case or known-covariance filtering.",
        group_message
      )
    }
  )
}

check_gaussian_aggregation <- function(object) {
  aggregation <- if (is.list(object$model$aggregation)) {
    object$model$aggregation$gaussian
  } else {
    NULL
  }
  summary <- drm_gaussian_aggregation_summary(aggregation)
  if (is.null(summary)) {
    return(NULL)
  }
  row <- summary[1L, , drop = FALSE]
  ratio <- row$compression_ratio[[1L]]
  check_row(
    "gaussian_aggregation",
    if (ratio > 1) "ok" else "note",
    paste0(
      "original_rows=",
      row$original_rows[[1L]],
      "; aggregation_cells=",
      row$aggregation_cells[[1L]],
      "; compression_ratio=",
      format_check_number(ratio),
      "; largest_cell_n=",
      row$largest_cell_n[[1L]]
    ),
    if (ratio > 1) {
      "Gaussian aggregation compressed repeated fixed-effect likelihood rows before TMB optimization."
    } else {
      "Gaussian aggregation was enabled, but no fixed-effect likelihood rows were collapsed."
    }
  )
}

check_scale_positive <- function(object) {
  scale_values <- tryCatch(stats::sigma(object), error = function(e) e)
  if (inherits(scale_values, "error")) {
    return(check_row(
      "positive_scale",
      "warning",
      NA_character_,
      paste("Could not extract scale values:", conditionMessage(scale_values))
    ))
  }
  scale_values <- unlist(scale_values, use.names = FALSE)
  ok <- length(scale_values) > 0L &&
    all(is.finite(scale_values)) &&
    all(scale_values > 0)
  check_row(
    "positive_scale",
    if (ok) "ok" else "error",
    paste0("min=", format_check_number(min(scale_values, na.rm = TRUE))),
    if (ok) {
      "All fitted scale values are finite and positive."
    } else {
      "At least one fitted scale value is non-positive or non-finite."
    }
  )
}

check_random_effect_sd_boundary <- function(object, sd_boundary) {
  sd_values <- unlist(object$sdpars, use.names = TRUE)
  if (length(sd_values) == 0L) {
    return(NULL)
  }
  if (is.null(names(sd_values))) {
    names(sd_values) <- paste0("sd", seq_along(sd_values))
  }
  missing_names <- !nzchar(names(sd_values)) | is.na(names(sd_values))
  names(sd_values)[missing_names] <- paste0("sd", which(missing_names))

  ok <- all(is.finite(sd_values)) && all(sd_values > 0)
  if (!ok) {
    return(check_row(
      "random_effect_sd_boundary",
      "error",
      NA_character_,
      "At least one fitted random-effect standard deviation is non-positive or non-finite."
    ))
  }

  # Unit-free: identity-link location SDs are compared as a fraction of their
  # own response SD (other SDs are already on the link scale), so the cut-off
  # does not change with the units of y, y1, or y2 (drmTMB #1751; Refs #2211).
  sdpars_names <- names(object$sdpars)
  sd_scale <- unlist(
    lapply(seq_along(object$sdpars), function(i) {
      dpar <- if (!is.null(sdpars_names)) sdpars_names[[i]] else ""
      if (is.na(dpar)) {
        dpar <- ""
      }
      drm_re_sd_reference_scales(object, dpar, object$sdpars[[i]])
    }),
    use.names = FALSE
  )
  if (length(sd_scale) == length(sd_values)) {
    sd_values <- sd_values / sd_scale
  }
  min_index <- which.min(sd_values)
  min_value <- sd_values[[min_index]]
  min_name <- names(sd_values)[[min_index]]
  near_boundary <- min_value < sd_boundary

  check_row(
    "random_effect_sd_boundary",
    if (near_boundary) "warning" else "ok",
    paste0(
      "min=",
      format_check_number(min_value),
      "; boundary=",
      format_check_number(sd_boundary),
      "; term=",
      min_name
    ),
    if (near_boundary) {
      "At least one fitted random-effect standard deviation is near the lower boundary at zero."
    } else {
      "All fitted random-effect standard deviations are finite, positive, and above the requested lower-boundary warning threshold."
    }
  )
}

# `check_drm()` reads the FIT. Interval reliability is a different question and
# this function does not answer it: a random-effect SD estimate can sit well
# above `sd_boundary` -- clearing every check above -- while `confint()` still
# warns that the interval for that same target reaches a variance boundary,
# because the profile discovers the bound while profiling and the percentile
# bootstrap discovers it in the resamples. Measured on a 10-group Gaussian fit:
# SD estimate 0.1936 (comfortably clear of the 1e-4 threshold, every check ok)
# with 43% of bootstrap draws on the bound and a profile boundary warning.
#
# Left silent, that all-clear reads as permission to report the interval. This
# row makes the gate the documentation tells users to run state the limit of its
# own scope rather than imply coverage it never assessed. It deliberately
# invents no threshold and re-fits nothing.
check_interval_reliability_scope <- function(object) {
  sd_values <- unlist(object$sdpars, use.names = TRUE)
  if (length(sd_values) == 0L) {
    return(NULL)
  }
  n_targets <- length(sd_values)
  check_row(
    "interval_reliability_scope",
    "note",
    paste0("sd_targets=", n_targets, "; assessed_here=0"),
    paste0(
      "This fit has ",
      n_targets,
      " random-effect standard-deviation target",
      if (n_targets == 1L) "" else "s",
      ". `check_drm()` assesses the fit, not interval reliability: a target can pass every check above and still return an interval that `confint()` warns about at a variance boundary. Before reporting an interval, call `confint()` and read `conf.status` and any boundary warning."
    )
  )
}

# Temporal parameters can run to an interpretability boundary while the
# optimizer, Hessian and standard errors all look regular: the residual SD can
# collapse into the temporal process, an OU decay can run to zero (the process
# becomes a per-series constant) or to infinity relative to the sampling gaps
# (white noise), and AR1 persistence can run to +/-1. None of these is a
# variance-component SD, so check_random_effect_sd_boundary() never sees them.
# Thresholds are relative to the data: residual sigma below 1e-3 of the
# response SD; OU decay * longest within-series span below 1e-4 (correlation
# above 0.9999 at every observed lag) or decay * shortest positive gap above
# 30 (correlation below 1e-13 at every observed lag); |AR1 phi| above 0.999.
temporal_boundary_thresholds <- list(
  sigma_ratio = 1e-3,
  decay_span = 1e-4,
  decay_gap = 30,
  ar1_phi = 0.999
)

drm_temporal_boundary_findings <- function(object) {
  temporal <- object$model$structured$temporal_mu
  limits <- temporal_boundary_thresholds
  found <- character()
  sigma_value <- tryCatch(
    as.numeric(stats::sigma(object))[[1L]],
    error = function(e) NA_real_
  )
  response_sd <- stats::sd(object$model$y, na.rm = TRUE)
  if (is.finite(sigma_value) && is.finite(response_sd) && response_sd > 0 &&
      sigma_value / response_sd < limits$sigma_ratio) {
    found <- c(found, paste0(
      "sigma_ratio=", format_check_number(sigma_value / response_sd)
    ))
  }
  if (identical(temporal$structure, "ou")) {
    decay <- unname(object$decaypars$temporal[[1L]])
    gap <- as.numeric(temporal$gap)
    starts <- temporal$series_start0 + 1L
    spans <- vapply(seq_len(length(starts) - 1L), function(i) {
      idx <- seq.int(starts[[i]], starts[[i + 1L]] - 1L)
      sum(gap[idx[-1L]])
    }, numeric(1L))
    positive <- gap[gap > 0]
    if (is.finite(decay) && length(spans) > 0L &&
        decay * max(spans) < limits$decay_span) {
      found <- c(found, paste0(
        "decay_x_max_span=", format_check_number(decay * max(spans))
      ))
    }
    if (is.finite(decay) && length(positive) > 0L &&
        decay * min(positive) > limits$decay_gap) {
      found <- c(found, paste0(
        "decay_x_min_gap=", format_check_number(decay * min(positive))
      ))
    }
  }
  if (identical(temporal$structure, "ar1")) {
    phi <- unname(object$corpars$temporal[[1L]])
    if (is.finite(phi) && abs(phi) > limits$ar1_phi) {
      found <- c(found, paste0("phi=", format_check_number(phi)))
    }
  }
  found
}

check_temporal_boundary <- function(object) {
  if (!drm_has_temporal_mu(object)) {
    return(NULL)
  }
  found <- drm_temporal_boundary_findings(object)
  if (length(found) == 0L) {
    return(check_row(
      "temporal_boundary",
      "ok",
      NA_character_,
      "Residual sigma and the temporal persistence or decay are away from their boundaries."
    ))
  }
  check_row(
    "temporal_boundary",
    "warning",
    paste(found, collapse = "; "),
    paste(
      "A temporal parameter is at an interpretability boundary:",
      "sigma_ratio means the residual SD collapsed into the temporal process;",
      "decay_x_max_span means OU correlation is ~1 at every observed lag",
      "(a per-series constant); decay_x_min_gap means OU correlation is ~0 at",
      "every observed lag (white noise); phi means AR1 persistence is at +/-1.",
      "Do not read the variance components separately; collect more series or",
      "occasions, or fit a simpler temporal model."
    )
  )
}

# The Hessian row tells users whether the fitted objective is locally regular.
# This row states the separate public temporal-inference consequence without
# changing point-estimate diagnostics or inventing a boundary threshold. A
# positive-definite AR1 Hessian is sufficient for that fit's existing mean-only
# Wald method, but not a general coverage claim. OU keeps that Wald route
# deferred; it exposes fixed-effect likelihood profiles through the separately
# labelled temporal_mean_profile row below.
check_temporal_mean_wald <- function(object) {
  if (!drm_has_temporal_mu(object)) {
    return(NULL)
  }
  structure <- object$model$structured$temporal_mu$structure
  if (identical(structure, "ou")) {
    return(check_row(
      "temporal_mean_wald",
      "note",
      "unavailable; reason=calibration_deferred",
      "OU mean-coefficient Wald intervals are intentionally unavailable while the inherited AR1 calibration prerequisite remains unresolved."
    ))
  }
  if (identical(structure, "homtoep")) {
    return(check_row(
      "temporal_mean_wald",
      "note",
      "unavailable; reason=toeplitz_calibration_deferred",
      "Homogeneous Toeplitz mean-coefficient Wald intervals remain unavailable. Fixed-mean likelihood profiles are qualified in the retained primary cells; Wald covariance remains unavailable."
    ))
  }
  covariance_ready <- identical(drm_uncertainty_status(object), "ok") &&
    !is.null(object$sdr) && isTRUE(object$sdr$pdHess)
  if (!covariance_ready) {
    return(check_row(
      "temporal_mean_wald",
      "warning",
      "unavailable; reason=full_hessian",
      "Temporal AR1 mean-coefficient Wald intervals are unavailable because the full observed marginal-likelihood Hessian is not positive definite or its covariance is unavailable. Inspect variance-boundary and optimizer diagnostics before interpreting intervals."
    ))
  }
  check_row(
    "temporal_mean_wald",
    "note",
    "available_for_this_fit; calibration=unqualified",
    "Temporal AR1 mean-coefficient Wald intervals are available for this fit. Their general coverage calibration remains unresolved; do not treat this fit-level status as a coverage claim."
  )
}

check_temporal_mean_profile <- function(object) {
  if (!drm_has_temporal_mu(object)) {
    return(NULL)
  }
  structure <- toupper(object$model$structured$temporal_mu$structure)
  if (is.null(object$obj)) {
    return(check_row(
      "temporal_mean_profile",
      "warning",
      "unavailable; reason=tmb_object_missing",
      "Temporal mean-coefficient profile intervals require the retained TMB object. Refit with drm_control(keep_tmb_object = TRUE)."
    ))
  }
  hessian_regular <- identical(drm_uncertainty_status(object), "ok") &&
    !is.null(object$sdr) && isTRUE(object$sdr$pdHess)
  if (!hessian_regular) {
    return(check_row(
      "temporal_mean_profile",
      "warning",
      "available_with_caution; reason=base_hessian_non_pd",
      "Temporal mean-coefficient profile intervals can be finite, but the fitted full observed Hessian is not positive definite. Treat the fitted likelihood as locally irregular; inspect the profile curve and do not treat the interval as coverage-calibrated."
    ))
  }
  calibration <- if (identical(structure, "HOMTOEP")) {
    "qualified_primary_cells"
  } else {
    "unqualified"
  }
  qualification_note <- if (identical(structure, "HOMTOEP")) {
    "A retained 4,000-fit campaign qualified mean-coefficient profile intervals in its three predeclared 80-series, six-occasion primary cells; this fit-level status does not extend that result to other panel designs."
  } else {
    "Their general coverage calibration remains unresolved; do not treat this fit-level status as a coverage claim."
  }
  check_row(
    "temporal_mean_profile",
    "note",
    paste0("available_for_this_fit; calibration=", calibration),
    paste("Temporal mean-coefficient profile intervals are available for this fit.", qualification_note)
  )
}

check_rho12_boundary <- function(object, rho_boundary) {
  if (
    !object$model$model_type %in%
      c("biv_gaussian", "biv_lognormal", "biv_student")
  ) {
    return(NULL)
  }
  rho <- rho12(object)
  max_abs <- max(abs(rho), 0)
  ok <- all(is.finite(rho)) && max_abs <= rho_boundary
  check_row(
    "rho12_boundary",
    if (ok) "ok" else "warning",
    format_check_number(max_abs),
    if (ok) {
      paste0(
        "All fitted residual correlations have absolute value <= ",
        rho_boundary,
        "."
      )
    } else {
      paste0(
        "At least one fitted residual correlation is close to +/-1 using boundary ",
        rho_boundary,
        ". A profile interval for residual rho12 at this boundary is usually identical to Wald; read conf.status on confint()."
      )
    }
  )
}

check_tweedie_eta_nu_cap <- function(object) {
  if (!identical(object$model$model_type, "tweedie")) {
    return(NULL)
  }
  report <- tryCatch(
    object$obj$report(object$tmb_state$last.par.best),
    error = function(e) NULL
  )
  if (is.null(report)) {
    return(check_row(
      "tweedie_eta_nu_cap",
      "note",
      NA,
      "Cannot check the Tweedie nu link clamp without the TMB object (keep_tmb_object = FALSE)."
    ))
  }
  info <- drm_tweedie_eta_nu_cap_active(report)
  band <- drm_tweedie_eta_nu_softclamp_bounds()
  if (is.null(info)) {
    return(check_row(
      "tweedie_eta_nu_cap",
      "ok",
      NA,
      sprintf(
        "The Tweedie nu logit predictor lies inside [%.0f, %.0f] at the optimum.",
        band[["lo"]],
        band[["hi"]]
      )
    ))
  }
  check_row(
    "tweedie_eta_nu_cap",
    "warning",
    format_check_number(info$value),
    sprintf(
      paste(
        "The fitted Tweedie nu link predictor reached %.2f, outside the identity band",
        "[%.0f, %.0f]; the likelihood used the saturated soft clamp and the fit may have",
        "converged on an artificial boundary. Treat nu estimates and intervals with caution."
      ),
      info$value,
      band[["lo"]],
      band[["hi"]]
    )
  )
}

# Flag-only (#1273): a beta-binomial fit with an intercept-only sigma that is
# near the binomial limit (log sigma -> -Inf), where engines can stop at
# different points. The extra-binomial variance factor is about
# (trials - 1) * sigma^2, so a small sigma alone is not the limit: with many
# trials it can be real, well-estimated overdispersion. The row therefore
# needs both log sigma <= -8 (the nbinom2 Poisson-limit cut) and a negligible
# excess at the largest number of trials. No estimate or likelihood is
# changed.
drm_betabinom_log_sigma_boundary <- -8
drm_betabinom_excess_variance_boundary <- 1e-3

check_beta_binomial_sigma_boundary <- function(object) {
  model <- object$model
  if (!identical(model$model_type, "beta_binomial")) {
    return(NULL)
  }
  # The single coefficient is log(sigma) only when the sigma design is one
  # column of ones with no offset and no sigma random effect.
  X_sigma <- model$X[["sigma"]]
  if (
    !is.matrix(X_sigma) || ncol(X_sigma) != 1L || nrow(X_sigma) == 0L ||
      !isTRUE(all(X_sigma[, 1L] == 1))
  ) {
    return(NULL)
  }
  sigma_offset <- model$offset[["sigma"]]
  if (length(sigma_offset) > 0L && !isTRUE(all(sigma_offset == 0))) {
    return(NULL)
  }
  if (isTRUE(model$random$sigma$n_re > 0L)) {
    return(NULL)
  }
  par_names <- names(object$opt$par)
  if (is.null(par_names) || sum(par_names == "beta_sigma") != 1L) {
    return(NULL)
  }
  log_sigma <- unname(object$opt$par[par_names == "beta_sigma"])
  if (!isTRUE(is.finite(log_sigma) && log_sigma <= drm_betabinom_log_sigma_boundary)) {
    return(NULL)
  }
  trials <- model$trials
  if (length(trials) == 0L || !all(is.finite(trials))) {
    return(NULL)
  }
  excess <- (max(trials) - 1) * exp(2 * log_sigma)
  if (!isTRUE(excess < drm_betabinom_excess_variance_boundary)) {
    return(NULL)
  }
  check_row(
    "beta_binomial_sigma_boundary",
    "note",
    paste0(
      "log_sigma=",
      format_check_number(log_sigma),
      "; boundary=",
      format_check_number(drm_betabinom_log_sigma_boundary)
    ),
    paste(
      "The beta-binomial sigma is near the binomial limit: the extra-binomial",
      "variance is negligible at the largest number of trials.",
      "Compare with a binomial() fit."
    )
  )
}

check_student_nu <- function(object) {
  if (!object$model$model_type %in% c("student", "biv_student")) {
    return(NULL)
  }
  nu <- tryCatch(predict(object, dpar = "nu"), error = function(e) e)
  if (inherits(nu, "error")) {
    return(check_row(
      "student_nu",
      "warning",
      NA_character_,
      paste("Could not extract Student-t nu values:", conditionMessage(nu))
    ))
  }
  if (!all(is.finite(nu)) || any(nu <= 2)) {
    return(check_row(
      "student_nu",
      "error",
      NA_character_,
      "At least one fitted Student-t nu value is non-finite or not above 2."
    ))
  }

  min_nu <- min(nu)
  max_nu <- max(nu)
  value <- paste0(
    "range=[",
    format_check_number(min_nu),
    ",",
    format_check_number(max_nu),
    "]"
  )
  if (min_nu < 2.05) {
    return(check_row(
      "student_nu",
      "warning",
      value,
      "At least one fitted Student-t nu value is very close to the finite-variance boundary at 2."
    ))
  }
  if (max_nu > 100) {
    return(check_row(
      "student_nu",
      "note",
      value,
      "At least one fitted Student-t nu value is large; compare against a Gaussian model because tails may be nearly Gaussian."
    ))
  }
  check_row(
    "student_nu",
    "ok",
    value,
    "All fitted Student-t nu values are finite and above the boundary at 2."
  )
}

# Shared near-Gaussian rule for the skew-normal slant (#1540, decision of
# 25 Oct 2026; the cut of DRModels.jl #1064). The information matrix is
# singular at nu = 0, so Wald inference for nu is unreliable when the fit is
# compatible with nu = 0: every fitted |nu| is below 0.5, or a 95% Wald test
# that the whole nu coefficient block is zero does not reject. The second half
# is needed because on symmetric data the estimate is often near +/-1 with a
# large standard error. As in DRModels.jl, a missing or non-finite covariance
# leaves the Wald test unevaluated, and a singular nu-block covariance counts
# as unreliable. Used by check_drm() and by the Wald confint() warning, on
# both engines.
drm_skew_normal_slant_wald_abs_threshold <- function() {
  0.5
}

# Returns "all_below", "wald_not_rejected", "singular_covariance", or
# NA_character_ when the rule does not fire.
drm_skew_normal_nu_wald_reason <- function(
  nu,
  theta = numeric(),
  V = matrix(0, 0L, 0L)
) {
  if (length(nu) == 0L || !all(is.finite(nu))) {
    return(NA_character_)
  }
  if (max(abs(nu)) < drm_skew_normal_slant_wald_abs_threshold()) {
    return("all_below")
  }
  k <- length(theta)
  if (
    k == 0L || !is.matrix(V) || !identical(dim(V), c(k, k)) ||
      !all(is.finite(V)) || !all(is.finite(theta))
  ) {
    return(NA_character_)
  }
  w <- tryCatch(
    sum(theta * solve((V + t(V)) / 2, theta)),
    error = function(e) NULL
  )
  if (is.null(w)) {
    return("singular_covariance")
  }
  if (is.finite(w) && w < stats::qchisq(0.95, df = k)) {
    return("wald_not_rejected")
  }
  NA_character_
}

# The nu coefficients and their covariance block for a native or
# `engine = "julia"` skew-normal fit; empty when no covariance is stored.
drm_skew_normal_nu_block <- function(object) {
  empty <- list(theta = numeric(), V = matrix(0, 0L, 0L))
  theta <- tryCatch(as.numeric(stats::coef(object)[["nu"]]), error = function(e) NULL)
  V <- tryCatch(stats::vcov(object), error = function(e) NULL)
  if (is.null(theta) || !is.matrix(V) || is.null(rownames(V))) {
    return(empty)
  }
  idx <- which(
    startsWith(rownames(V), "nu:") | startsWith(rownames(V), "nu_")
  )
  if (length(idx) == 0L || length(idx) != length(theta)) {
    return(empty)
  }
  list(theta = theta, V = unname(V[idx, idx, drop = FALSE]))
}

drm_skew_normal_nu_wald_fit_reason <- function(object, nu) {
  block <- drm_skew_normal_nu_block(object)
  drm_skew_normal_nu_wald_reason(nu, block$theta, block$V)
}

drm_skew_normal_nu_wald_reason_text <- function(reason) {
  thr <- drm_skew_normal_slant_wald_abs_threshold()
  switch(
    reason,
    all_below = paste0("every fitted |nu| is below ", thr),
    wald_not_rejected = "a 95% Wald test that the nu coefficients are zero does not reject",
    singular_covariance = "the covariance of the nu coefficients is singular"
  )
}

check_skew_normal_nu <- function(object) {
  if (!identical(object$model$model_type, "skew_normal")) {
    return(NULL)
  }
  nu <- tryCatch(predict(object, dpar = "nu"), error = function(e) e)
  if (inherits(nu, "error")) {
    return(check_row(
      "skew_normal_nu",
      "warning",
      NA_character_,
      paste("Could not extract skew-normal nu values:", conditionMessage(nu))
    ))
  }
  if (!all(is.finite(nu))) {
    return(check_row(
      "skew_normal_nu",
      "error",
      NA_character_,
      "At least one fitted skew-normal nu value is non-finite."
    ))
  }

  max_abs <- max(abs(nu), 0)
  nu_X <- object$model$X$nu
  has_nu_covariates <- !is.null(nu_X) && ncol(nu_X) > 1L
  value <- paste0(
    "max_abs=",
    format_check_number(max_abs),
    "; wald_abs_thr=",
    format_check_number(drm_skew_normal_slant_wald_abs_threshold()),
    if (has_nu_covariates) "; nu_regression=TRUE" else ""
  )
  if (max_abs > 10) {
    return(check_row(
      "skew_normal_nu",
      "note",
      value,
      "At least one fitted skew-normal slant value is large; inspect the profile target, residual shape, and Gaussian or Student-t sensitivity models before interpreting skewness."
    ))
  }
  near_gaussian <- drm_skew_normal_nu_wald_fit_reason(object, nu)
  if (!is.na(near_gaussian)) {
    return(check_row(
      "skew_normal_nu",
      "warning",
      value,
      paste0(
        "The fit is compatible with the Gaussian null (nu = 0): ",
        drm_skew_normal_nu_wald_reason_text(near_gaussian),
        ". Wald standard errors and intervals for nu are unreliable there",
        " because the information matrix is singular; compare a Gaussian model."
      )
    ))
  }
  if (has_nu_covariates) {
    return(check_row(
      "skew_normal_nu",
      "note",
      value,
      paste(
        "The nu submodel has covariates beyond the intercept.",
        "Wald standard errors on nu slopes are unreliable near the Gaussian null",
        "(nu = 0) because the information matrix is singular there;",
        "treat them as descriptive and compare a Gaussian model.",
        "Profile and likelihood-ratio inference do not reliably fix this."
      )
    ))
  }
  check_row(
    "skew_normal_nu",
    "ok",
    value,
    "All fitted skew-normal nu values are finite."
  )
}

# Flag-only response-damage signal (#1335, owner decision of 11 Oct 2026).
# A response with a sentinel code (e.g. -9999 for missing) or other gross
# contamination leaves the optimizer, Hessian and SE rows green while the
# scale model attenuates, so look at the residuals the fit already implies.
# Under a correctly specified model a quantile residual is N(0, 1), so about
# 0.27% of rows fall beyond |3|; more than 1% (and at least 2 rows) is read as
# a damaged response or a badly mis-specified family. Quantile residuals are
# computed with a fixed seed, which does not touch the caller's RNG. The row is
# a "note": it changes no estimate and never flips `attr(, "ok")`. Families with
# no residual route, spike-grade families (their residual warns once per
# session) and bivariate fits return NULL (no row).
check_residual_outliers <- function(object) {
  fd <- tryCatch(fitted_distribution(object), error = function(e) NULL)
  if (is.null(fd) || !identical(fd$status, "reference")) {
    return(NULL)
  }
  res <- tryCatch(
    drm_quantile_residuals(object, seed = 1L),
    error = function(e) NULL
  )
  if (is.null(res) || !is.numeric(res) || !is.null(dim(res))) {
    return(NULL)
  }
  res <- res[is.finite(res)]
  n <- length(res)
  if (n == 0L) {
    return(NULL)
  }
  n_out <- sum(abs(res) > 3)
  value <- paste0("n_beyond_3=", n_out, "/", n)
  if (n_out >= 2L && n_out / n > 0.01) {
    return(check_row(
      "residual_outliers",
      "note",
      value,
      "More than 1% of quantile residuals lie beyond |3| (about 0.27% is expected). The response may be damaged, for example by a sentinel code such as -9999 for missing, or the family may be badly mis-specified; inspect the largest residuals and the raw response before trusting the scale model."
    ))
  }
  check_row(
    "residual_outliers",
    "ok",
    value,
    "No excess of quantile residuals beyond |3|."
  )
}

check_known_v <- function(object) {
  if (!isTRUE(object$model$has_known_v)) {
    return(NULL)
  }
  known_type <- object$model$V_known_type
  known_diag <- known_v_diag(object)
  ok <- all(is.finite(known_diag)) && all(known_diag >= 0)
  if (identical(known_type, "matrix")) {
    V <- object$model$V_known
    eig <- eigen(
      (V + t(V)) / 2,
      symmetric = TRUE,
      only.values = TRUE
    )$values
    # Scale-relative rank tolerance (#710): no absolute floor, so a well-
    # conditioned V with tiny variances is not called rank-deficient.
    tol <- sqrt(.Machine$double.eps) * max(abs(eig))
    rank <- sum(eig > tol)
    positive_eig <- eig[eig > tol]
    condition <- if (length(positive_eig) == 0L) {
      Inf
    } else {
      max(positive_eig) / min(positive_eig)
    }
    storage <- known_v_dense_storage_summary(V)
    ill_conditioned <- rank < length(eig) || condition > 1e8
    status <- if (!ok) {
      "error"
    } else if (ill_conditioned) {
      "warning"
    } else {
      "note"
    }
    return(check_row(
      "known_sampling_covariance",
      status,
      paste0(
        "type=matrix; n=",
        length(eig),
        "; storage=dense; density=",
        format_check_number(storage$density),
        "; size_mb=",
        format_check_number(storage$size_mb),
        "; rank=",
        rank,
        "; cond=",
        format_check_number(condition)
      ),
      if (identical(status, "error")) {
        "Known sampling covariance has a non-finite or negative diagonal entry."
      } else if (ill_conditioned) {
        paste(
          "Known sampling covariance is singular or severely ill-conditioned",
          "(rank-deficient or condition number above 1e8); its inverse is undefined",
          "or numerically amplified, so the GLS likelihood and its standard errors",
          "are not reliable. Drop duplicated or collinear rows, or supply a",
          "positive-definite V."
        )
      } else if (storage$density <= 0.25) {
        paste(
          "Known sampling covariance is recorded as a dense matrix with many zero entries;",
          "large block-structured V will need sparse or block-sparse storage before being treated as scalable."
        )
      } else {
        paste(
          "Known sampling covariance is recorded as a dense matrix with finite non-negative diagonal;",
          "treat this as a small-to-moderate path until sparse or block-sparse storage has benchmark evidence."
        )
      }
    ))
  }
  check_row(
    "known_sampling_covariance",
    if (ok) "ok" else "error",
    paste0(
      "type=",
      known_type,
      "; n=",
      length(known_diag),
      "; range=[",
      format_check_number(min(known_diag, na.rm = TRUE)),
      ",",
      format_check_number(max(known_diag, na.rm = TRUE)),
      "]"
    ),
    if (ok) {
      "Known sampling covariance is recorded through meta_V(V = V)."
    } else {
      "Known sampling variances contain non-finite or negative values."
    }
  )
}

known_v_dense_storage_summary <- function(V) {
  entries <- length(V)
  nonzero <- sum(!is.na(V) & V != 0)
  list(
    nonzero = nonzero,
    density = if (entries == 0L) NA_real_ else nonzero / entries,
    size_mb = as.numeric(utils::object.size(V)) / 1024^2
  )
}

check_fixed_effect_design_size <- function(object) {
  X <- object$model$X
  if (is.null(X) || length(X) == 0L) {
    return(NULL)
  }
  design <- fixed_effect_design_summary(X)
  if (nrow(design) == 0L) {
    return(NULL)
  }
  total_mb <- sum(design$size_mb)
  max_cols <- max(design$n_cols, 0L)
  largest_row <- design[which.max(design$size_mb), , drop = FALSE]
  largest <- largest_row$dpar[[1L]]
  if (is.na(largest) || !nzchar(largest)) {
    largest <- "unnamed"
  }
  largest_density <- largest_row$density[[1L]]
  largest_class <- largest_row$matrix_class[[1L]]
  has_sparse <- any(vapply(X, inherits, logical(1), "sparseMatrix"))
  sparse_candidate <- is.finite(largest_density) &&
    max_cols >= 30L &&
    largest_density <= 0.25
  note <- total_mb >= 25 || max_cols >= 30L
  value <- paste0(
    "total_mb=",
    format_check_number(total_mb),
    "; max_cols=",
    max_cols,
    "; largest=",
    largest,
    "; largest_class=",
    largest_class,
    "; largest_density=",
    format_check_number(largest_density)
  )
  check_row(
    "fixed_effect_design_size",
    if (note) "note" else "ok",
    value,
    if (has_sparse) {
      "Sparse fixed-effect design matrices are enabled for at least one fixed-effect block."
    } else if (sparse_candidate) {
      paste(
        "Dense fixed-effect design matrices are wide and mostly zero;",
        "high-cardinality factors or sparse interactions may dominate memory before TMB optimization and are candidates for future sparse fixed-effect matrices."
      )
    } else if (note) {
      paste(
        "Dense fixed-effect design matrices are large enough to inspect;",
        "high-cardinality factors or interactions may dominate memory before TMB optimization."
      )
    } else {
      "Dense fixed-effect design matrices are modest for this fit."
    }
  )
}

fixed_effect_design_summary <- function(X) {
  x_names <- names(X)
  if (is.null(x_names)) {
    x_names <- rep(NA_character_, length(X))
  }
  rows <- lapply(seq_along(X), function(i) {
    name <- x_names[[i]]
    if (is.na(name) || !nzchar(name)) {
      name <- paste0("X", i)
    }
    x <- X[[i]]
    dims <- dim(x)
    if (is.null(dims) || length(dims) != 2L) {
      return(NULL)
    }
    n_values <- prod(dims)
    n_nonzero <- fixed_effect_design_nonzero(x)
    density <- if (n_values == 0L) {
      NA_real_
    } else {
      n_nonzero / n_values
    }
    data.frame(
      dpar = name,
      matrix_class = class(x)[[1L]],
      n_rows = dims[[1L]],
      n_cols = dims[[2L]],
      n_nonzero = n_nonzero,
      density = density,
      size_mb = as.numeric(utils::object.size(x)) / 1024^2,
      stringsAsFactors = FALSE
    )
  })
  rows <- Filter(Negate(is.null), rows)
  if (length(rows) == 0L) {
    return(data.frame(
      dpar = character(),
      matrix_class = character(),
      n_rows = integer(),
      n_cols = integer(),
      n_nonzero = numeric(),
      density = numeric(),
      size_mb = numeric()
    ))
  }
  do.call(rbind, rows)
}

fixed_effect_design_nonzero <- function(x) {
  if (inherits(x, "sparseMatrix")) {
    return(Matrix::nnzero(x))
  }
  sum(x != 0, na.rm = TRUE)
}

check_random_effect_replication <- function(object, block) {
  if (
    !object$model$model_type %in%
      c(
        "gaussian",
        "student",
        "lognormal",
        "gamma",
        "beta",
        "beta_binomial",
        "nbinom2",
        "truncated_nbinom2",
        "binomial",
        "cumulative_logit",
        "skew_normal",
        "tweedie",
        "zero_one_beta"
      )
  ) {
    return(NULL)
  }
  re <- object$model$random[[block]]
  if (is.null(re) || re$n_re == 0L) {
    return(NULL)
  }
  min_counts <- vapply(
    seq_len(re$n_terms),
    function(k) {
      min(tabulate(re$index[, k], nbins = re$n_re)[re$index[, k]])
    },
    integer(1)
  )
  names(min_counts) <- re$labels
  min_count <- min(min_counts)
  check_row(
    paste0(block, "_random_effect_replication"),
    if (min_count < 2L) "note" else "ok",
    paste(names(min_counts), min_counts, sep = "=", collapse = "; "),
    if (min_count < 2L) {
      "At least one random-effect level has one fitted observation; interpret its conditional effect cautiously."
    } else {
      "Every random-effect level has at least two fitted observations."
    }
  )
}

check_random_effect_design <- function(object, block) {
  if (
    !object$model$model_type %in%
      c(
        "gaussian",
        "student",
        "lognormal",
        "gamma",
        "beta",
        "beta_binomial",
        "nbinom2",
        "truncated_nbinom2",
        "binomial",
        "cumulative_logit",
        "skew_normal",
        "tweedie",
        "zero_one_beta"
      )
  ) {
    return(NULL)
  }
  re <- object$model$random[[block]]
  if (is.null(re) || re$n_re == 0L) {
    return(NULL)
  }
  slope_terms <- which(
    !vapply(re$labels, random_effect_label_is_intercept, logical(1))
  )
  correlated_ranks <- random_effect_correlated_block_ranks(re)
  if (length(slope_terms) == 0L && length(correlated_ranks) == 0L) {
    return(NULL)
  }

  unique_counts <- vapply(
    slope_terms,
    function(k) {
      min(vapply(
        split(re$value[, k], re$index[, k]),
        random_effect_unique_n,
        integer(1)
      ))
    },
    integer(1)
  )
  names(unique_counts) <- re$labels[slope_terms]

  values <- character()
  if (length(unique_counts) > 0L) {
    values <- c(
      values,
      paste0(
        "min_unique=",
        paste(names(unique_counts), unique_counts, sep = "=", collapse = "; ")
      )
    )
  }
  if (length(correlated_ranks) > 0L) {
    values <- c(
      values,
      paste0(
        "min_rank=",
        paste(
          names(correlated_ranks),
          correlated_ranks,
          sep = "=",
          collapse = "; "
        )
      )
    )
  }

  weak_unique <- length(unique_counts) > 0L && any(unique_counts < 2L)
  weak_rank <- length(correlated_ranks) > 0L &&
    any(
      as.integer(sub("/.*", "", correlated_ranks)) <
        as.integer(sub(".*/", "", correlated_ranks))
    )
  ok <- !weak_unique && !weak_rank

  check_row(
    paste0(block, "_random_effect_design"),
    if (ok) "ok" else "note",
    paste(values, collapse = " | "),
    if (ok) {
      "Random-slope design values show within-group variation for implemented random-effect checks."
    } else {
      "At least one random-slope or correlated random-effect block has weak within-group design variation; interpret slope SDs or correlations cautiously."
    }
  )
}

registry_covariance_pair <- function(
  object,
  class,
  from_dpar = NULL,
  to_dpar = NULL
) {
  registry <- object$model$random$covariance_blocks
  if (
    !is.list(registry) ||
      is.null(registry$pairs) ||
      nrow(registry$pairs) == 0L
  ) {
    return(NULL)
  }

  pairs <- registry$pairs
  keep <- pairs$class == class
  if (!is.null(from_dpar)) {
    keep <- keep & pairs$from_dpar %in% from_dpar
  }
  if (!is.null(to_dpar)) {
    keep <- keep & pairs$to_dpar %in% to_dpar
  }
  pairs <- pairs[keep, , drop = FALSE]
  if (nrow(pairs) == 0L) {
    return(NULL)
  }
  if (nrow(pairs) != 1L) {
    return(list(complex = TRUE, n_pairs = nrow(pairs)))
  }

  pair <- pairs[1L, , drop = FALSE]
  registry <- object$model$random$covariance_blocks
  block <- registry$blocks[
    registry$blocks$block_id0 == pair$block_id0[[1L]],
    ,
    drop = FALSE
  ]
  members <- registry$members[
    registry$members$block_id0 == pair$block_id0[[1L]],
    ,
    drop = FALSE
  ]
  if (nrow(block) != 1L || nrow(members) == 0L) {
    return(list(complex = TRUE, n_pairs = nrow(pairs)))
  }

  list(
    complex = FALSE,
    pair = pair,
    block = block,
    members = members
  )
}

registry_covariance_member <- function(info, dpar) {
  member <- info$members[info$members$dpar == dpar, , drop = FALSE]
  if (nrow(member) != 1L) {
    return(NULL)
  }
  member
}

registry_member_group_counts <- function(member, n_groups) {
  if (!is.finite(n_groups) || n_groups < 1L) {
    return(integer())
  }
  index <- member$latent_index0[[1L]]
  index <- index[!is.na(index) & index >= 0L]
  tabulate((index %% n_groups) + 1L, nbins = n_groups)
}

registry_covariance_pair_rho_abs <- function(object, info) {
  cor_key <- covariance_block_corpars_key(info$pair$tmb_parameter[[1L]])
  cor_values <- object$corpars[[cor_key]]
  if (is.null(cor_values) || length(cor_values) == 0L) {
    return(NA_real_)
  }
  rho <- unname(cor_values[match(info$pair$parameter[[1L]], names(cor_values))])
  max_abs_finite_or_na(rho)
}

random_effect_covariance_near_boundary <- function(rho_abs, rho_boundary) {
  is.finite(rho_abs) && rho_abs > rho_boundary
}

# TRUE when the group-level correlation could not be read (mapped/fixed
# parameter, name mismatch, or sdreport skipped) and rho_abs is therefore
# non-finite. This is distinct from "near the boundary": an unavailable
# correlation is reported as a note, never a boundary warning. See #697.
random_effect_covariance_rho_unavailable <- function(rho_abs) {
  !is.finite(rho_abs)
}

# Shared note message for an unavailable group-level correlation.
random_effect_covariance_unavailable_message <- function() {
  paste(
    "The group-level correlation could not be extracted (it may be fixed via",
    "map, unmatched, or produced by a skipped sdreport). Inspect the sdreport",
    "and parameter mapping before interpreting the covariance."
  )
}

check_mu_sigma_random_effect_covariance <- function(object, rho_boundary) {
  if (!identical(object$model$model_type, "gaussian")) {
    return(NULL)
  }
  re_mu_sigma <- object$model$random$mu_sigma
  if (
    is.list(re_mu_sigma) &&
      !is.null(re_mu_sigma$n_cors) &&
      re_mu_sigma$n_cors > 1L
  ) {
    return(check_mu_sigma_random_effect_covariance_rows(
      object,
      re_mu_sigma,
      rho_boundary = rho_boundary
    ))
  }

  registry_pair <- registry_covariance_pair(
    object,
    class = "mean-scale",
    from_dpar = "mu",
    to_dpar = "sigma"
  )
  if (!is.null(registry_pair)) {
    if (isTRUE(registry_pair$complex)) {
      return(check_row(
        "mu_sigma_random_effect_covariance",
        "note",
        paste0("n_pairs=", registry_pair$n_pairs),
        "The fitted mu/sigma covariance block is more complex than the current diagnostic summary."
      ))
    }

    mu_member <- registry_covariance_member(registry_pair, "mu")
    sigma_member <- registry_covariance_member(registry_pair, "sigma")
    if (is.null(mu_member) || is.null(sigma_member)) {
      return(NULL)
    }

    group_counts <- registry_member_group_counts(
      sigma_member,
      registry_pair$block$n_groups[[1L]]
    )
    min_count <- min(group_counts)
    singleton_groups <- sum(group_counts < 2L)
    sd_mu <- unname(object$sdpars$mu[[mu_member$label[[1L]]]])
    sd_sigma <- unname(object$sdpars$sigma[[sigma_member$label[[1L]]]])
    residual_scale <- mean(stats::sigma(object), na.rm = TRUE)
    mu_sd_ratio <- sd_mu / residual_scale
    weak_replication <- min_count < 2L
    weak_sd <- !is.finite(mu_sd_ratio) ||
      !is.finite(sd_sigma) ||
      mu_sd_ratio < 0.05 ||
      sd_sigma < 0.05
    rho_abs <- registry_covariance_pair_rho_abs(object, registry_pair)
    near_rho_boundary <- random_effect_covariance_near_boundary(
      rho_abs,
      rho_boundary
    )
    rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

    return(check_row(
      "mu_sigma_random_effect_covariance",
      if (near_rho_boundary) {
        "warning"
      } else if (rho_unavailable || weak_replication || weak_sd) {
        "note"
      } else {
        "ok"
      },
      paste0(
        "term=",
        sigma_member$label[[1L]],
        "; rho_abs=",
        format_check_number(rho_abs),
        "; boundary=",
        format_check_number(rho_boundary),
        "; n_groups=",
        registry_pair$block$n_groups[[1L]],
        "; min_group_n=",
        min_count,
        "; singleton_groups=",
        singleton_groups,
        "; mu_sd_ratio=",
        format_check_number(mu_sd_ratio),
        "; sigma_log_sd=",
        format_check_number(sd_sigma)
      ),
      mu_sigma_re_diagnostic_message(
        near_rho_boundary,
        weak_replication,
        weak_sd,
        rho_unavailable
      )
    ))
  }

  if (is.null(re_mu_sigma) || re_mu_sigma$n_cors == 0L) {
    return(NULL)
  }
  check_mu_sigma_random_effect_covariance_rows(
    object,
    re_mu_sigma,
    rho_boundary = rho_boundary
  )
}

check_mu_sigma_random_effect_covariance_rows <- function(
  object,
  re_mu_sigma,
  rho_boundary
) {
  re_mu <- object$model$random$mu
  re_sigma <- object$model$random$sigma
  rows <- lapply(seq_len(re_mu_sigma$n_cors), function(cor_id) {
    sigma_rows <- which(re_mu_sigma$sigma_cross_cor_id0 == cor_id - 1L)
    if (length(sigma_rows) == 0L) {
      return(NULL)
    }

    sigma_terms <- unique(re_sigma$term_id0[sigma_rows] + 1L)
    mu_rows <- re_mu_sigma$sigma_cross_mu_index0[sigma_rows] + 1L
    mu_terms <- unique(re_mu$term_id0[mu_rows] + 1L)
    if (length(sigma_terms) != 1L || length(mu_terms) != 1L) {
      return(check_row(
        "mu_sigma_random_effect_covariance",
        "note",
        paste0("n_cors=", re_mu_sigma$n_cors, "; cor_id=", cor_id),
        "The fitted mu/sigma covariance block is more complex than the current diagnostic summary."
      ))
    }

    sigma_term <- sigma_terms[[1L]]
    mu_term <- mu_terms[[1L]]
    group_counts <- tabulate(
      re_sigma$index[, sigma_term],
      nbins = re_sigma$n_re
    )[sigma_rows]
    min_count <- min(group_counts)
    singleton_groups <- sum(group_counts < 2L)

    sd_mu <- unname(object$sdpars$mu[[re_mu$labels[[mu_term]]]])
    sd_sigma <- unname(object$sdpars$sigma[[re_sigma$labels[[sigma_term]]]])
    residual_scale <- mean(stats::sigma(object), na.rm = TRUE)
    mu_sd_ratio <- sd_mu / residual_scale
    weak_replication <- min_count < 2L
    weak_sd <- !is.finite(mu_sd_ratio) ||
      !is.finite(sd_sigma) ||
      mu_sd_ratio < 0.05 ||
      sd_sigma < 0.05
    rho_abs <- max_abs_finite_or_na(object$corpars$mu_sigma[[cor_id]])
    near_rho_boundary <- random_effect_covariance_near_boundary(
      rho_abs,
      rho_boundary
    )
    rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

    check_row(
      "mu_sigma_random_effect_covariance",
      if (near_rho_boundary) {
        "warning"
      } else if (rho_unavailable || weak_replication || weak_sd) {
        "note"
      } else {
        "ok"
      },
      paste0(
        "term=",
        re_sigma$labels[[sigma_term]],
        "; rho_abs=",
        format_check_number(rho_abs),
        "; boundary=",
        format_check_number(rho_boundary),
        "; n_groups=",
        length(sigma_rows),
        "; min_group_n=",
        min_count,
        "; singleton_groups=",
        singleton_groups,
        "; mu_sd_ratio=",
        format_check_number(mu_sd_ratio),
        "; sigma_log_sd=",
        format_check_number(sd_sigma)
      ),
      mu_sigma_re_diagnostic_message(
        near_rho_boundary,
        weak_replication,
        weak_sd,
        rho_unavailable
      )
    )
  })
  rows <- Filter(Negate(is.null), rows)
  if (length(rows) == 0L) {
    return(NULL)
  }
  do.call(rbind, rows)
}

mu_sigma_re_diagnostic_message <- function(
  near_rho_boundary,
  weak_replication,
  weak_sd,
  rho_unavailable = FALSE
) {
  if (near_rho_boundary) {
    return(paste(
      "The fitted mu/sigma group-level correlation is close to +/-1;",
      "profile, simulate, or simplify before interpreting the covariance."
    ))
  }
  if (rho_unavailable) {
    return(random_effect_covariance_unavailable_message())
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one group has fewer than two fitted observations and one",
      "component SD is tiny; interpret the mu/sigma group-level correlation cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one group has fewer than two fitted observations;",
      "interpret the mu/sigma group-level correlation cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "At least one component SD is tiny on its interpretation scale;",
      "the mu/sigma group-level correlation may be weakly identified."
    ))
  }
  "Mu/sigma group-level covariance has replicated groups and non-negligible fitted component SDs."
}

check_biv_mu_random_effect_covariance <- function(object, rho_boundary) {
  if (!identical(object$model$model_type, "biv_gaussian")) {
    return(NULL)
  }
  registry_pair <- registry_covariance_pair(
    object,
    class = "mean-mean",
    from_dpar = "mu1",
    to_dpar = "mu2"
  )
  if (is.null(registry_pair)) {
    registry_pair <- registry_covariance_pair(
      object,
      class = "slope-slope",
      from_dpar = "mu1",
      to_dpar = "mu2"
    )
  }
  if (!is.null(registry_pair)) {
    if (isTRUE(registry_pair$complex)) {
      return(check_row(
        "biv_mu_random_effect_covariance",
        "note",
        paste0("n_pairs=", registry_pair$n_pairs),
        "The fitted bivariate mu covariance block is more complex than the current diagnostic summary."
      ))
    }

    first_member <- registry_covariance_member(registry_pair, "mu1")
    if (is.null(first_member)) {
      return(NULL)
    }
    n_group <- registry_pair$block$n_groups[[1L]]
    group_counts <- registry_member_group_counts(first_member, n_group)
    min_count <- min(group_counts)
    singleton_groups <- sum(group_counts < 2L)
    sd_ratios <- bivariate_mu_registry_sd_ratios(
      object,
      registry_pair$members
    )
    finite_sd_ratios <- sd_ratios[is.finite(sd_ratios)]
    min_sd_ratio <- if (length(finite_sd_ratios) > 0L) {
      min(finite_sd_ratios)
    } else {
      NA_real_
    }
    weak_sd <- any(finite_sd_ratios < 0.05)
    weak_replication <- min_count < 2L
    pair_class <- registry_pair$pair$class[[1L]]
    rho_abs <- registry_covariance_pair_rho_abs(object, registry_pair)
    near_rho_boundary <- random_effect_covariance_near_boundary(
      rho_abs,
      rho_boundary
    )
    rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

    return(check_row(
      "biv_mu_random_effect_covariance",
      if (near_rho_boundary) {
        "warning"
      } else if (rho_unavailable || weak_replication || weak_sd) {
        "note"
      } else {
        "ok"
      },
      paste0(
        "class=",
        pair_class,
        "; rho_abs=",
        format_check_number(rho_abs),
        "; boundary=",
        format_check_number(rho_boundary),
        "; n_groups=",
        n_group,
        "; min_group_n=",
        min_count,
        "; singleton_groups=",
        singleton_groups,
        "; min_sd_ratio=",
        format_check_number(min_sd_ratio)
      ),
      bivariate_mu_re_diagnostic_message(
        near_rho_boundary,
        weak_replication,
        weak_sd,
        rho_unavailable
      )
    ))
  }

  re <- object$model$random$mu
  if (is.null(re) || re$n_re == 0L || re$n_terms == 0L) {
    return(NULL)
  }
  if (!setequal(re$dpars, c("mu1", "mu2"))) {
    return(NULL)
  }

  n_group <- as.integer(re$n_re / re$n_terms)
  group_counts <- tabulate(re$index[, 1L], nbins = n_group)
  min_count <- min(group_counts)
  singleton_groups <- sum(group_counts < 2L)
  sd_ratios <- bivariate_mu_re_sd_ratios(object, re)
  finite_sd_ratios <- sd_ratios[is.finite(sd_ratios)]
  min_sd_ratio <- if (length(finite_sd_ratios) > 0L) {
    min(finite_sd_ratios)
  } else {
    NA_real_
  }
  weak_sd <- any(finite_sd_ratios < 0.05)
  weak_replication <- min_count < 2L
  rho_abs <- max_abs_finite_or_na(object$corpars$mu)
  near_rho_boundary <- random_effect_covariance_near_boundary(
    rho_abs,
    rho_boundary
  )
  rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

  check_row(
    "biv_mu_random_effect_covariance",
    if (near_rho_boundary) {
      "warning"
    } else if (rho_unavailable || weak_replication || weak_sd) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "rho_abs=",
      format_check_number(rho_abs),
      "; boundary=",
      format_check_number(rho_boundary),
      "; ",
      "n_groups=",
      n_group,
      "; min_group_n=",
      min_count,
      "; singleton_groups=",
      singleton_groups,
      "; min_sd_ratio=",
      format_check_number(min_sd_ratio)
    ),
    bivariate_mu_re_diagnostic_message(
      near_rho_boundary,
      weak_replication,
      weak_sd,
      rho_unavailable
    )
  )
}

bivariate_mu_registry_sd_ratios <- function(object, members) {
  sdpars <- object$sdpars$mu
  if (is.null(sdpars) || length(sdpars) == 0L) {
    return(numeric())
  }
  sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
  if (inherits(sigma_values, "error") || !is.list(sigma_values)) {
    return(numeric())
  }
  residual_scale <- c(
    mu1 = mean(sigma_values$sigma1, na.rm = TRUE),
    mu2 = mean(sigma_values$sigma2, na.rm = TRUE)
  )
  sd_values <- unname(sdpars[match(members$label, names(sdpars))])
  sd_values / residual_scale[members$dpar]
}

bivariate_mu_re_sd_ratios <- function(object, re) {
  sdpars <- object$sdpars$mu
  if (is.null(sdpars) || length(sdpars) == 0L) {
    return(numeric())
  }
  sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
  if (inherits(sigma_values, "error") || !is.list(sigma_values)) {
    return(numeric())
  }
  residual_scale <- c(
    mu1 = mean(sigma_values$sigma1, na.rm = TRUE),
    mu2 = mean(sigma_values$sigma2, na.rm = TRUE)
  )
  sd_values <- unname(sdpars[match(re$labels, names(sdpars))])
  sd_values / residual_scale[re$dpars]
}

bivariate_mu_re_diagnostic_message <- function(
  near_rho_boundary,
  weak_replication,
  weak_sd,
  rho_unavailable = FALSE
) {
  if (near_rho_boundary) {
    return(paste(
      "At least one bivariate group-level correlation is close to +/-1;",
      "profile, simulate, or simplify before interpreting the covariance."
    ))
  }
  if (rho_unavailable) {
    return(random_effect_covariance_unavailable_message())
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one group has fewer than two fitted observations and at least",
      "one group-level SD is tiny relative to the matching residual scale;",
      "interpret bivariate group-level SDs and correlations cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one group has fewer than two fitted observations;",
      "interpret bivariate group-level SDs and correlations cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "At least one group-level SD is tiny relative to the matching residual",
      "scale; the bivariate group-level correlation may be weakly identified."
    ))
  }
  "Bivariate group-level covariance has replicated groups and non-negligible fitted SDs relative to residual scales."
}

check_biv_mu_sigma_random_effect_covariance <- function(object, rho_boundary) {
  if (!identical(object$model$model_type, "biv_gaussian")) {
    return(NULL)
  }
  registry_pair <- registry_covariance_pair(
    object,
    class = "mean-scale",
    from_dpar = c("mu1", "mu2"),
    to_dpar = c("sigma1", "sigma2")
  )
  if (!is.null(registry_pair) && !isTRUE(registry_pair$complex)) {
    mu_member <- registry_covariance_member(
      registry_pair,
      registry_pair$pair$from_dpar[[1L]]
    )
    sigma_member <- registry_covariance_member(
      registry_pair,
      registry_pair$pair$to_dpar[[1L]]
    )
    if (is.null(mu_member) || is.null(sigma_member)) {
      return(NULL)
    }

    group_counts <- registry_member_group_counts(
      sigma_member,
      registry_pair$block$n_groups[[1L]]
    )
    min_count <- min(group_counts)
    singleton_groups <- sum(group_counts < 2L)
    sd_mu <- unname(object$sdpars$mu[[mu_member$label[[1L]]]])
    sd_sigma <- unname(object$sdpars$sigma[[sigma_member$label[[1L]]]])
    sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
    sigma_dpar <- sigma_member$dpar[[1L]]
    residual_scale <- if (
      inherits(sigma_values, "error") || !is.list(sigma_values)
    ) {
      NA_real_
    } else {
      mean(sigma_values[[sigma_dpar]], na.rm = TRUE)
    }
    mu_sd_ratio <- sd_mu / residual_scale
    weak_replication <- min_count < 2L
    weak_sd <- !is.finite(mu_sd_ratio) ||
      !is.finite(sd_sigma) ||
      mu_sd_ratio < 0.05 ||
      sd_sigma < 0.05
    rho_abs <- registry_covariance_pair_rho_abs(object, registry_pair)
    near_rho_boundary <- random_effect_covariance_near_boundary(
      rho_abs,
      rho_boundary
    )
    rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

    return(check_row(
      "biv_mu_sigma_random_effect_covariance",
      if (near_rho_boundary) {
        "warning"
      } else if (rho_unavailable || weak_replication || weak_sd) {
        "note"
      } else {
        "ok"
      },
      paste0(
        "term=",
        sigma_member$label[[1L]],
        "; rho_abs=",
        format_check_number(rho_abs),
        "; boundary=",
        format_check_number(rho_boundary),
        "; n_groups=",
        registry_pair$block$n_groups[[1L]],
        "; min_group_n=",
        min_count,
        "; singleton_groups=",
        singleton_groups,
        "; mu_sd_ratio=",
        format_check_number(mu_sd_ratio),
        "; sigma_log_sd=",
        format_check_number(sd_sigma)
      ),
      bivariate_mu_sigma_re_diagnostic_message(
        near_rho_boundary,
        weak_replication,
        weak_sd,
        rho_unavailable
      )
    ))
  }

  re_mu_sigma <- object$model$random$mu_sigma
  if (is.null(re_mu_sigma) || re_mu_sigma$n_cors == 0L) {
    return(NULL)
  }

  re_mu <- object$model$random$mu
  re_sigma <- object$model$random$sigma
  sigma_rows <- which(re_mu_sigma$sigma_cross_cor_id0 >= 0L)
  if (length(sigma_rows) == 0L) {
    return(NULL)
  }

  rows <- lapply(seq_len(re_mu_sigma$n_cors), function(cor_id) {
    sigma_rows <- which(re_mu_sigma$sigma_cross_cor_id0 == cor_id - 1L)
    if (length(sigma_rows) == 0L) {
      return(NULL)
    }

    sigma_terms <- unique(re_sigma$term_id0[sigma_rows] + 1L)
    mu_rows <- re_mu_sigma$sigma_cross_mu_index0[sigma_rows] + 1L
    mu_terms <- unique(re_mu$term_id0[mu_rows] + 1L)
    if (length(sigma_terms) != 1L || length(mu_terms) != 1L) {
      return(check_row(
        "biv_mu_sigma_random_effect_covariance",
        "note",
        paste0("n_cors=", re_mu_sigma$n_cors, "; cor_id=", cor_id),
        "The fitted bivariate mu/sigma covariance block is more complex than the current diagnostic summary."
      ))
    }

    sigma_term <- sigma_terms[[1L]]
    mu_term <- mu_terms[[1L]]
    group_counts <- tabulate(
      re_sigma$index[, sigma_term],
      nbins = re_sigma$n_re
    )[sigma_rows]
    min_count <- min(group_counts)
    singleton_groups <- sum(group_counts < 2L)

    sd_mu <- unname(object$sdpars$mu[[re_mu$labels[[mu_term]]]])
    sd_sigma <- unname(object$sdpars$sigma[[re_sigma$labels[[sigma_term]]]])
    sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
    response_id <- sub("^mu", "", re_mu$dpars[[mu_term]])
    sigma_dpar <- paste0("sigma", response_id)
    residual_scale <- if (
      inherits(sigma_values, "error") || !is.list(sigma_values)
    ) {
      NA_real_
    } else {
      mean(sigma_values[[sigma_dpar]], na.rm = TRUE)
    }
    mu_sd_ratio <- sd_mu / residual_scale
    weak_replication <- min_count < 2L
    weak_sd <- !is.finite(mu_sd_ratio) ||
      !is.finite(sd_sigma) ||
      mu_sd_ratio < 0.05 ||
      sd_sigma < 0.05
    rho_abs <- max_abs_finite_or_na(object$corpars$mu_sigma[[cor_id]])
    near_rho_boundary <- random_effect_covariance_near_boundary(
      rho_abs,
      rho_boundary
    )
    rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

    check_row(
      "biv_mu_sigma_random_effect_covariance",
      if (near_rho_boundary) {
        "warning"
      } else if (rho_unavailable || weak_replication || weak_sd) {
        "note"
      } else {
        "ok"
      },
      paste0(
        "term=",
        re_sigma$labels[[sigma_term]],
        "; rho_abs=",
        format_check_number(rho_abs),
        "; boundary=",
        format_check_number(rho_boundary),
        "; n_groups=",
        length(sigma_rows),
        "; min_group_n=",
        min_count,
        "; singleton_groups=",
        singleton_groups,
        "; mu_sd_ratio=",
        format_check_number(mu_sd_ratio),
        "; sigma_log_sd=",
        format_check_number(sd_sigma)
      ),
      bivariate_mu_sigma_re_diagnostic_message(
        near_rho_boundary,
        weak_replication,
        weak_sd,
        rho_unavailable
      )
    )
  })
  rows <- Filter(Negate(is.null), rows)
  if (length(rows) == 0L) {
    return(NULL)
  }
  do.call(rbind, rows)
}

bivariate_mu_sigma_re_diagnostic_message <- function(
  near_rho_boundary,
  weak_replication,
  weak_sd,
  rho_unavailable = FALSE
) {
  if (near_rho_boundary) {
    return(paste(
      "The fitted bivariate mu/sigma group-level correlation is close to +/-1;",
      "profile, simulate, or simplify before interpreting the covariance."
    ))
  }
  if (rho_unavailable) {
    return(random_effect_covariance_unavailable_message())
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one group has fewer than two fitted observations and one",
      "component SD is tiny; interpret the bivariate mu/sigma group-level",
      "correlation cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one group has fewer than two fitted observations;",
      "interpret the bivariate mu/sigma group-level correlation cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "At least one component SD is tiny; the bivariate mu/sigma group-level",
      "correlation may be weakly identified."
    ))
  }
  "Bivariate mu/sigma group-level covariance has replicated groups and non-negligible fitted SDs."
}

check_biv_sigma_random_effect_covariance <- function(object, rho_boundary) {
  if (!identical(object$model$model_type, "biv_gaussian")) {
    return(NULL)
  }
  registry_pair <- registry_covariance_pair(
    object,
    class = "scale-scale",
    from_dpar = "sigma1",
    to_dpar = "sigma2"
  )
  if (!is.null(registry_pair)) {
    if (isTRUE(registry_pair$complex)) {
      return(check_row(
        "biv_sigma_random_effect_covariance",
        "note",
        paste0("n_pairs=", registry_pair$n_pairs),
        "The fitted bivariate sigma covariance block is more complex than the current diagnostic summary."
      ))
    }

    first_member <- registry_covariance_member(registry_pair, "sigma1")
    if (is.null(first_member)) {
      return(NULL)
    }
    n_group <- registry_pair$block$n_groups[[1L]]
    group_counts <- registry_member_group_counts(first_member, n_group)
    min_count <- min(group_counts)
    singleton_groups <- sum(group_counts < 2L)
    sdpars <- object$sdpars$sigma
    sd_values <- unname(sdpars[match(
      registry_pair$members$label,
      names(sdpars)
    )])
    finite_sd_values <- sd_values[is.finite(sd_values)]
    min_sd <- if (length(finite_sd_values) > 0L) {
      min(finite_sd_values)
    } else {
      NA_real_
    }
    weak_sd <- any(finite_sd_values < 0.05)
    weak_replication <- min_count < 2L
    rho_abs <- registry_covariance_pair_rho_abs(object, registry_pair)
    near_rho_boundary <- random_effect_covariance_near_boundary(
      rho_abs,
      rho_boundary
    )
    rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

    return(check_row(
      "biv_sigma_random_effect_covariance",
      if (near_rho_boundary) {
        "warning"
      } else if (rho_unavailable || weak_replication || weak_sd) {
        "note"
      } else {
        "ok"
      },
      paste0(
        "rho_abs=",
        format_check_number(rho_abs),
        "; boundary=",
        format_check_number(rho_boundary),
        "; ",
        "n_groups=",
        n_group,
        "; min_group_n=",
        min_count,
        "; singleton_groups=",
        singleton_groups,
        "; min_log_sigma_sd=",
        format_check_number(min_sd)
      ),
      bivariate_sigma_re_diagnostic_message(
        near_rho_boundary,
        weak_replication,
        weak_sd,
        rho_unavailable
      )
    ))
  }

  re <- object$model$random$sigma
  if (is.null(re) || re$n_re == 0L || re$n_terms == 0L) {
    return(NULL)
  }
  if (!setequal(re$dpars, c("sigma1", "sigma2"))) {
    return(NULL)
  }

  n_group <- as.integer(re$n_re / re$n_terms)
  group_counts <- tabulate(re$index[, 1L], nbins = n_group)
  min_count <- min(group_counts)
  singleton_groups <- sum(group_counts < 2L)
  sdpars <- object$sdpars$sigma
  sd_values <- unname(sdpars[match(re$labels, names(sdpars))])
  finite_sd_values <- sd_values[is.finite(sd_values)]
  min_sd <- if (length(finite_sd_values) > 0L) {
    min(finite_sd_values)
  } else {
    NA_real_
  }
  weak_sd <- any(finite_sd_values < 0.05)
  weak_replication <- min_count < 2L
  rho_abs <- max_abs_finite_or_na(object$corpars$sigma)
  near_rho_boundary <- random_effect_covariance_near_boundary(
    rho_abs,
    rho_boundary
  )
  rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

  check_row(
    "biv_sigma_random_effect_covariance",
    if (near_rho_boundary) {
      "warning"
    } else if (rho_unavailable || weak_replication || weak_sd) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "rho_abs=",
      format_check_number(rho_abs),
      "; boundary=",
      format_check_number(rho_boundary),
      "; ",
      "n_groups=",
      n_group,
      "; min_group_n=",
      min_count,
      "; singleton_groups=",
      singleton_groups,
      "; min_log_sigma_sd=",
      format_check_number(min_sd)
    ),
    bivariate_sigma_re_diagnostic_message(
      near_rho_boundary,
      weak_replication,
      weak_sd,
      rho_unavailable
    )
  )
}

bivariate_sigma_re_diagnostic_message <- function(
  near_rho_boundary,
  weak_replication,
  weak_sd,
  rho_unavailable = FALSE
) {
  if (near_rho_boundary) {
    return(paste(
      "At least one bivariate scale-scale group-level correlation is close to +/-1;",
      "profile, simulate, or simplify before interpreting the covariance."
    ))
  }
  if (rho_unavailable) {
    return(random_effect_covariance_unavailable_message())
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one group has fewer than two fitted observations and at least",
      "one residual-scale random-effect SD is tiny; interpret the bivariate",
      "scale-scale group-level correlation cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one group has fewer than two fitted observations;",
      "interpret the bivariate scale-scale group-level correlation cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "At least one residual-scale random-effect SD is tiny;",
      "the bivariate scale-scale group-level correlation may be weakly identified."
    ))
  }
  "Bivariate scale-scale covariance has replicated groups and non-negligible log-scale SDs."
}

check_biv_q4_random_effect_covariance <- function(object, rho_boundary) {
  if (!identical(object$model$model_type, "biv_gaussian")) {
    return(NULL)
  }
  registry <- object$model$random$covariance_blocks
  if (
    !is.list(registry) ||
      is.null(registry$blocks) ||
      nrow(registry$blocks) == 0L
  ) {
    return(NULL)
  }

  blocks <- registry$blocks[
    registry$blocks$implemented &
      registry$blocks$n_members == 4L &
      registry$blocks$level == "group",
    ,
    drop = FALSE
  ]
  if (nrow(blocks) == 0L) {
    return(NULL)
  }

  block_summaries <- lapply(seq_len(nrow(blocks)), function(i) {
    block <- blocks[i, , drop = FALSE]
    members <- registry$members[
      registry$members$block_id0 == block$block_id0[[1L]],
      ,
      drop = FALSE
    ]
    pairs <- registry$pairs[
      registry$pairs$block_id0 == block$block_id0[[1L]],
      ,
      drop = FALSE
    ]
    first_member <- members[order(members$member_id0), , drop = FALSE][1L, ]
    group_counts <- registry_member_group_counts(
      first_member,
      block$n_groups[[1L]]
    )
    location_sd_ratios <- bivariate_q4_location_sd_ratios(object, members)
    scale_sd_values <- bivariate_q4_scale_sd_values(object, members)
    correlations <- bivariate_q4_correlations(object, pairs)

    list(
      n_groups = block$n_groups[[1L]],
      min_group_n = min(group_counts),
      singleton_groups = sum(group_counts < 2L),
      min_location_sd_ratio = min_finite_or_na(location_sd_ratios),
      min_log_sigma_sd = min_finite_or_na(scale_sd_values),
      max_abs_cor = max_abs_finite_or_na(correlations)
    )
  })

  min_groups <- min(vapply(block_summaries, `[[`, numeric(1L), "n_groups"))
  min_group_n <- min(vapply(block_summaries, `[[`, numeric(1L), "min_group_n"))
  singleton_groups <- sum(vapply(
    block_summaries,
    `[[`,
    numeric(1L),
    "singleton_groups"
  ))
  min_location_sd_ratio <- min(vapply(
    block_summaries,
    `[[`,
    numeric(1L),
    "min_location_sd_ratio"
  ))
  min_log_sigma_sd <- min(vapply(
    block_summaries,
    `[[`,
    numeric(1L),
    "min_log_sigma_sd"
  ))
  max_abs_cor <- max(vapply(block_summaries, `[[`, numeric(1L), "max_abs_cor"))

  weak_group_count <- min_groups < 8L
  weak_replication <- min_group_n < 2L
  weak_location_sd <- is.finite(min_location_sd_ratio) &&
    min_location_sd_ratio < 0.05
  weak_scale_sd <- is.finite(min_log_sigma_sd) && min_log_sigma_sd < 0.05
  near_rho_boundary <- random_effect_covariance_near_boundary(
    max_abs_cor,
    rho_boundary
  )
  rho_unavailable <- random_effect_covariance_rho_unavailable(max_abs_cor)

  check_row(
    "biv_q4_random_effect_covariance",
    if (near_rho_boundary) {
      "warning"
    } else if (
      rho_unavailable ||
        weak_group_count ||
        weak_replication ||
        weak_location_sd ||
        weak_scale_sd
    ) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "n_blocks=",
      nrow(blocks),
      "; min_groups=",
      min_groups,
      "; min_group_n=",
      min_group_n,
      "; singleton_groups=",
      singleton_groups,
      "; min_location_sd_ratio=",
      format_check_number(min_location_sd_ratio),
      "; min_log_sigma_sd=",
      format_check_number(min_log_sigma_sd),
      "; max_abs_cor=",
      format_check_number(max_abs_cor),
      "; boundary=",
      format_check_number(rho_boundary)
    ),
    bivariate_q4_re_diagnostic_message(
      near_rho_boundary,
      weak_group_count,
      weak_replication,
      weak_location_sd,
      weak_scale_sd,
      rho_unavailable
    )
  )
}

bivariate_q4_location_sd_ratios <- function(object, members) {
  location_members <- members[members$dpar %in% c("mu1", "mu2"), , drop = FALSE]
  if (nrow(location_members) == 0L) {
    return(NA_real_)
  }
  sdpars <- object$sdpars$mu
  sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
  if (
    is.null(sdpars) ||
      length(sdpars) == 0L ||
      inherits(sigma_values, "error") ||
      !is.list(sigma_values)
  ) {
    return(NA_real_)
  }
  residual_scale <- c(
    mu1 = mean(sigma_values$sigma1, na.rm = TRUE),
    mu2 = mean(sigma_values$sigma2, na.rm = TRUE)
  )
  sd_values <- unname(sdpars[match(location_members$label, names(sdpars))])
  sd_values / residual_scale[location_members$dpar]
}

bivariate_q4_scale_sd_values <- function(object, members) {
  scale_members <- members[
    members$dpar %in% c("sigma1", "sigma2"),
    ,
    drop = FALSE
  ]
  if (nrow(scale_members) == 0L) {
    return(NA_real_)
  }
  sdpars <- object$sdpars$sigma
  if (is.null(sdpars) || length(sdpars) == 0L) {
    return(NA_real_)
  }
  unname(sdpars[match(scale_members$label, names(sdpars))])
}

bivariate_q4_correlations <- function(object, pairs) {
  corpars <- object$corpars$re_cov
  if (is.null(corpars) || length(corpars) == 0L || nrow(pairs) == 0L) {
    return(NA_real_)
  }
  unname(corpars[match(pairs$parameter, names(corpars))])
}

min_finite_or_na <- function(x) {
  x <- x[is.finite(x)]
  if (length(x) == 0L) {
    return(NA_real_)
  }
  min(x)
}

max_finite_or_na <- function(x) {
  x <- x[is.finite(x)]
  if (length(x) == 0L) {
    return(NA_real_)
  }
  max(x)
}

max_abs_finite_or_na <- function(x) {
  x <- x[is.finite(x)]
  if (length(x) == 0L) {
    return(NA_real_)
  }
  max(abs(x))
}

bivariate_q4_re_diagnostic_message <- function(
  near_rho_boundary,
  weak_group_count,
  weak_replication,
  weak_location_sd,
  weak_scale_sd,
  rho_unavailable = FALSE
) {
  if (near_rho_boundary) {
    return(paste(
      "At least one latent q4 group-level correlation is close to +/-1;",
      "profile, simulate, or simplify before interpreting all six correlations."
    ))
  }
  if (rho_unavailable) {
    return(random_effect_covariance_unavailable_message())
  }
  weak <- c(
    if (weak_group_count) "few groups for a four-member covariance block",
    if (weak_replication) {
      "at least one group has fewer than two fitted observations"
    },
    if (weak_location_sd) {
      "at least one location SD is tiny relative to residual scale"
    },
    if (weak_scale_sd) "at least one log-sigma random-effect SD is tiny"
  )
  if (length(weak) > 0L) {
    return(paste(
      "Ordinary q4 location-scale covariance is fitted, but",
      paste(weak, collapse = "; "),
      "so interpret all six latent correlations cautiously."
    ))
  }
  "Ordinary q4 location-scale covariance has replicated groups, non-negligible fitted component SDs, and latent correlations away from the boundary."
}

random_effect_label_is_intercept <- function(label) {
  grepl("^\\(1 \\| [^)]+\\)$", label) || grepl(":\\(Intercept\\)$", label)
}

random_effect_unique_n <- function(x) {
  length(unique(x[is.finite(x)]))
}

random_effect_correlated_block_ranks <- function(re) {
  if (re$n_cors == 0L) {
    return(character())
  }
  term_cor_id <- vapply(
    seq_len(re$n_terms),
    function(k) {
      ids <- unique(re$re_cor_id0[re$term_id0 == k - 1L])
      ids <- ids[ids >= 0L]
      if (length(ids) == 0L) -1L else ids[[1L]]
    },
    integer(1)
  )
  out <- character()
  for (cor_id in unique(term_cor_id[term_cor_id >= 0L])) {
    cols <- which(term_cor_id == cor_id)
    group_id <- re$index[, cols[[1L]]]
    ranks <- vapply(
      split(seq_along(group_id), group_id),
      function(row) {
        qr(re$value[row, cols, drop = FALSE])$rank
      },
      integer(1)
    )
    out <- c(out, paste0(min(ranks), "/", length(cols)))
  }
  names(out) <- re$cor_labels[unique(term_cor_id[term_cor_id >= 0L]) + 1L]
  out
}

check_phylo_replication <- function(object) {
  if (!has_phylo_mu_effect(object)) {
    return(NULL)
  }
  index <- object$model$structured$phylo_mu$observation_node_index
  counts <- tabulate(match(index, unique(index)))
  min_count <- min(counts)
  check_row(
    "phylo_mu_replication",
    if (min_count < 2L) "note" else "ok",
    paste0("min_species_n=", min_count),
    if (min_count < 2L) {
      "At least one observed species has one fitted observation; phylogenetic SD may be weakly identified."
    } else {
      "Every observed species has at least two fitted observations."
    }
  )
}

# Fitted SD values for a structured (phylogenetic, spatial, animal or relmat)
# effect. A scalar one SD per coefficient in `object$sdpars$mu`; a direct-SD surface
# model (`sd_phylo(...) ~ .`, `has_sd_phylo_model == 1`) has NO scalar SD -- it
# fits one SD per group, ADREPORTed/REPORTed as `sd_phylo_group` and surfaced in
# R as `object$sdpars[[dpar]]`. Reading the (absent) scalar for a surface model
# yields NA and mis-fires the diagnostics row as an error (reported by
# A. Mizuno, 2026-07-08); summarise the fitted surface instead.
phylo_mu_diagnostic_sd_values <- function(object, phylo_mu) {
  sd_phylo <- object$model$random_scale$phylo
  is_surface <- is.list(sd_phylo) &&
    !is.null(sd_phylo$n_models) &&
    sd_phylo$n_models > 0L
  if (is_surface) {
    mu_dpars <- phylo_mu_endpoint_dpars(phylo_mu)
    surface_dpars <- Filter(
      function(d) {
        target <- sd_phylo$target_dpar[[d]]
        if (is.null(target) || is.na(target)) {
          target <- "mu"
        }
        target %in% mu_dpars
      },
      sd_phylo$dpars
    )
    if (length(surface_dpars) > 0L) {
      surfaces <- lapply(surface_dpars, function(d) unname(object$sdpars[[d]]))
      endpoint <- vapply(
        surface_dpars,
        function(d) {
          target <- sd_phylo$target_dpar[[d]]
          if (is.null(target) || is.na(target)) "mu" else sub("[0-9]+$", "", target)
        },
        character(1L)
      )
      endpoint <- rep(endpoint, lengths(surfaces))
      values <- unlist(surfaces, use.names = FALSE)
      # A bivariate field can have a surface for one response only; the other
      # response keeps a scalar SD. Coefficients of a response that has a
      # surface are left out: their scalar entries are unused.
      surface_targets <- vapply(
        surface_dpars,
        function(d) {
          target <- sd_phylo$target_dpar[[d]]
          if (is.null(target) || is.na(target)) "mu" else target
        },
        character(1L)
      )
      scalar <- !(mu_dpars %in% surface_targets)
      if (any(scalar)) {
        scalar_sd <- structured_mu_sd_values(object, phylo_mu)
        values <- c(values, scalar_sd$values[scalar])
        endpoint <- c(endpoint, scalar_sd$endpoint[scalar])
      }
      return(list(
        values = values,
        is_surface = TRUE,
        count = length(values),
        endpoint = endpoint,
        is_location = endpoint == "mu",
        n_group = max(lengths(surfaces)),
        n_surface = length(surfaces),
        n_scalar = sum(scalar)
      ))
    }
  }
  structured_mu_sd_values(object, phylo_mu)
}

# Scalar SDs of a structured field, one per coefficient. Each fitted endpoint
# stores its SD in its own block: a field on `sigma` is in
# `object$sdpars$sigma`, not `object$sdpars$mu`.
structured_mu_sd_values <- function(object, structured_mu) {
  sd_label <- phylo_mu_sd_labels(structured_mu, object$model$model_type)
  endpoint <- sub("[0-9]+$", "", phylo_mu_endpoint_dpars(structured_mu))
  block <- rep_len(endpoint, length(sd_label))
  values <- vapply(
    seq_along(sd_label),
    function(i) {
      stored <- c(numeric(), object$sdpars[[block[[i]]]], object$sdpars$mu)
      unname(stored[match(sd_label[[i]], names(stored))])[1L]
    },
    numeric(1L)
  )
  list(
    values = values,
    is_surface = FALSE,
    count = length(sd_label),
    endpoint = block,
    is_location = block == "mu"
  )
}

# The distributional parameters other than the mean whose field has a tiny SD.
# Such an SD is on that parameter's link scale, so it is compared with 0.05
# directly, as for ordinary `sigma` random effects.
weak_structured_link_sd <- function(sd_summary) {
  sd_values <- sd_summary$values
  weak <- !sd_summary$is_location &
    is.finite(sd_values) & sd_values > 0 & sd_values < 0.05
  unique(sd_summary$endpoint[which(weak)])
}

# The `value` text for a direct-SD surface, which has one SD per group. A row
# that pools more than one surface, or a surface and a scalar SD, says so.
structured_sd_surface_text <- function(sd_summary, label, min_sd_ratio) {
  sd_values <- sd_summary$values
  finite_sd <- sd_values[is.finite(sd_values)]
  has_scalar <- sd_summary$n_scalar > 0L
  is_pooled <- sd_summary$n_surface > 1L || has_scalar
  pooled <- if (is_pooled) "pooled_" else ""
  paste0(
    "; n_group=",
    sd_summary$n_group,
    if (is_pooled) {
      paste0("; n_surface=", sd_summary$n_surface)
    } else {
      ""
    },
    if (has_scalar) {
      paste0("; n_scalar_sd=", sd_summary$n_scalar)
    } else {
      ""
    },
    "; ",
    pooled,
    label,
    "_sd_range=[",
    format_check_number(min_finite_or_na(finite_sd)),
    ",",
    format_check_number(max_finite_or_na(finite_sd)),
    "]",
    "; ",
    pooled,
    "median_",
    label,
    "_sd=",
    format_check_number(
      if (length(finite_sd) > 0L) stats::median(finite_sd) else NA_real_
    ),
    if (is.finite(min_sd_ratio)) {
      paste0("; min_sd_ratio=", format_check_number(min_sd_ratio))
    } else {
      ""
    }
  )
}

structured_link_sd_message <- function(dpars, weak_replication) {
  scale <- ifelse(
    dpars == "sigma",
    "log-sigma scale",
    paste0("link scale of `", dpars, "`")
  )
  paste(c(
    paste0(
      "A fitted SD on the ",
      paste(scale, collapse = " and the "),
      " is below 0.05; the structured field on ",
      paste0("`", dpars, "`", collapse = " and "),
      " may be weakly identified."
    ),
    if (weak_replication) {
      "At least one level also has fewer than two fitted observations."
    }
  ), collapse = " ")
}

check_phylo_mu_diagnostics <- function(object) {
  if (!has_phylo_mu_effect(object)) {
    return(NULL)
  }

  phylo_mu <- object$model$structured$phylo_mu
  index <- phylo_mu$observation_node_index
  counts <- tabulate(match(index, unique(index)))
  min_count <- if (length(counts) > 0L) min(counts) else NA_integer_
  n_species <- length(counts)
  weak_replication <- is.finite(min_count) && min_count < 2L

  sd_summary <- phylo_mu_diagnostic_sd_values(object, phylo_mu)
  sd_values <- sd_summary$values
  is_surface <- sd_summary$is_surface
  sd_count <- sd_summary$count
  finite_positive_sd <- length(sd_values) > 0L &&
    all(is.finite(sd_values)) &&
    all(sd_values > 0)

  residual_scale <- spatial_mu_residual_scale(object)
  sd_ratios <- if (finite_positive_sd && is.finite(residual_scale)) {
    sd_values / residual_scale
  } else {
    NA_real_
  }
  # A ratio to the residual SD has a meaning only for a location field; an SD
  # on the log-sigma scale is not compared with it.
  if (finite_positive_sd) {
    sd_ratios <- rep_len(sd_ratios, length(sd_values))
    sd_ratios[!sd_summary$is_location] <- NA_real_
  }
  finite_sd_ratios <- sd_ratios[is.finite(sd_ratios)]
  has_scale_ratio <- length(finite_sd_ratios) > 0L
  min_sd <- if (finite_positive_sd) min(sd_values) else NA_real_
  min_sd_ratio <- if (has_scale_ratio) {
    min(finite_sd_ratios)
  } else {
    NA_real_
  }
  weak_sd <- !finite_positive_sd ||
    (has_scale_ratio && any(finite_sd_ratios < 0.05))
  weak_link_dpars <- weak_structured_link_sd(sd_summary)
  weak_link_sd <- length(weak_link_dpars) > 0L
  sd_text <- if (is_surface) {
    structured_sd_surface_text(sd_summary, "phylo", min_sd_ratio)
  } else if (sd_count == 1L) {
    paste0(
      "; phylo_sd=",
      format_check_number(sd_values),
      if (has_scale_ratio) {
        paste0("; sd_ratio=", format_check_number(sd_ratios))
      } else {
        ""
      }
    )
  } else {
    paste0(
      "; n_coef=",
      sd_count,
      "; min_phylo_sd=",
      format_check_number(min_sd),
      if (has_scale_ratio) {
        paste0("; min_sd_ratio=", format_check_number(min_sd_ratio))
      } else {
        ""
      }
    )
  }

  check_row(
    "phylo_mu_diagnostics",
    if (!finite_positive_sd) {
      "error"
    } else if (weak_replication || weak_sd || weak_link_sd) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "group=",
      phylo_mu$group,
      "; n_species=",
      n_species,
      "; min_species_n=",
      min_count,
      sd_text
    ),
    if (weak_link_sd && !weak_sd) {
      structured_link_sd_message(weak_link_dpars, weak_replication)
    } else {
      phylo_mu_diagnostic_message(
        finite_positive_sd,
        weak_replication,
        weak_sd,
        has_scale_ratio
      )
    }
  )
}

phylo_mu_diagnostic_message <- function(
  finite_positive_sd,
  weak_replication,
  weak_sd,
  has_scale_ratio = TRUE
) {
  if (!finite_positive_sd) {
    return(paste(
      "The fitted phylogenetic SD is non-positive or non-finite;",
      "inspect convergence, tree input, and the fitted structured effect."
    ))
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one species has fewer than two fitted observations and the",
      "phylogenetic SD is tiny relative to residual scale; interpret the",
      "phylogenetic field cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one species has fewer than two fitted observations;",
      "interpret conditional phylogenetic effects and SDs cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "The phylogenetic SD is tiny relative to residual scale; the structured",
      "phylogenetic field may be weakly identified."
    ))
  }
  if (!isTRUE(has_scale_ratio)) {
    return(paste(
      "The phylogenetic random effect has replicated species and a finite",
      "positive fitted SD."
    ))
  }
  paste(
    "The phylogenetic random effect has replicated species and a non-negligible",
    "fitted SD relative to residual scale."
  )
}

check_spatial_mu_diagnostics <- function(object) {
  if (!has_spatial_mu_effect(object)) {
    return(NULL)
  }

  spatial_mu <- object$model$structured$phylo_mu
  index <- spatial_mu$observation_node_index
  counts <- tabulate(match(index, unique(index)))
  min_count <- if (length(counts) > 0L) min(counts) else NA_integer_
  n_sites <- length(counts)
  weak_replication <- is.finite(min_count) && min_count < 2L

  sd_label <- phylo_mu_sd_labels(spatial_mu, object$model$model_type)
  sd_summary <- phylo_mu_diagnostic_sd_values(object, spatial_mu)
  sd_values <- sd_summary$values
  finite_positive_sd <- length(sd_values) >= length(sd_label) &&
    all(is.finite(sd_values)) &&
    all(sd_values > 0)

  residual_scale <- spatial_mu_residual_scale(object)
  sd_ratios <- if (finite_positive_sd && is.finite(residual_scale)) {
    sd_values / residual_scale
  } else {
    NA_real_
  }
  # A ratio to the residual SD has a meaning only for a location field.
  if (finite_positive_sd) {
    sd_ratios <- rep_len(sd_ratios, length(sd_values))
    sd_ratios[!sd_summary$is_location] <- NA_real_
  }
  finite_sd_ratios <- sd_ratios[is.finite(sd_ratios)]
  has_scale_ratio <- length(finite_sd_ratios) > 0L
  min_sd <- if (finite_positive_sd) min(sd_values) else NA_real_
  min_sd_ratio <- if (has_scale_ratio) {
    min(finite_sd_ratios)
  } else {
    NA_real_
  }
  weak_sd <- !finite_positive_sd ||
    (has_scale_ratio && any(finite_sd_ratios < 0.05))
  weak_link_dpars <- weak_structured_link_sd(sd_summary)
  weak_link_sd <- length(weak_link_dpars) > 0L

  coord_range <- spatial_mu$precision$range
  sd_text <- if (sd_summary$is_surface) {
    structured_sd_surface_text(sd_summary, "spatial", min_sd_ratio)
  } else if (length(sd_label) == 1L) {
    paste0(
      "; spatial_sd=",
      format_check_number(sd_values),
      "; sd_ratio=",
      format_check_number(sd_ratios)
    )
  } else {
    paste0(
      "; n_coef=",
      length(sd_label),
      "; min_spatial_sd=",
      format_check_number(min_sd),
      "; min_sd_ratio=",
      format_check_number(min_sd_ratio)
    )
  }
  check_row(
    "spatial_mu_diagnostics",
    if (!finite_positive_sd) {
      "error"
    } else if (weak_replication || weak_sd || weak_link_sd) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "group=",
      spatial_mu$group,
      "; n_sites=",
      n_sites,
      "; min_site_n=",
      min_count,
      "; coord_range=",
      format_check_number(coord_range),
      sd_text
    ),
    if (weak_link_sd && !weak_sd) {
      structured_link_sd_message(weak_link_dpars, weak_replication)
    } else {
      spatial_mu_diagnostic_message(
        finite_positive_sd,
        weak_replication,
        weak_sd,
        has_scale_ratio
      )
    }
  )
}

# Keep the mesh route distinct from the coordinate-spatial diagnostic above:
# its field is projected from vertices and its reported scale is the raw GMRF
# multiplier, not a coordinate-range or uniform marginal-SD estimate.
check_mesh_spatial_mu_diagnostics <- function(object) {
  mesh <- object$model$structured$mesh_spatial_mu
  if (is.null(mesh) || !isTRUE(mesh$has)) {
    return(NULL)
  }
  field_scale <- unname(object$sdpars$mu[[mesh$label]])
  finite_positive <- length(field_scale) == 1L && is.finite(field_scale) &&
    field_scale > 0
  check_row(
    "mesh_spatial_mu_diagnostics",
    if (finite_positive) "note" else "error",
    paste0(
      "group=", mesh$group,
      "; n_vertices=", mesh$n_re,
      "; kappa_fixed=", format_check_number(mesh$kappa_fixed),
      "; field_scale=", format_check_number(field_scale)
    ),
    if (finite_positive) {
      paste(
        "Fixed-kappa mesh spatial field has point-recovery evidence only for",
        "the exact tested n=128 and n=256 fixed-domain designs; intervals,",
        "coverage, projected marginal-SD inference, and range are not claimed."
      )
    } else {
      paste(
        "The fitted fixed-kappa mesh GMRF field scale is non-positive or non-finite;",
        "inspect convergence, the projected CRS, mesh-to-retained-row alignment,",
        "and the fixed kappa/mesh construction."
      )
    }
  )
}

spatial_mu_residual_scale <- function(object) {
  if (!object$model$model_type %in% c("gaussian", "biv_gaussian")) {
    return(NA_real_)
  }
  sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
  if (inherits(sigma_values, "error")) {
    return(NA_real_)
  }
  if (is.list(sigma_values)) {
    sigma_values <- unlist(sigma_values, use.names = FALSE)
  }
  mean(sigma_values, na.rm = TRUE)
}

spatial_mu_diagnostic_message <- function(
  finite_positive_sd,
  weak_replication,
  weak_sd,
  has_scale_ratio = TRUE
) {
  if (!finite_positive_sd) {
    return(paste(
      "The fitted spatial SD is non-positive or non-finite;",
      "inspect convergence, coordinate input, and the fitted structured effect."
    ))
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one spatial site has fewer than two fitted observations and",
      "the spatial SD is tiny relative to the residual scale; interpret the",
      "coordinate spatial field cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one spatial site has fewer than two fitted observations;",
      "interpret conditional spatial effects and the spatial SD cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "The spatial SD is tiny relative to the residual scale; the coordinate",
      "spatial field may be weakly identified."
    ))
  }
  if (!isTRUE(has_scale_ratio)) {
    return(paste(
      "The coordinate spatial random intercept has replicated sites and a",
      "finite positive fitted SD."
    ))
  }
  paste(
    "The coordinate spatial random intercept has replicated sites and a",
    "non-negligible fitted SD relative to the residual scale."
  )
}

check_known_relatedness_mu_diagnostics <- function(object) {
  structured_mu <- object$model$structured$phylo_mu
  type <- structured_mu_type(structured_mu)
  if (!type %in% c("animal", "relmat")) {
    return(NULL)
  }

  index <- structured_mu$observation_node_index
  counts <- tabulate(match(index, unique(index)))
  min_count <- if (length(counts) > 0L) min(counts) else NA_integer_
  weak_replication <- is.finite(min_count) && min_count < 2L
  sd_label <- phylo_mu_sd_labels(structured_mu, object$model$model_type)
  sd_summary <- phylo_mu_diagnostic_sd_values(object, structured_mu)
  sd_values <- sd_summary$values
  finite_positive_sd <- length(sd_values) >= length(sd_label) &&
    all(is.finite(sd_values)) &&
    all(sd_values > 0)
  residual_scale <- spatial_mu_residual_scale(object)
  sd_ratios <- if (finite_positive_sd && is.finite(residual_scale)) {
    sd_values / residual_scale
  } else {
    NA_real_
  }
  # A ratio to the residual SD has a meaning only for a location field.
  if (finite_positive_sd) {
    sd_ratios <- rep_len(sd_ratios, length(sd_values))
    sd_ratios[!sd_summary$is_location] <- NA_real_
  }
  finite_sd_ratios <- sd_ratios[is.finite(sd_ratios)]
  min_sd <- if (finite_positive_sd) min(sd_values) else NA_real_
  min_sd_ratio <- if (length(finite_sd_ratios) > 0L) {
    min(finite_sd_ratios)
  } else {
    NA_real_
  }
  weak_sd <- !finite_positive_sd ||
    any(finite_sd_ratios < 0.05)
  weak_link_dpars <- weak_structured_link_sd(sd_summary)
  weak_link_sd <- length(weak_link_dpars) > 0L
  has_scale_ratio <- length(finite_sd_ratios) > 0L
  sd_text <- if (sd_summary$is_surface) {
    structured_sd_surface_text(sd_summary, "structured", min_sd_ratio)
  } else if (length(sd_label) == 1L) {
    paste0(
      "; structured_sd=",
      format_check_number(sd_values),
      "; sd_ratio=",
      format_check_number(sd_ratios)
    )
  } else {
    paste0(
      "; n_coef=",
      length(sd_label),
      "; min_structured_sd=",
      format_check_number(min_sd),
      "; min_sd_ratio=",
      format_check_number(min_sd_ratio)
    )
  }

  check_row(
    paste0(type, "_mu_diagnostics"),
    if (!finite_positive_sd) {
      "error"
    } else if (weak_replication || weak_sd || weak_link_sd) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "group=",
      structured_mu$group,
      "; n_nodes=",
      structured_mu$n_re,
      "; n_observed=",
      length(unique(index)),
      "; min_group_n=",
      min_count,
      "; matrix_type=",
      structured_mu$precision$matrix_type,
      sd_text
    ),
    if (weak_link_sd && !weak_sd) {
      structured_link_sd_message(weak_link_dpars, weak_replication)
    } else {
      known_relatedness_mu_diagnostic_message(
        type,
        finite_positive_sd,
        weak_replication,
        weak_sd,
        has_scale_ratio
      )
    }
  )
}

known_relatedness_mu_diagnostic_message <- function(
  type,
  finite_positive_sd,
  weak_replication,
  weak_sd,
  has_scale_ratio = TRUE
) {
  label <- if (identical(type, "animal")) "animal-model" else "relatedness"
  if (!finite_positive_sd) {
    return(paste(
      "The fitted",
      label,
      "SD is non-positive or non-finite; inspect convergence and the supplied matrix."
    ))
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one observed level has fewer than two fitted observations and",
      "the",
      label,
      "SD is tiny relative to residual scale; interpret the structured effect cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one observed level has fewer than two fitted observations;",
      "interpret conditional",
      label,
      "effects and the structured SD cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "The",
      label,
      "SD is tiny relative to residual scale; the structured effect may be weakly identified."
    ))
  }
  if (!isTRUE(has_scale_ratio)) {
    return(paste(
      "The",
      label,
      "random intercept has replicated observed levels and a finite positive fitted SD."
    ))
  }
  paste(
    "The",
    label,
    "random intercept has replicated observed levels and a non-negligible fitted SD relative to residual scale."
  )
}

check_phylo_direct_sd_model <- function(object) {
  sd_phylo <- object$model$random_scale$phylo
  if (
    !is.list(sd_phylo) ||
      is.null(sd_phylo$n_models) ||
      sd_phylo$n_models == 0L
  ) {
    return(NULL)
  }

  rows <- lapply(sd_phylo$dpars, function(dpar) {
    group <- unname(sd_phylo$group[[dpar]])
    target <- unname(sd_phylo$target_dpar[[dpar]])
    if (is.null(target) || is.na(target)) {
      target <- "mu"
    }
    group_levels <- sd_phylo$group_levels_list[[dpar]]
    observation_sd_row0 <- sd_phylo$observation_sd_row0_list[[dpar]]
    if (is.null(observation_sd_row0)) {
      observation_sd_row0 <- sd_phylo$observation_sd_row0
    }
    counts <- tabulate(
      observation_sd_row0 + 1L,
      nbins = length(group_levels)
    )
    min_count <- if (length(counts) > 0L) min(counts) else NA_integer_
    n_species <- length(group_levels)

    sd_values <- object$sdpars[[dpar]]
    finite_sd <- sd_values[is.finite(sd_values)]
    sd_min <- min_finite_or_na(finite_sd)
    sd_max <- max_finite_or_na(finite_sd)
    positive_sd <- finite_sd[finite_sd > 0]
    max_sd_ratio <- if (length(positive_sd) > 0L) {
      max(positive_sd) / min(positive_sd)
    } else {
      NA_real_
    }

    invalid_sd <- length(sd_values) == 0L ||
      length(finite_sd) != length(sd_values) ||
      any(sd_values <= 0, na.rm = TRUE)
    weak_replication <- is.finite(min_count) && min_count < 2L

    check_row(
      "phylo_direct_sd_model",
      if (invalid_sd) {
        "error"
      } else if (weak_replication) {
        "note"
      } else {
        "ok"
      },
      paste0(
        "dpar=",
        dpar,
        "; target=",
        target,
        "; group=",
        group,
        "; n_species=",
        n_species,
        "; min_species_n=",
        min_count,
        "; sd_range=[",
        format_check_number(sd_min),
        ",",
        format_check_number(sd_max),
        "]",
        "; max_sd_ratio=",
        format_check_number(max_sd_ratio)
      ),
      phylo_direct_sd_message(dpar, invalid_sd, weak_replication)
    )
  })

  do.call(rbind, rows)
}

phylo_direct_sd_message <- function(dpar, invalid_sd, weak_replication) {
  if (invalid_sd) {
    return(paste0(
      "The fitted ",
      dpar,
      " surface contains non-finite or non-positive values."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one observed species has fewer than two fitted observations;",
      dpar,
      "recovery can be weak even when the fitted model converges."
    ))
  }
  paste(
    "The",
    dpar,
    "direct-SD model has replicated species and a finite",
    "positive fitted species-level SD surface."
  )
}

# Shared shift in the latent phylogenetic field when its SD depends on
# covariates. The latent field u has prior N(0, Q^-1) with the root fixed at 0,
# and the mean receives u_i * SD_i. A common shift delta in u therefore adds
# delta * SD_i(x) to the mean: a curved function of the SD covariates that can
# stand in for curvature missing from the location formula, producing separate
# optima. z = 1'Qu / sqrt(1'Q1) is the prior-precision-weighted shift in prior
# SD units (standard normal under the prior; z^2 / 2 is its prior cost). See
# docs/design/277-sd-phylo-root-offset-identifiability.md.
phylo_shared_shift_threshold_note <- 2
phylo_shared_shift_threshold_warning <- 3

phylo_shared_shift_statistic <- function(Q, u) {
  Q1 <- as.numeric(Matrix::rowSums(Q))
  one_Q_one <- sum(Q1)
  if (
    length(Q1) != length(u) ||
      !is.finite(one_Q_one) ||
      one_Q_one <= 0 ||
      any(!is.finite(u))
  ) {
    return(NULL)
  }
  one_Q_u <- sum(Q1 * u)
  list(
    shift = one_Q_u / one_Q_one,
    z = one_Q_u / sqrt(one_Q_one),
    prior_cost = one_Q_u^2 / (2 * one_Q_one)
  )
}

check_phylo_sd_shared_shift <- function(object) {
  sd_phylo <- object$model$random_scale$phylo
  if (
    !is.list(sd_phylo) ||
      is.null(sd_phylo$n_models) ||
      sd_phylo$n_models == 0L
  ) {
    return(NULL)
  }
  phylo_mu <- object$model$structured$phylo_mu
  Q <- phylo_mu$precision$precision
  latent <- object$random_effects$phylo_mu$latent
  if (is.null(Q) || is.null(latent)) {
    return(NULL)
  }
  n_node <- nrow(Q)
  endpoints <- phylo_mu_endpoint_dpars(phylo_mu)
  if (n_node < 1L || length(latent) != n_node * length(endpoints)) {
    return(NULL)
  }

  rows <- lapply(sd_phylo$dpars, function(dpar) {
    X <- sd_phylo$X_list[[dpar]]
    if (is.null(X) || NCOL(X) < 2L) {
      # An intercept-only SD scales the field by a constant, so a shared
      # shift is absorbed by the location intercept and cannot bend the mean.
      return(NULL)
    }
    target <- unname(sd_phylo$target_dpar[[dpar]])
    if (is.null(target) || is.na(target)) {
      target <- "mu"
    }
    k <- match(target, endpoints)
    if (is.na(k)) {
      return(NULL)
    }
    u <- unname(latent[(k - 1L) * n_node + seq_len(n_node)])
    stat <- phylo_shared_shift_statistic(Q, u)
    if (is.null(stat)) {
      return(NULL)
    }
    sd_values <- object$sdpars[[dpar]]
    finite_sd <- sd_values[is.finite(sd_values)]
    mean_shift <- stat$shift * c(
      min_finite_or_na(finite_sd),
      max_finite_or_na(finite_sd)
    )
    abs_z <- abs(stat$z)
    status <- if (abs_z >= phylo_shared_shift_threshold_warning) {
      "warning"
    } else if (abs_z >= phylo_shared_shift_threshold_note) {
      "note"
    } else {
      "ok"
    }
    check_row(
      "phylo_sd_shared_shift",
      status,
      paste0(
        "dpar=",
        dpar,
        "; target=",
        target,
        "; z_shared=",
        format_check_number(stat$z),
        "; latent_shift=",
        format_check_number(stat$shift),
        "; mean_shift_range=[",
        format_check_number(min(mean_shift)),
        ",",
        format_check_number(max(mean_shift)),
        "]"
      ),
      phylo_shared_shift_message(dpar, status)
    )
  })

  rows <- Filter(Negate(is.null), rows)
  if (length(rows) == 0L) {
    return(NULL)
  }
  do.call(rbind, rows)
}

phylo_shared_shift_message <- function(dpar, status) {
  if (identical(status, "ok")) {
    return(paste(
      "The fitted phylogenetic effects show no large shared shift, so the",
      dpar,
      "covariates are not visibly standing in for curvature in the mean."
    ))
  }
  paste(
    "The fitted phylogenetic effects share a large common shift. Because",
    dpar,
    "depends on covariates, that shift adds shift x SD to every mean, a curved",
    "function of those covariates, so the location coefficients may be",
    "compensating for curvature the mean model lacks, and other starts can",
    "reach a different optimum. Check the mean for missing curvature (for",
    "example quadratic terms), refit from other starting values, and interpret",
    "the location coefficients with care. See",
    "docs/design/277-sd-phylo-root-offset-identifiability.md."
  )
}

check_biv_phylo_mu_covariance <- function(object, rho_boundary) {
  if (
    !identical(object$model$model_type, "biv_gaussian") ||
      !has_phylo_mu_effect(object)
  ) {
    return(NULL)
  }

  phylo_mu <- object$model$structured$phylo_mu
  if (!identical(as.integer(phylo_mu$q), 2L)) {
    return(NULL)
  }

  rho <- object$corpars$phylo
  rho_finite <- length(rho) > 0L && all(is.finite(rho))
  rho_abs <- if (rho_finite) {
    max(abs(rho))
  } else {
    NA_real_
  }
  near_rho_boundary <- random_effect_covariance_near_boundary(
    rho_abs,
    rho_boundary
  )
  rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

  index <- phylo_mu$observation_node_index
  counts <- tabulate(match(index, unique(index)))
  min_count <- if (length(counts) > 0L) {
    min(counts)
  } else {
    NA_integer_
  }
  n_species <- length(counts)
  weak_replication <- is.finite(min_count) && min_count < 2L

  sd_ratios <- bivariate_phylo_mu_sd_ratios(object)
  finite_sd_ratios <- sd_ratios[is.finite(sd_ratios)]
  min_sd_ratio <- if (length(finite_sd_ratios) > 0L) {
    min(finite_sd_ratios)
  } else {
    NA_real_
  }
  weak_sd <- length(sd_ratios) == 0L ||
    length(finite_sd_ratios) != length(sd_ratios) ||
    any(finite_sd_ratios < 0.05)
  same_group_covariance <- bivariate_phylo_mu_has_same_group_covariance(object)

  check_row(
    "biv_phylo_mu_covariance",
    if (near_rho_boundary) {
      "warning"
    } else if (
      rho_unavailable || weak_replication || weak_sd || same_group_covariance
    ) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "group=",
      phylo_mu$group,
      "; rho_abs=",
      format_check_number(rho_abs),
      "; boundary=",
      format_check_number(rho_boundary),
      "; n_species=",
      n_species,
      "; min_species_n=",
      min_count,
      "; min_sd_ratio=",
      format_check_number(min_sd_ratio),
      "; same_group_covariance=",
      tolower(as.character(same_group_covariance))
    ),
    bivariate_phylo_mu_diagnostic_message(
      near_rho_boundary,
      weak_replication,
      weak_sd,
      same_group_covariance,
      rho_unavailable
    )
  )
}

check_biv_structured_q2_covariance <- function(object, rho_boundary) {
  if (
    !identical(object$model$model_type, "biv_gaussian") ||
      !has_structured_mu_effect(object)
  ) {
    return(NULL)
  }

  structured_mu <- object$model$structured$phylo_mu
  if (!identical(as.integer(structured_mu$q), 2L)) {
    return(NULL)
  }
  structured_type <- structured_mu_type(structured_mu)
  if (identical(structured_type, "phylo")) {
    return(NULL)
  }

  cor_key <- structured_mu_correlation_key(structured_mu)
  correlations <- object$corpars[[cor_key]]
  rho_abs <- max_abs_finite_or_na(correlations)
  near_rho_boundary <- random_effect_covariance_near_boundary(
    rho_abs,
    rho_boundary
  )
  rho_unavailable <- random_effect_covariance_rho_unavailable(rho_abs)

  index <- structured_mu$observation_node_index
  counts <- tabulate(match(index, unique(index)))
  min_count <- if (length(counts) > 0L) {
    min(counts)
  } else {
    NA_integer_
  }
  n_levels <- length(counts)
  weak_replication <- is.finite(min_count) && min_count < 2L

  sd_ratios <- bivariate_structured_q2_sd_ratios(object, structured_mu)
  finite_sd_ratios <- sd_ratios[is.finite(sd_ratios)]
  min_sd_ratio <- if (length(finite_sd_ratios) > 0L) {
    min(finite_sd_ratios)
  } else {
    NA_real_
  }
  weak_sd <- length(sd_ratios) == 0L ||
    length(finite_sd_ratios) != length(sd_ratios) ||
    any(finite_sd_ratios < 0.05)

  check_row(
    paste0("biv_", structured_type, "_q2_covariance"),
    if (near_rho_boundary) {
      "warning"
    } else if (rho_unavailable || weak_replication || weak_sd) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "group=",
      structured_mu$group,
      "; rho_abs=",
      format_check_number(rho_abs),
      "; boundary=",
      format_check_number(rho_boundary),
      "; n_levels=",
      n_levels,
      "; min_level_n=",
      min_count,
      "; min_sd_ratio=",
      format_check_number(min_sd_ratio)
    ),
    bivariate_structured_q2_diagnostic_message(
      structured_q4_diagnostic_title(structured_type),
      near_rho_boundary,
      weak_replication,
      weak_sd,
      rho_unavailable
    )
  )
}

check_biv_structured_q4_covariance <- function(object, rho_boundary) {
  if (
    !identical(object$model$model_type, "biv_gaussian") ||
      !has_structured_mu_effect(object)
  ) {
    return(NULL)
  }

  phylo_mu <- object$model$structured$phylo_mu
  if (!identical(as.integer(phylo_mu$q), 4L)) {
    return(NULL)
  }
  structured_type <- structured_mu_type(phylo_mu)
  cor_key <- structured_mu_correlation_key(phylo_mu)
  type_title <- structured_q4_diagnostic_title(structured_type)
  count_label <- if (identical(structured_type, "phylo")) {
    "n_species"
  } else {
    "n_levels"
  }
  min_count_label <- if (identical(structured_type, "phylo")) {
    "min_species_n"
  } else {
    "min_level_n"
  }

  index <- phylo_mu$observation_node_index
  counts <- tabulate(match(index, unique(index)))
  min_count <- if (length(counts) > 0L) min(counts) else NA_integer_
  n_levels <- length(counts)
  weak_level_count <- n_levels < 8L
  weak_replication <- is.finite(min_count) && min_count < 2L

  sd_summaries <- bivariate_phylo_q4_sd_summaries(object, phylo_mu)
  correlations <- object$corpars[[cor_key]]
  max_abs_cor <- max_abs_finite_or_na(correlations)

  weak_location_sd <- is.finite(sd_summaries$min_location_sd_ratio) &&
    sd_summaries$min_location_sd_ratio < 0.05
  weak_scale_sd <- is.finite(sd_summaries$min_log_sigma_sd) &&
    sd_summaries$min_log_sigma_sd < 0.05
  near_rho_boundary <- random_effect_covariance_near_boundary(
    max_abs_cor,
    rho_boundary
  )
  rho_unavailable <- random_effect_covariance_rho_unavailable(max_abs_cor)

  check_row(
    paste0("biv_", structured_type, "_q4_covariance"),
    if (near_rho_boundary) {
      "warning"
    } else if (
      rho_unavailable ||
        weak_level_count ||
        weak_replication ||
        weak_location_sd ||
        weak_scale_sd
    ) {
      "note"
    } else {
      "ok"
    },
    paste0(
      "group=",
      phylo_mu$group,
      "; block=",
      paste(unique(phylo_mu_endpoint_blocks(phylo_mu)), collapse = "/"),
      "; covariance_mode=",
      phylo_mu_covariance_mode(phylo_mu),
      "; q=4",
      "; ",
      count_label,
      "=",
      n_levels,
      "; ",
      min_count_label,
      "=",
      min_count,
      "; min_location_sd_ratio=",
      format_check_number(sd_summaries$min_location_sd_ratio),
      "; min_log_sigma_sd=",
      format_check_number(sd_summaries$min_log_sigma_sd),
      "; max_abs_cor=",
      format_check_number(max_abs_cor),
      "; boundary=",
      format_check_number(rho_boundary)
    ),
    bivariate_phylo_q4_diagnostic_message(
      type_title,
      near_rho_boundary,
      weak_level_count,
      weak_replication,
      weak_location_sd,
      weak_scale_sd,
      rho_unavailable
    )
  )
}

bivariate_structured_q2_sd_ratios <- function(object, structured_mu) {
  sdpars <- object$sdpars$mu
  if (is.null(sdpars) || length(sdpars) == 0L) {
    return(numeric())
  }
  labels <- phylo_mu_sd_labels(structured_mu, object$model$model_type)
  dpars <- phylo_mu_dpars(structured_mu)
  sd_values <- unname(sdpars[match(labels, names(sdpars))])
  sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
  if (inherits(sigma_values, "error") || !is.list(sigma_values)) {
    return(rep(NA_real_, length(sd_values)))
  }
  residual_scale <- c(
    mu1 = mean(sigma_values$sigma1, na.rm = TRUE),
    mu2 = mean(sigma_values$sigma2, na.rm = TRUE)
  )
  sd_values / residual_scale[dpars]
}

bivariate_structured_q2_diagnostic_message <- function(
  type_title,
  near_rho_boundary,
  weak_replication,
  weak_sd,
  rho_unavailable = FALSE
) {
  if (near_rho_boundary && (weak_replication || weak_sd)) {
    return(paste(
      "The fitted",
      tolower(type_title),
      "q2 location correlation is close to +/-1 and replication or",
      "structured SD evidence is weak; inspect profiles, simulation, or a",
      "simpler structured-effect model before interpreting it."
    ))
  }
  if (near_rho_boundary) {
    return(paste(
      "The fitted",
      tolower(type_title),
      "q2 location correlation is close to +/-1; inspect likelihood profiles",
      "or compare against a model without the structured covariance before",
      "interpreting it."
    ))
  }
  if (rho_unavailable) {
    return(random_effect_covariance_unavailable_message())
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one observed level has fewer than two fitted observations and",
      "at least one",
      tolower(type_title),
      "location SD is tiny relative to its matching residual scale; interpret",
      "the structured q2 correlation cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one observed level has fewer than two fitted observations;",
      "interpret the structured q2 correlation cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "At least one",
      tolower(type_title),
      "location SD is tiny relative to its matching residual scale; the",
      "structured q2 correlation may be weakly identified."
    ))
  }
  paste(
    type_title,
    "q2 location covariance has replicated levels, non-negligible fitted",
    "component SDs, and a latent correlation away from the boundary."
  )
}

bivariate_phylo_q4_sd_summaries <- function(object, phylo_mu) {
  sdpars <- object$sdpars$mu
  labels <- phylo_mu_sd_labels(phylo_mu, object$model$model_type)
  dpars <- phylo_mu_dpars(phylo_mu)
  sd_values <- unname(sdpars[match(labels, names(sdpars))])

  location <- dpars %in% c("mu1", "mu2")
  scale <- dpars %in% c("sigma1", "sigma2")
  sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
  if (!inherits(sigma_values, "error") && is.list(sigma_values)) {
    residual_scale <- c(
      mu1 = mean(sigma_values$sigma1, na.rm = TRUE),
      mu2 = mean(sigma_values$sigma2, na.rm = TRUE)
    )
    location_ratios <- sd_values[location] / residual_scale[dpars[location]]
  } else {
    location_ratios <- rep(NA_real_, sum(location))
  }

  list(
    min_location_sd_ratio = min_finite_or_na(location_ratios),
    min_log_sigma_sd = min_finite_or_na(sd_values[scale])
  )
}

bivariate_phylo_q4_diagnostic_message <- function(
  type_title,
  near_rho_boundary,
  weak_level_count,
  weak_replication,
  weak_location_sd,
  weak_scale_sd,
  rho_unavailable = FALSE
) {
  if (near_rho_boundary) {
    return(paste(
      "At least one latent",
      tolower(type_title),
      "q4 correlation is close to +/-1;",
      "profile, simulate, or simplify before interpreting the structured correlations."
    ))
  }
  if (rho_unavailable) {
    return(random_effect_covariance_unavailable_message())
  }
  weak <- c(
    if (weak_level_count) {
      paste("few levels for a four-endpoint", tolower(type_title), "block")
    },
    if (weak_replication) {
      "at least one observed level has fewer than two fitted observations"
    },
    if (weak_location_sd) {
      paste(
        "at least one",
        tolower(type_title),
        "location SD is tiny relative to residual scale"
      )
    },
    if (weak_scale_sd) {
      paste("at least one", tolower(type_title), "log-sigma SD is tiny")
    }
  )
  if (length(weak) > 0L) {
    return(paste(
      type_title,
      "q4 location-scale covariance is fitted, but",
      paste(weak, collapse = "; "),
      "so interpret all six latent structured correlations cautiously."
    ))
  }
  paste(
    type_title,
    "q4 location-scale covariance has replicated levels, non-negligible fitted component SDs, and latent correlations away from the boundary."
  )
}

structured_q4_diagnostic_title <- function(structured_type) {
  switch(
    structured_type,
    phylo = "Phylogenetic",
    spatial = "Spatial",
    animal = "Animal-model",
    relmat = "relmat",
    structured_type
  )
}

bivariate_phylo_mu_has_same_group_covariance <- function(object) {
  blocks <- object$model$random$covariance_blocks
  if (
    is.null(blocks) ||
      is.null(blocks$blocks) ||
      is.null(blocks$members) ||
      nrow(blocks$blocks) == 0L ||
      nrow(blocks$members) == 0L
  ) {
    return(FALSE)
  }
  phylo_group <- object$model$structured$phylo_mu$group
  candidate_blocks <- blocks$blocks$block_id0[
    blocks$blocks$level == "group" &
      blocks$blocks$group == phylo_group &
      blocks$blocks$implemented
  ]
  if (length(candidate_blocks) == 0L) {
    return(FALSE)
  }
  any(vapply(
    candidate_blocks,
    function(block_id) {
      members <- blocks$members[blocks$members$block_id0 == block_id, ]
      all(c("mu1", "mu2") %in% members$dpar)
    },
    logical(1L)
  ))
}

bivariate_phylo_mu_sd_ratios <- function(object) {
  sdpars <- object$sdpars$mu
  if (is.null(sdpars) || length(sdpars) == 0L) {
    return(numeric())
  }
  phylo_label <- object$model$structured$phylo_mu$label
  phylo_names <- paste0(c("mu1:", "mu2:"), phylo_label)
  sd_values <- unname(sdpars[phylo_names])
  sigma_values <- tryCatch(stats::sigma(object), error = function(e) e)
  if (inherits(sigma_values, "error") || !is.list(sigma_values)) {
    return(rep(NA_real_, length(sd_values)))
  }
  residual_scale <- c(
    mu1 = mean(sigma_values$sigma1, na.rm = TRUE),
    mu2 = mean(sigma_values$sigma2, na.rm = TRUE)
  )
  sd_values / residual_scale
}

bivariate_phylo_mu_diagnostic_message <- function(
  near_rho_boundary,
  weak_replication,
  weak_sd,
  same_group_covariance = FALSE,
  rho_unavailable = FALSE
) {
  if (near_rho_boundary && same_group_covariance) {
    return(paste(
      "The fitted phylogenetic mean-mean correlation is close to +/-1, and",
      "the model also includes an ordinary group-level covariance for the",
      "same grouping factor; compare simpler structured-effect models before",
      "interpreting separate phylogenetic and non-phylogenetic correlations."
    ))
  }
  if (near_rho_boundary && (weak_replication || weak_sd)) {
    return(paste(
      "The fitted phylogenetic mean-mean correlation is close to +/-1 and",
      "replication or phylogenetic SD evidence is weak; the correlation is",
      "likely weakly identified, and a large standard error on it despite a",
      "clean Hessian (pdHess = TRUE) is the expected symptom, not evidence",
      "against it. Inspect profiles, species replication, or a simpler",
      "structured-effect model before interpreting this correlation."
    ))
  }
  if (near_rho_boundary) {
    return(paste(
      "The fitted phylogenetic mean-mean correlation is close to +/-1; a large",
      "standard error on it despite a clean Hessian (pdHess = TRUE) is the",
      "expected symptom of weak identification. Inspect likelihood profiles or",
      "compare against a model without the bivariate phylogenetic covariance",
      "before interpreting it."
    ))
  }
  if (same_group_covariance && (weak_replication || weak_sd)) {
    return(paste(
      "The model also includes an ordinary group-level covariance for the same",
      "grouping factor, and replication or phylogenetic SD evidence is weak;",
      "inspect profiles or simpler comparison models before interpreting",
      "phylogenetic and non-phylogenetic species correlations as cleanly",
      "separated."
    ))
  }
  if (rho_unavailable) {
    return(random_effect_covariance_unavailable_message())
  }
  if (weak_replication && weak_sd) {
    return(paste(
      "At least one observed species has fewer than two fitted observations",
      "and at least one phylogenetic location SD is tiny relative to its",
      "matching residual scale; interpret the phylogenetic correlation",
      "cautiously."
    ))
  }
  if (weak_replication) {
    return(paste(
      "At least one observed species has fewer than two fitted observations;",
      "interpret the phylogenetic mean-mean correlation cautiously."
    ))
  }
  if (weak_sd) {
    return(paste(
      "At least one phylogenetic location SD is tiny relative to its matching",
      "residual scale; the phylogenetic mean-mean correlation may be weakly",
      "identified."
    ))
  }
  if (same_group_covariance) {
    return(paste(
      "The model also includes an ordinary group-level covariance for the same",
      "grouping factor; inspect profiles or simpler comparison models before",
      "interpreting phylogenetic and non-phylogenetic species correlations as",
      "cleanly separated."
    ))
  }
  "Bivariate phylogenetic location covariance has replicated species and non-negligible fitted SDs relative to residual scales."
}

format_check_number <- function(x) {
  formatC(x, digits = 4L, format = "fg", flag = "#")
}
