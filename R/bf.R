#' Build a drmTMB formula object
#'
#' `drm_formula()` captures the formulae that define a `drmTMB` model. The
#' family decides which distributional parameters are valid; `drm_formula()`
#' only records the user's intended formulas. `bf()` is a short alias.
#'
#' @param ... Formulae or named formulae, or symbols that evaluate to formulas in
#'   the calling environment. The unnamed response formula is interpreted as the
#'   location formula for a univariate model. For bivariate models, prefer
#'   explicit `mu1 = y1 ~ ...` and `mu2 = y2 ~ ...` formulas.
#'
#' @return A `drm_formula` object.
#' @export
#'
#' @examples
#' drm_formula(y ~ x, sigma ~ z)
#' drm_formula(y ~ x + (1 | id), sigma ~ z, sd(id) ~ x_group)
#' drm_formula(
#'   y ~ x + (1 | id) + (1 | site),
#'   sigma ~ z,
#'   sd(id) ~ x_group,
#'   sd(site) ~ site_type
#' )
#' drm_formula(
#'   mu1 = y1 ~ x1 + x2,
#'   mu2 = y2 ~ x1,
#'   sigma1 = ~ x1,
#'   sigma2 = ~ x2,
#'   rho12 = ~ x1 + x2
#' )
#' drm_formula(mvbind(y1, y2) ~ x1 + x2, sigma1 = ~ x1, sigma2 = ~ x2)
drm_formula <- function(...) {
  env <- parent.frame()
  calls <- as.list(substitute(list(...)))[-1L]
  if (length(calls) == 0L) {
    cli::cli_abort("{.fn drm_formula} requires at least one formula.")
  }
  call_names <- names(calls)
  names <- call_names
  if (is.null(names)) {
    names <- rep("", length(calls))
  }
  names[is.na(names)] <- ""

  calls <- lapply(seq_along(calls), function(i) {
    drm_formula_resolve_input(calls[[i]], env, i)
  })
  if (!is.null(call_names)) {
    names(calls) <- call_names
  }

  out <- list(
    calls = calls,
    names = names,
    entries = parse_drm_formula_entries(calls, names),
    env = env
  )
  class(out) <- "drm_formula"
  out
}

#' @rdname drm_formula
#' @export
bf <- drm_formula

#' @export
print.drm_formula <- function(x, ...) {
  cli::cli_text("<drm_formula>")
  for (i in seq_along(x$calls)) {
    nm <- x$names[[i]]
    label <- if (nzchar(nm)) paste0(nm, " = ") else ""
    cli::cli_text("  {label}{deparse1(x$calls[[i]])}")
  }
  invisible(x)
}

drm_formula_env <- function(formula, fallback) {
  if (is.environment(formula)) {
    env <- get0("env", envir = formula, inherits = FALSE, ifnotfound = NULL)
  } else if (is.list(formula)) {
    env <- formula[["env", exact = TRUE]]
  } else {
    return(fallback)
  }
  if (is.environment(env)) {
    return(env)
  }
  fallback
}
