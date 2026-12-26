drm_formula_primary_location_entry <- function(x) {
  if (!inherits(x, "drm_formula")) {
    cli::cli_abort("{.arg x} must inherit from class {.cls drm_formula}.")
  }
  entries <- if (is.list(x)) x[["entries"]]
  if (!is.list(entries) || !length(entries)) {
    cli::cli_abort("{.code x$entries} must be a non-empty list.")
  }
  dpars <- vapply(seq_along(entries), function(i) {
    entry <- entries[[i]]
    dpar <- if (is.list(entry)) entry[["dpar"]]
    if (!is.character(dpar) || length(dpar) != 1L || !is.null(dim(dpar)) ||
        is.na(dpar) || !nzchar(dpar)) {
      cli::cli_abort(
        "Entry {i} must have a {.code dpar} field containing one non-empty string."
      )
    }
    dpar
  }, character(1L))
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
#' environment in which [bf()] was called by default.
#' [stats::as.formula()] gives the same result. `formula()` on a fitted model
#' still returns the whole `drm_formula` object.
#'
#' @param x A `drm_formula` object (not a fitted model).
#' @param ... Supply `env` to choose the environment for variable lookup.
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
  dots <- list(...)
  # as.formula() uses baseenv() as a sentinel and applies its own explicit
  # env after dispatch. A direct formula(..., env = baseenv()) is an override.
  sentinel <- identical(dots[["env"]], baseenv()) &&
    identical(sys.function(sys.parent()), stats::as.formula)
  if ("env" %in% names(dots) && !sentinel) {
    if (!is.environment(dots$env)) {
      cli::cli_abort("{.arg env} must be an environment.")
    }
    environment(out) <- dots$env
  } else {
    environment(out) <- drm_formula_env(x, parent.frame())
  }
  out
}
