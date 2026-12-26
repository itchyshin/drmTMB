# Null-default operator. Base R only exports `%||%` from 4.4.0, but the
# package declares R >= 4.1.0, so keep an internal copy with the same
# definition. Only NULL is replaced; empty vectors and NA are kept.
`%||%` <- function(x, y) {
  if (is.null(x)) y else x
}

drm_valid_name_choices <- function(choices) {
  choices <- as.character(choices)
  unique(choices[!is.na(choices) & nzchar(choices)])
}

# Unknown-name suggestions: every case-sensitive prefix of `x` in `choices`,
# or if none, every case-insensitive `adist` tie within `cutoff`. Return NULL
# when nothing is close so the caller omits a "Did you mean" line.
drm_suggest_closest_name <- function(x, choices, cutoff = 2L) {
  if (
    !is.character(x) ||
      length(x) != 1L ||
      is.na(x) ||
      !nzchar(x) ||
      !is.numeric(cutoff) ||
      length(cutoff) != 1L ||
      !is.finite(cutoff) ||
      cutoff < 0
  ) {
    return(NULL)
  }
  choices <- drm_valid_name_choices(choices)
  if (!length(choices)) {
    return(NULL)
  }
  prefix <- choices[startsWith(choices, x)]
  if (length(prefix) > 0L) {
    return(prefix)
  }
  distances <- as.integer(utils::adist(x, choices, ignore.case = TRUE))
  min_dist <- min(distances)
  if (!is.finite(min_dist) || min_dist > cutoff) {
    return(NULL)
  }
  choices[distances == min_dist]
}

drm_abort_unknown_fitted_dpar <- function(
  dpar,
  choices,
  arg = "dpar",
  call = parent.frame()
) {
  force(call)
  choices <- drm_valid_name_choices(choices)
  suggestion <- drm_suggest_closest_name(dpar, choices)
  bullets <- "{.arg {arg}} must exactly match one fitted parameter name."
  if (length(choices)) {
    bullets <- c(bullets, "i" = "Available names: {.val {choices}}.")
  }
  if (!is.null(suggestion) && length(suggestion) > 0L) {
    bullets <- c(bullets, "i" = "Did you mean {.val {suggestion}}?")
  }
  cli::cli_abort(bullets, class = "drmTMB_unknown_dpar", call = call)
}

drm_resolve_fitted_dpar_name <- function(
  dpar,
  choices,
  arg = "dpar",
  call = parent.frame()
) {
  force(call)
  if (
    is.character(dpar) &&
      length(dpar) == 1L &&
      !is.na(dpar) &&
      nzchar(dpar) &&
      dpar %in% choices
  ) {
    return(dpar)
  }
  drm_abort_unknown_fitted_dpar(dpar, choices, arg = arg, call = call)
}

# Documented `stats::nlminb()` control element names (stable across R versions).
# Keep in sync with `names(stats:::port_cpos)`; `maxiter` is an alias for `iter.max`.
drm_nlminb_control_names <- function() {
  c(
    "eval.max", "iter.max", "trace", "maxiter", "abs.tol", "rel.tol", "x.tol",
    "xf.tol", "step.min", "step.max", "sing.tol", "scale.init", "diff.g"
  )
}

# `drm_control(optimizer = ...)` keys that cross to DRM.jl, not `stats::nlminb()`.
# These must survive `drm_sanitize_nlminb_controls()` for `drm_julia_translate_control()`.
drm_optimizer_julia_bridge_names <- function() {
  c("g_tol", "algorithm", "q4_vcov")
}

# Reject non-finite, non-integer, and non-positive whole-number counts.
drm_abort_unless_positive_finite_whole <- function(x, arg = deparse(substitute(x))) {
  if (
    is.object(x) ||
      !is.numeric(x) ||
      length(x) != 1L ||
      !is.finite(x) ||
      x < 1L ||
      x > .Machine$integer.max ||
      x != as.integer(x)
  ) {
    cli::cli_abort("{.arg {arg}} must be one positive whole number.")
  }
  as.integer(x)
}

# The Julia simulate routes have always accepted nsim = TRUE or "2".
drm_julia_nsim <- function(nsim) {
  if (!is.object(nsim) && (is.logical(nsim) || is.character(nsim))) {
    nsim <- suppressWarnings(as.numeric(nsim))
  }
  drm_abort_unless_positive_finite_whole(nsim, arg = "nsim")
}
