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
#' Random-effect terms are kept as written, and the formula keeps the
#' environment in which [bf()] was called. [stats::as.formula()] gives the same
#' result. `formula()` on a fitted model still returns the whole `drm_formula`
#' object.
#'
#' @param x A `drm_formula` object (not a fitted model).
#' @param ... Not used. [stats::as.formula()] passes `env` here.
#'
#' @return A two-sided `formula`.
#' @export
#'
#' @examples
#' dat <- data.frame(y = c(1.2, 0.7, 2.1), x = 1:3)
#' form <- bf(y ~ x, sigma ~ 1)
#' formula(form)
#' model.frame(formula(form), data = dat)
formula.drm_formula <- function(x, ...) {
  out <- drm_entry_formula(
    drm_formula_primary_location_entry(x),
    response = TRUE
  )
  # Variables are looked up where the user called bf(), not in this method.
  environment(out) <- drm_formula_env(x, parent.frame())
  out
}

drm_fit_primary_location_dpar <- function(object) {
  if (!is.list(object$model) || !is.list(object$model$terms)) {
    cli::cli_abort("Internal error: fitted model has no terms list.")
  }
  terms <- object$model$terms
  if (!is.null(terms$mu)) {
    return("mu")
  }
  if (!is.null(terms$mu1)) {
    return("mu1")
  }
  cli::cli_abort(c(
    "Could not determine a location formula for this fit.",
    "i" = "Use {.code fit$model$terms$<dpar>} for a specific distributional parameter."
  ))
}

#' @rdname model-fit-extractors
#' @param x A fitted `drmTMB` model.
#' @param dpar Optional location parameter name (`"mu"` or `"mu1"`). Defaults to
#'   the primary location formula for this fit.
#' @param ... Not used.
#' @export
terms.drmTMB <- function(x, dpar = NULL, ...) {
  if (is.null(dpar)) {
    dpar <- drm_fit_primary_location_dpar(x)
  }
  terms_obj <- x$model$terms[[dpar]]
  if (is.null(terms_obj)) {
    cli::cli_abort(c(
      "This fit has no {.code {dpar}} formula terms.",
      "i" = "Available distributional parameters: {.val {names(x$model$terms)}}."
    ))
  }
  terms_obj
}
