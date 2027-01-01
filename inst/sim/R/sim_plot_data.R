phase18_count_mu_re_plot_data <- function(pilot) {
  phase18_assert_count_mu_re_pilot(pilot)
  aggregate <- phase18_count_mu_re_add_plot_columns(pilot$aggregate)
  replicates <- phase18_count_mu_re_replicate_plot_data(pilot)
  wald_coverage <- phase18_count_mu_re_add_coverage_columns(
    pilot$wald_coverage,
    interval_method = "wald"
  )
  profile_coverage <- phase18_count_mu_re_add_coverage_columns(
    pilot$profile_coverage,
    interval_method = "profile"
  )
  coverage <- phase18_bind_count_mu_re_plot_tables(
    wald_coverage,
    profile_coverage
  )

  list(
    aggregate = aggregate,
    replicates = replicates,
    coverage = coverage,
    manifest = pilot$manifest,
    failures = pilot$failures
  )
}

phase18_count_mu_re_add_plot_columns <- function(x) {
  phase18_assert_plot_data_frame(
    x,
    c("surface", "cell_id", "parameter", "bias", "rmse"),
    "aggregate"
  )
  out <- x
  out$family <- phase18_count_mu_re_family_label(out$surface)
  out$parameter_class <- phase18_count_mu_re_parameter_class(out$parameter)
  out$dpar <- phase18_count_mu_re_dpar(out$parameter)
  out$term <- phase18_count_mu_re_term(out$parameter)
  out$abs_bias <- abs(out$bias)
  if (!"artifact_grain" %in% names(out)) {
    out$artifact_grain <- rep("aggregate", nrow(out))
  }
  out
}

phase18_count_mu_re_replicate_plot_data <- function(pilot) {
  if (!is.list(pilot) || is.data.frame(pilot) || anyDuplicated(names(pilot)) ||
      anyNA(names(pilot))) {
    stop("`pilot` must be a count mu random-effect pilot list.", call. = FALSE)
  }
  if ("replicates" %in% names(pilot) && !is.null(pilot$replicates) &&
      !is.data.frame(pilot$replicates)) {
    stop("`replicates` must be a data frame.", call. = FALSE)
  }
  if (
    !"replicates" %in% names(pilot) ||
      is.null(pilot$replicates) ||
      nrow(pilot$replicates) == 0L
  ) {
    return(phase18_count_mu_re_empty_replicates())
  }
  phase18_count_mu_re_add_replicate_columns(pilot$replicates)
}

phase18_count_mu_re_add_replicate_columns <- function(x) {
  phase18_assert_plot_data_frame(
    x,
    c(
      "surface",
      "cell_id",
      "replicate",
      "parameter",
      "truth",
      "estimate",
      "error"
    ),
    "replicates"
  )
  out <- x
  out$family <- phase18_count_mu_re_family_label(out$surface)
  out$parameter_class <- phase18_count_mu_re_parameter_class(out$parameter)
  out$dpar <- phase18_count_mu_re_dpar(out$parameter)
  out$term <- phase18_count_mu_re_term(out$parameter)
  out$abs_error <- abs(out$error)
  if (!"artifact_grain" %in% names(out)) {
    out$artifact_grain <- rep("replicate", nrow(out))
  }
  out
}

phase18_count_mu_re_empty_replicates <- function() {
  data.frame(
    surface = character(),
    cell_id = character(),
    replicate = integer(),
    parameter = character(),
    truth = numeric(),
    estimate = numeric(),
    error = numeric(),
    family = character(),
    parameter_class = character(),
    dpar = character(),
    term = character(),
    abs_error = numeric(),
    artifact_grain = character(),
    stringsAsFactors = FALSE
  )
}

phase18_count_mu_re_add_coverage_columns <- function(
  x,
  interval_method
) {
  phase18_assert_plot_data_frame(
    x,
    c("surface", "cell_id", "parameter", "coverage", "n_interval"),
    "coverage"
  )
  out <- x
  out$family <- phase18_count_mu_re_family_label(out$surface)
  out$parameter_class <- phase18_count_mu_re_parameter_class(out$parameter)
  out$dpar <- phase18_count_mu_re_dpar(out$parameter)
  out$term <- phase18_count_mu_re_term(out$parameter)
  if (!is.character(interval_method) || length(interval_method) != 1L ||
      is.na(interval_method) || !nzchar(trimws(interval_method)) ||
      !is.null(dim(interval_method))) {
    stop("`interval_method` must be one non-empty string.", call. = FALSE)
  }
  count <- out$n_interval
  if (any(!is.na(count) & (!is.finite(count) | count < 0 | count != floor(count))) ||
      any(is.nan(count))) {
    stop("`n_interval` must contain non-negative integer counts or NA.", call. = FALSE)
  }
  invalid <- !is.finite(out$coverage) | out$coverage < 0 | out$coverage > 1 |
    is.na(count) | count == 0
  out$coverage[invalid] <- NA_real_
  out$interval_method <- rep(interval_method, nrow(out))
  out
}

phase18_count_mu_re_family_label <- function(surface) {
  surface <- as.character(surface)
  if (!length(surface)) return(character())
  ifelse(
    identical(surface, "poisson_mu_random_effect") |
      surface == "poisson_mu_random_effect",
    "Poisson",
    ifelse(surface == "nbinom2_mu_random_effect", "NB2", surface)
  )
}

