phase18_aggregate_parameters <- function(summary, by = NULL) {
  if (!is.data.frame(summary) || nrow(summary) == 0L) {
    stop("`summary` must be a non-empty data frame.", call. = FALSE)
  }
  required <- c(
    "parameter",
    "truth",
    "estimate",
    "error",
    "converged",
    "pdHess",
    "elapsed",
    "warning_count"
  )
  if (anyNA(names(summary)) || any(!nzchar(names(summary))) ||
      anyDuplicated(names(summary)) > 0L) {
    stop("`summary` must have unique, non-empty column names.", call. = FALSE)
  }
  missing <- setdiff(required, names(summary))
  if (length(missing) > 0L) {
    stop(
      "`summary` must contain ",
      paste(missing, collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  if (is.null(by)) {
    by <- intersect(
      c("surface", "known_v_type", "cell_id", "parameter"),
      names(summary)
    )
  }
  if (!is.character(by) || !is.null(dim(by)) || length(by) == 0L ||
      anyNA(by) || any(!nzchar(by)) || anyDuplicated(by) > 0L) {
    stop("`by` must be a non-empty character vector.", call. = FALSE)
  }
  if (!all(by %in% names(summary))) {
    stop("Every `by` column must exist in `summary`.", call. = FALSE)
  }

  keys <- lapply(summary[by], function(z) {
    if (!is.atomic(z) || !is.null(dim(z))) {
      stop("Every `by` column must be an atomic vector.", call. = FALSE)
    }
    # Integer level codes keep missing values and avoid collisions between
    # different tuples whose labels contain the interaction separator.
    # Match numeric keys directly: factor labels can round distinct doubles
    # to the same string. Preserve declared level order for factors.
    if (is.numeric(z) && !is.object(z)) {
      values <- unique(z)
      return(match(z, values[order(values, na.last = TRUE)]))
    }
    as.integer(addNA(as.factor(z), ifany = TRUE))
  })
  split_key <- interaction(keys, drop = TRUE, lex.order = TRUE)
  pieces <- split(summary, split_key)
  rows <- lapply(pieces, phase18_aggregate_parameter_group, by = by)
  out <- do.call(rbind, unname(rows))
  row.names(out) <- NULL
  out
}

phase18_aggregate_parameter_group <- function(x, by) {
  if (!is.data.frame(x) || nrow(x) == 0L) {
    stop("`x` must be a non-empty data frame.", call. = FALSE)
  }
  if (!is.character(by) || !is.null(dim(by)) || length(by) == 0L ||
      anyNA(by) || any(!nzchar(by)) || anyDuplicated(by) > 0L) {
    stop("`by` must be a non-empty character vector.", call. = FALSE)
  }
  numeric_columns <- c("error", "estimate", "truth", "elapsed", "warning_count")
  flag_columns <- c("converged", "pdHess")
  required <- unique(c(by, numeric_columns, flag_columns))
  if (anyNA(names(x)) || anyDuplicated(names(x)) > 0L ||
      !all(required %in% names(x))) {
    stop("`x` must contain all required columns with unique names.", call. = FALSE)
  }
  finite_values <- function(column) {
    z <- x[[column]]
    if (!is.null(dim(z)) ||
        !(is.numeric(z) || (is.logical(z) && all(is.na(z))))) {
      stop("`", column, "` must be a numeric vector.", call. = FALSE)
    }
    z <- as.numeric(z)
    z[is.finite(z)]
  }
  finite_mean <- function(z) {
    if (length(z)) mean(z) else NA_real_
  }
  flag_rate <- function(column) {
    z <- x[[column]]
    if (!is.null(dim(z)) || !(is.logical(z) || is.numeric(z))) {
      stop("`", column, "` must be a logical or numeric vector.", call. = FALSE)
    }
    finite_mean(as.logical(z[is.finite(z)]))
  }
  error <- finite_values("error")
  estimate <- finite_values("estimate")
  truth <- finite_values("truth")
  elapsed <- finite_values("elapsed")
  warning_count <- finite_values("warning_count")
  rmse <- if (!length(error)) {
    NA_real_
  } else {
    scale <- max(abs(error))
    if (scale == 0) 0 else scale * sqrt(mean((error / scale)^2))
  }
  empirical_se <- if (length(estimate) < 2L) {
    NA_real_
  } else {
    scale <- max(abs(estimate))
    if (scale == 0) 0 else scale * stats::sd(estimate / scale)
  }

  data.frame(
    x[1L, by, drop = FALSE],
    n_replicate = nrow(x),
    artifact_grain = "aggregate",
    mean_truth = finite_mean(truth),
    mean_estimate = finite_mean(estimate),
    bias = finite_mean(error),
    rmse = rmse,
    mean_abs_error = finite_mean(abs(error)),
    empirical_se = empirical_se,
    convergence_rate = flag_rate("converged"),
    pdHess_rate = flag_rate("pdHess"),
    warning_rate = finite_mean(warning_count > 0),
    mean_elapsed = finite_mean(elapsed),
    stringsAsFactors = FALSE,
    check.names = FALSE
  )
}
