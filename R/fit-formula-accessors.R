drm_formula_primary_location_entry <- function(x) {
  if (!inherits(x, "drm_formula")) {
    cli::cli_abort("{.arg x} must inherit from class {.cls drm_formula}.")
  }
  entries <- x$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  if ("mu" %in% dpars) {
    return(entries[[which(dpars == "mu")[1L]]])
  }
  if ("mu1" %in% dpars) {
    return(entries[[which(dpars == "mu1")[1L]]])
  }
  cli::cli_abort(c(
    "No location formula found in this {.cls drm_formula} object.",
    "i" = "Use {.code fit$model$terms$<dpar>} on a fitted model instead."
  ))
}

#' Coerce a `drm_formula` to a stats-style formula
#'
#' Returns the primary location formula (`mu` or `mu1`) with the response on the
#' left-hand side, suitable for [stats::model.frame()] and related helpers.
#' [stats::as.formula()] is not an S3 generic: it calls [stats::formula()],
#' which dispatches [formula.drm_formula()]. There is no `formula.drmTMB()`
#' method; `formula()` on a fitted model is unchanged.
#'
#' @param x A `drm_formula` object (not a fitted model).
#' @param ... Not used. [stats::as.formula()] passes `env` here.
#' @export
formula.drm_formula <- function(x, ...) {
  drm_entry_formula(drm_formula_primary_location_entry(x), response = TRUE)
}

#' @rdname formula.drm_formula
#' @export
as.formula.drm_formula <- function(x, ...) {
  formula.drm_formula(x, ...)
}