phase18_count_mu_re_parameter_class <- function(parameter) {
  if (!length(parameter)) return(character())
  ifelse(
    is.na(parameter), NA_character_,
    ifelse(grepl("^sd:", parameter), "random_sd", "fixed_effect")
  )
}

phase18_count_mu_re_dpar <- function(parameter) {
  if (!length(parameter)) return(character())
  ifelse(
    grepl("^sd:", parameter),
    sub("^sd:([^:]+):.*$", "\\1", parameter),
    sub("^([^:]+):.*$", "\\1", parameter)
  )
}

phase18_count_mu_re_term <- function(parameter) {
  if (!length(parameter)) return(character())
  ifelse(
    grepl("^sd:", parameter),
    sub("^sd:[^:]+:", "", parameter),
    sub("^[^:]+:", "", parameter)
  )
}

phase18_assert_count_mu_re_pilot <- function(pilot) {
  if (!is.list(pilot) || is.data.frame(pilot) || anyDuplicated(names(pilot)) ||
      anyNA(names(pilot))) {
    stop("`pilot` must be a count mu random-effect pilot list.", call. = FALSE)
  }
  required <- c(
    "aggregate",
    "wald_coverage",
    "profile_coverage",
    "manifest",
    "failures"
  )
  missing <- setdiff(required, names(pilot))
  if (length(missing) > 0L) {
    stop(
      "`pilot` must contain ",
      paste(missing, collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  for (name in c("aggregate", "wald_coverage", "profile_coverage")) {
    if (!is.data.frame(pilot[[name]])) {
      stop("`", name, "` must be a data frame.", call. = FALSE)
    }
  }
  if ("replicates" %in% names(pilot) && !is.null(pilot$replicates) &&
      !is.data.frame(pilot$replicates)) {
    stop("`replicates` must be a data frame.", call. = FALSE)
  }
  invisible(pilot)
}

phase18_assert_plot_data_frame <- function(x, required, name) {
  if (!is.data.frame(x)) {
    stop("`", name, "` must be a data frame.", call. = FALSE)
  }
  if (anyDuplicated(names(x)) || anyNA(names(x)) || any(!nzchar(names(x)))) {
    stop("`", name, "` must have unique, non-empty column names.", call. = FALSE)
  }
  missing <- setdiff(required, names(x))
  if (length(missing) > 0L) {
    stop(
      "`",
      name,
      "` must contain ",
      paste(missing, collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  for (column in required) {
    value <- x[[column]]
    if (!is.atomic(value) || !is.null(dim(value))) {
      stop("`", column, "` must be a vector.", call. = FALSE)
    }
    if (column %in% c("bias", "rmse", "truth", "estimate", "error", "coverage", "n_interval") &&
        !is.numeric(value) && !(is.logical(value) && all(is.na(value)))) {
      stop("`", column, "` must be numeric.", call. = FALSE)
    }
    if (column %in% c("surface", "parameter") &&
        !is.character(value) && !is.factor(value) &&
        !(is.logical(value) && all(is.na(value)))) {
      stop("`", column, "` must contain character or factor labels.", call. = FALSE)
    }
  }
  invisible(x)
}

phase18_bind_count_mu_re_plot_tables <- function(...) {
  pieces <- Filter(Negate(is.null), list(...))
  if (length(pieces) == 0L) return(data.frame())
  for (piece in pieces) {
    phase18_assert_plot_data_frame(piece, character(), "plot table")
  }
  nonempty <- vapply(pieces, nrow, integer(1L)) > 0L
  if (!any(nonempty)) {
    return(pieces[[which.max(vapply(pieces, ncol, integer(1L))) ]])
  }
  pieces <- pieces[nonempty]
  columns <- names(pieces[[1L]])
  for (piece in pieces) {
    if (!setequal(names(piece), columns)) {
      stop("Plot tables must have matching column names.", call. = FALSE)
    }
  }
  pieces <- lapply(pieces, function(piece) piece[columns])
  for (column in columns) {
    values <- lapply(pieces, `[[`, column)
    factors <- vapply(values, is.factor, logical(1L))
    if (!any(factors)) next
    missing_logical <- vapply(values, function(value) {
      is.logical(value) && is.null(dim(value)) && all(is.na(value))
    }, logical(1L))
    if (all(factors | missing_logical)) {
      # Reconcile labels before binding; incompatible ordered scales do not
      # establish a common ordering. Preserve ordinary factor levels, including
      # unused levels, and never interpret a factor's integer codes as labels.
      factor_values <- values[factors]
      level_sets <- lapply(factor_values, levels)
      common_levels <- unique(unlist(level_sets, use.names = FALSE))
      ordered <- all(vapply(factor_values, is.ordered, logical(1L))) &&
        all(vapply(level_sets, identical, logical(1L), level_sets[[1L]]))
      if (anyNA(common_levels)) next
      for (i in seq_along(pieces)) {
        pieces[[i]][[column]] <- factor(as.character(values[[i]]),
          levels = common_levels, ordered = ordered
        )
      }
    } else if (all(factors | missing_logical | vapply(values, is.character, logical(1L)))) {
      for (i in seq_along(pieces)) {
        pieces[[i]][[column]] <- as.character(values[[i]])
      }
    }
  }
  out <- do.call(rbind, unname(pieces))
  row.names(out) <- NULL
  out
}
