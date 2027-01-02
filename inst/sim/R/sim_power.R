# Phase 18 power helpers.
#
# These functions turn the Phase 18 recovery harness into a power engine. They
# are surface-agnostic and reuse the uncertainty helpers in sim_uncertainty.R
# (phase18_mcse_proportion, phase18_default_summary_groups, the assertion
# helpers), so they must be sourced after sim_uncertainty.R. The design contract
# is docs/design/154-phase-18-power-simulation-plan.md.

# Build an effect-size sweep from an existing condition grid. Each value in
# `effect_values` produces a copy of `base` with column `effect_name` set to that
# value, plus bookkeeping columns `effect_name`, `effect_size`, `null_value`, and
# `is_null`. The `null_value` cell (where the swept effect equals the null) is the
# Type I error cell; the others are power cells.
phase18_power_grid_conditions <- function(
  base,
  effect_name,
  effect_values,
  null_value = 0
) {
  if (!is.data.frame(base) || nrow(base) == 0L) {
    stop("`base` must be a non-empty condition data frame.", call. = FALSE)
  }
  if (
    !is.character(effect_name) ||
      length(effect_name) != 1L ||
      !is.null(dim(effect_name)) ||
      is.na(effect_name) ||
      !nzchar(trimws(effect_name))
  ) {
    stop("`effect_name` must be one non-empty string.", call. = FALSE)
  }
  if (!effect_name %in% names(base)) {
    stop(
      sprintf("`effect_name` '%s' is not a column of `base`.", effect_name),
      call. = FALSE
    )
  }
  if (anyDuplicated(names(base)) || effect_name %in% c(
    "effect_name", "effect_size", "null_value", "is_null"
  )) {
    stop("`base` must have unique names and `effect_name` must not be a bookkeeping column.", call. = FALSE)
  }
  if (!is.null(dim(effect_values)) || length(effect_values) == 0L) {
    stop("`effect_values` must be a non-empty finite numeric vector.", call. = FALSE)
  }
  effect_values <- unname(phase18_finite_numeric_vector(effect_values, "effect_values"))
  if (
    !is.numeric(null_value) ||
      length(null_value) != 1L ||
      !is.finite(null_value)
  ) {
    stop("`null_value` must be one finite number.", call. = FALSE)
  }

  pieces <- lapply(effect_values, function(value) {
    block <- base
    block[[effect_name]] <- value
    block$effect_name <- effect_name
    block$effect_size <- value
    block$null_value <- null_value
    block$is_null <- isTRUE(all.equal(unname(value), unname(null_value)))
    block
  })
  out <- do.call(rbind, pieces)
  row.names(out) <- NULL
  out
}

# Per-cell power: the share of usable intervals that exclude the null. Reuses the
# interval_status == "ok" filter from the coverage helper and the binomial MCSE.
# `null_value` is one number applied to every row, or a named numeric vector keyed
# by `parameter` (unmatched parameters are dropped from the power count).
phase18_summarise_power <- function(
  summary,
  by = NULL,
  null_value = 0,
  lower = "conf.low",
  upper = "conf.high"
) {
  phase18_power_column_name(lower, "lower")
  phase18_power_column_name(upper, "upper")
  phase18_assert_summary_columns(summary, c("parameter", lower, upper))
  if (lower == upper) {
    stop("`lower` and `upper` must identify different columns.", call. = FALSE)
  }
  phase18_power_check_table(summary)
  if (!is.atomic(summary$parameter) || !is.null(dim(summary$parameter))) {
    stop("`parameter` must be a vector.", call. = FALSE)
  }
  if (is.null(by)) {
    by <- phase18_default_summary_groups(summary)
  }
  phase18_assert_group_columns(summary, by)
  null_for_row <- phase18_power_null_for_rows(summary$parameter, null_value)

  split_key <- phase18_power_group_key(summary, by)
  pieces <- split(summary, split_key)
  null_pieces <- split(null_for_row, split_key)
  rows <- Map(
    function(x, null) {
      lower_value <- phase18_power_numeric(x[[lower]], lower)
      upper_value <- phase18_power_numeric(x[[upper]], upper)
      usable <- is.finite(lower_value) &
        is.finite(upper_value) &
        lower_value <= upper_value &
        is.finite(null) & !is.na(x$parameter)
      if ("interval_status" %in% names(x)) {
        usable <- usable & as.character(x$interval_status) %in% "ok"
      }
      group_null <- unique(null[is.finite(null)])
      reject <- usable & (null < lower_value | null > upper_value)
      reject_usable <- reject[usable]
      n_usable <- sum(usable)

      data.frame(
        x[1L, by, drop = FALSE],
        null_value = if (length(group_null) == 1L) group_null else NA_real_,
        inference = phase18_power_inference_label(x, null, usable),
        n_replicate = nrow(x),
        n_interval = n_usable,
        n_reject = sum(reject),
        power = if (n_usable == 0L) NA_real_ else mean(reject_usable),
        power_mcse = if (n_usable == 0L) {
          NA_real_
        } else {
          phase18_mcse_proportion(reject_usable)
        },
        stringsAsFactors = FALSE,
        check.names = FALSE
      )
    },
    pieces,
    null_pieces
  )
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}

# Read a target sample size off the simulated power curve. This interpolates the
# observed (sample_size, power) points within each effect-size group; it is not a
# closed-form power calculation. Status is one of "interpolated", "achieved_at_min",
# "below_grid", or "no_data".
phase18_power_target_sample_size <- function(
  power_table,
  target_power = 0.8,
  sample_size = "n",
  power_col = "power",
  by = NULL
) {
  phase18_power_column_name(sample_size, "sample_size")
  phase18_power_column_name(power_col, "power_col")
  phase18_assert_summary_columns(power_table, c(sample_size, power_col))
  phase18_power_check_table(power_table)
  if (
    !is.numeric(target_power) ||
      length(target_power) != 1L ||
      !is.finite(target_power) ||
      target_power <= 0 ||
      target_power >= 1
  ) {
    stop("`target_power` must be one number between 0 and 1.", call. = FALSE)
  }
  if (is.null(by)) {
    by <- intersect(
      c("surface", "parameter", "effect_size"),
      names(power_table)
    )
  }
  if (length(by) > 0L) {
    phase18_assert_group_columns(power_table, by)
  }
  split_key <- phase18_power_group_key(power_table, by)
  pieces <- split(power_table, split_key)
  report_by <- by
  rows <- lapply(pieces, function(x) {
    n <- phase18_power_numeric(x[[sample_size]], sample_size)
    power <- phase18_power_numeric(x[[power_col]], power_col)
    res <- phase18_interpolate_threshold(n, power, target_power)
    base_cols <- if (length(report_by) == 0L) {
      x[1L, character(0), drop = FALSE]
    } else {
      x[1L, report_by, drop = FALSE]
    }
    data.frame(
      base_cols,
      target_power = target_power,
      n_target = res$n_target,
      status = res$status,
      n_grid_min = res$n_grid_min,
      n_grid_max = res$n_grid_max,
      stringsAsFactors = FALSE,
      check.names = FALSE
    )
  })
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}

# Assemble a per-cell power table from a recovery summary. Adds 95% Wald
# intervals when the summary does not already carry them, counts rejections with
# `phase18_summarise_power()`, and (optionally) joins condition metadata such as
# `effect_size`, `n`, and `is_null` on `join_key`. `conditions` is typically the
# `$cells` table from `phase18_cell_registry()`, which carries `cell_id`.
phase18_assemble_power_table <- function(
  summary,
  conditions = NULL,
  null_value = 0,
  conf.level = 0.95,
  by = NULL,
  join_key = "cell_id"
) {
  phase18_power_check_table(summary)
  has_intervals <- all(c("conf.low", "conf.high") %in% names(summary))
  intervals <- if (!has_intervals) {
    phase18_add_wald_intervals(summary, conf.level = conf.level)
  } else {
    status <- if ("interval_status" %in% names(summary)) {
      as.character(summary$interval_status)
    } else {
      rep("not_requested", nrow(summary))
    }
    summary$conf.low <- phase18_power_numeric(summary$conf.low, "conf.low")
    summary$conf.high <- phase18_power_numeric(summary$conf.high, "conf.high")
    needs_wald <- (!is.finite(summary$conf.low) | !is.finite(summary$conf.high)) &
      (is.na(status) | status == "not_requested")
    if (!any(needs_wald)) {
      summary
    } else {
      out <- summary
      if (!"interval_status" %in% names(out)) {
        out$interval_status <- rep("ok", nrow(out))
      }
      for (column in c("interval_method", "interval_status", "interval_message")) {
        out[[column]] <- if (column %in% names(out)) {
          as.character(out[[column]])
        } else {
          rep(NA_character_, nrow(out))
        }
      }
      wald <- phase18_add_wald_intervals(summary[needs_wald, , drop = FALSE],
        conf.level = conf.level
      )
      for (column in c(
        "conf.low", "conf.high", "interval_method", "interval_status",
        "interval_message"
      )) {
        out[[column]][needs_wald] <- wald[[column]]
      }
      out
    }
  }
  power <- phase18_summarise_power(intervals, by = by, null_value = null_value)
  if (!is.null(conditions)) {
    power <- phase18_join_power_conditions(power, conditions, join_key)
  }
  power
}

# Left-join condition metadata onto a power table, keeping every power row and
# bringing in only the condition columns the power table does not already have.
phase18_join_power_conditions <- function(
  power,
  conditions,
  join_key = "cell_id"
) {
  if (!is.data.frame(power) || nrow(power) == 0L) {
    stop("`power` must be a non-empty data frame.", call. = FALSE)
  }
  if (!is.data.frame(conditions) || nrow(conditions) == 0L) {
    stop("`conditions` must be a non-empty data frame.", call. = FALSE)
  }
  phase18_power_column_name(join_key, "join_key")
  phase18_power_check_table(power)
  phase18_power_check_table(conditions)
  if (!join_key %in% names(power) || !join_key %in% names(conditions)) {
    stop(
      sprintf("`join_key` '%s' must be a column of both tables.", join_key),
      call. = FALSE
    )
  }
  add_cols <- setdiff(names(conditions), names(power))
  for (key in list(power[[join_key]], conditions[[join_key]])) {
    if (!is.atomic(key) || !is.null(dim(key)) || anyNA(key) ||
        (is.numeric(key) && any(!is.finite(key))) ||
        any(!nzchar(trimws(as.character(key))))) {
      stop("`join_key` values must be non-missing, finite, non-empty identifiers.", call. = FALSE)
    }
  }
  cond <- unique(conditions[c(join_key, add_cols)])
  if (anyDuplicated(cond[[join_key]])) {
    stop("Conflicting condition metadata for duplicate `join_key` values.", call. = FALSE)
  }
  index <- match(power[[join_key]], cond[[join_key]])
  out <- power[c(join_key, setdiff(names(power), join_key))]
  for (column in add_cols) {
    out[[column]] <- cond[[column]][index]
  }
  row.names(out) <- NULL
  out
}

# Shape a power table into plotting data: add a Monte Carlo confidence band
# (`power_low`, `power_high`) from `power_mcse`, clamped to [0, 1], and order rows
# within each effect-size group by sample size so a power curve reads left to
# right.
phase18_power_curve_data <- function(
  power_table,
  sample_size = "n",
  by = NULL,
  conf.level = 0.95
) {
  phase18_power_column_name(sample_size, "sample_size")
  phase18_assert_summary_columns(power_table, c(sample_size, "power"))
  phase18_power_check_table(power_table)
  if (
    !is.numeric(conf.level) ||
      length(conf.level) != 1L ||
      !is.finite(conf.level) ||
      conf.level <= 0 ||
      conf.level >= 1
  ) {
    stop("`conf.level` must be one number between 0 and 1.", call. = FALSE)
  }
  if (is.null(by)) {
    by <- intersect(
      c("surface", "parameter", "effect_size"),
      names(power_table)
    )
  }

  if (length(by) > 0L) {
    phase18_assert_group_columns(power_table, by)
    phase18_power_group_columns(power_table, by)
  }
  sample_values <- phase18_power_numeric(power_table[[sample_size]], sample_size)
  sample_values[!is.finite(sample_values)] <- NA_real_
  z <- stats::qnorm((1 - conf.level) / 2, lower.tail = FALSE)
  power <- phase18_power_probability(power_table$power)
  mcse <- if ("power_mcse" %in% names(power_table)) {
    phase18_power_mcse_values(power_table$power_mcse)
  } else {
    rep(NA_real_, nrow(power_table))
  }

  out <- power_table
  out$power_low <- pmax(0, power - z * mcse)
  out$power_high <- pmin(1, power + z * mcse)

  ord <- if (length(by) > 0L) {
    do.call(order, c(unname(as.list(out[by])), list(sample_values)))
  } else {
    order(sample_values)
  }
  out <- out[ord, , drop = FALSE]
  row.names(out) <- NULL
  out
}

# Audit the Type I error rate against a nominal level. Filters a power table to
# its null cells (where the swept effect equals the null), reports the observed
# rejection rate as `type_i_rate`, and flags whether it sits within
# `tolerance_mcse` Monte Carlo standard errors of `alpha`. Doc 154 requires this
# calibration check to pass before reporting a power number for a surface.
phase18_summarise_type_i_error <- function(
  power_table,
  alpha = 0.05,
  tolerance_mcse = 2
) {
  phase18_assert_summary_columns(power_table, "power")
  phase18_power_check_table(power_table)
  if (
    !is.numeric(alpha) ||
      length(alpha) != 1L ||
      !is.finite(alpha) ||
      alpha <= 0 ||
      alpha >= 1
  ) {
    stop("`alpha` must be one number between 0 and 1.", call. = FALSE)
  }
  if (
    !is.numeric(tolerance_mcse) ||
      length(tolerance_mcse) != 1L ||
      !is.finite(tolerance_mcse) ||
      tolerance_mcse < 0
  ) {
    stop("`tolerance_mcse` must be one non-negative number.", call. = FALSE)
  }

  if ("inference" %in% names(power_table)) {
    keep <- !is.na(power_table$inference) &
      power_table$inference == "type_i_error"
  } else if ("is_null" %in% names(power_table)) {
    keep <- as.logical(power_table$is_null) %in% TRUE
  } else {
    stop(
      "`power_table` must contain an `inference` or `is_null` column to identify null cells.",
      call. = FALSE
    )
  }
  null_rows <- power_table[keep, , drop = FALSE]
  if (nrow(null_rows) == 0L) {
    stop("`power_table` has no null (Type I error) cells.", call. = FALSE)
  }

  mcse <- if ("power_mcse" %in% names(null_rows)) {
    phase18_power_mcse_values(null_rows$power_mcse)
  } else {
    rep(NA_real_, nrow(null_rows))
  }
  out <- null_rows
  out$type_i_rate <- phase18_power_probability(null_rows$power)
  out$nominal_alpha <- alpha
  out$within_tolerance <- is.finite(out$type_i_rate) & is.finite(mcse) &
    abs(out$type_i_rate - alpha) <= tolerance_mcse * mcse
  row.names(out) <- NULL
  out
}

# --- internal helpers -------------------------------------------------------

phase18_power_column_name <- function(x, name) {
  if (!is.character(x) || length(x) != 1L || is.na(x) ||
      !nzchar(trimws(x)) || !is.null(dim(x))) {
    stop("`", name, "` must be one non-empty column name.", call. = FALSE)
  }
  invisible(x)
}

phase18_power_check_table <- function(x) {
  if (!is.data.frame(x) || nrow(x) == 0L || anyDuplicated(names(x)) ||
      anyNA(names(x)) || any(!nzchar(names(x)))) {
    stop("Expected a non-empty data frame with unique, non-empty column names.", call. = FALSE)
  }
  invisible(x)
}

phase18_power_numeric <- function(x, name) {
  if (!is.null(dim(x)) || !(is.numeric(x) || is.factor(x) ||
      is.character(x) || (is.logical(x) && all(is.na(x))))) {
    stop("`", name, "` must be a numeric vector.", call. = FALSE)
  }
  if (is.factor(x)) x <- as.character(x)
  value <- suppressWarnings(as.numeric(x))
  if (any(is.na(value) & !is.nan(value) & !is.na(x))) {
    stop("`", name, "` contains non-numeric values.", call. = FALSE)
  }
  value
}

phase18_power_probability <- function(x) {
  value <- phase18_power_numeric(x, "power")
  value[!is.finite(value) | value < 0 | value > 1] <- NA_real_
  value
}

phase18_power_mcse_values <- function(x) {
  value <- phase18_power_numeric(x, "power_mcse")
  value[!is.finite(value) | value < 0] <- NA_real_
  value
}

phase18_power_group_columns <- function(x, by) {
  if (!is.character(by) || anyNA(by) || anyDuplicated(by) ||
      any(!nzchar(by)) || !all(by %in% names(x)) ||
      any(!vapply(x[by], function(z) is.atomic(z) && is.null(dim(z)), logical(1L)))) {
    stop("`by` must identify unique vector columns.", call. = FALSE)
  }
  invisible(by)
}

phase18_power_group_key <- function(x, by) {
  if (length(by) == 0L) return(factor(rep.int(1L, nrow(x))))
  phase18_power_group_columns(x, by)
  # Integer codes avoid collisions between literal separators in group labels.
  # Include missing groups rather than allowing split() to discard their rows.
  codes <- lapply(x[by], function(z) as.integer(addNA(as.factor(z), ifany = TRUE)))
  interaction(codes, drop = TRUE, lex.order = TRUE)
}

phase18_power_null_for_rows <- function(parameter, null_value) {
  if (!is.numeric(null_value) || length(null_value) == 0L) {
    stop(
      "`null_value` must be one number or a named numeric vector keyed by parameter.",
      call. = FALSE
    )
  }
  # A named vector is a per-parameter map, even when it has a single entry;
  # check names before treating a length-1 value as a scalar applied to all.
  if (!is.null(dim(null_value)) || any(!is.finite(null_value))) {
    stop("`null_value` must contain only finite numeric values.", call. = FALSE)
  }
  if (!is.null(names(null_value))) {
    if (anyNA(names(null_value)) || any(!nzchar(trimws(names(null_value)))) ||
        anyDuplicated(names(null_value))) {
      stop("`null_value` must have unique, non-empty parameter names.", call. = FALSE)
    }
    return(unname(null_value[as.character(parameter)]))
  }
  if (length(null_value) == 1L && is.finite(null_value)) {
    return(rep(null_value, length(parameter)))
  }
  stop(
    "`null_value` must be one number or a named numeric vector keyed by parameter.",
    call. = FALSE
  )
}

phase18_power_inference_label <- function(x, null, usable) {
  if (!any(usable)) {
    return(NA_character_)
  }
  if ("is_null" %in% names(x)) {
    flag <- as.logical(x$is_null)[usable]
    if (all(flag %in% TRUE)) {
      return("type_i_error")
    }
    if (all(flag %in% FALSE)) {
      return("power")
    }
    return("mixed")
  }
  if ("truth" %in% names(x)) {
    truth <- phase18_power_numeric(x$truth, "truth")[usable]
    if (any(!is.finite(truth))) return(NA_character_)
    near_null <- abs(truth - null[usable]) < 1e-8
    if (all(near_null)) {
      return("type_i_error")
    }
    if (all(!near_null)) {
      return("power")
    }
    return("mixed")
  }
  NA_character_
}

phase18_interpolate_threshold <- function(n, power, target) {
  empty <- list(
    n_target = NA_real_,
    status = "no_data",
    n_grid_min = NA_real_,
    n_grid_max = NA_real_
  )
  if (!is.numeric(target) || length(target) != 1L || !is.null(dim(target)) ||
      !is.finite(target) || target < 0 || target > 1) {
    stop("`target` must be one finite probability in [0, 1].", call. = FALSE)
  }
  if (length(n) != length(power)) {
    stop("`n` and `power` must have equal lengths.", call. = FALSE)
  }
  if (length(n) == 0L) return(empty)
  n <- phase18_power_numeric(n, "n")
  power <- phase18_power_probability(power)
  keep <- is.finite(n) & is.finite(power)
  if (!any(keep)) return(empty)
  n <- n[keep]
  power <- power[keep]
  ord <- order(n)
  n <- n[ord]
  power <- power[ord]
  if (anyDuplicated(n)) {
    # A repeated sample size may represent different designs or denominators.
    if (any(diff(n) == 0 & diff(power) != 0)) {
      stop("Found conflicting power values at the same sample size. ",
           "Group separate designs with `by` or supply one power per sample size.",
           call. = FALSE)
    }
    first <- !duplicated(n)
    n <- n[first]
    power <- power[first]
  }
  grid_min <- min(n)
  grid_max <- max(n)

  if (power[1L] >= target) {
    return(list(
      n_target = n[1L],
      status = "achieved_at_min",
      n_grid_min = grid_min,
      n_grid_max = grid_max
    ))
  }
  if (max(power) < target) {
    return(list(
      n_target = NA_real_,
      status = "below_grid",
      n_grid_min = grid_min,
      n_grid_max = grid_max
    ))
  }

  cross <- which(power >= target)[1L]
  lo_n <- n[cross - 1L]
  hi_n <- n[cross]
  lo_p <- power[cross - 1L]
  hi_p <- power[cross]
  n_target <- if (hi_p == lo_p || target == hi_p) {
    hi_n
  } else {
    span <- hi_n - lo_n
    if (!is.finite(span)) {
      # Opposite-sign finite endpoints can overflow on subtraction.
      fraction <- (target - lo_p) / (hi_p - lo_p)
      (1 - fraction) * lo_n + fraction * hi_n
    } else if (target - lo_p <= hi_p - target) {
      lo_n + ((target - lo_p) / (hi_p - lo_p)) * span
    } else {
      hi_n - ((hi_p - target) / (hi_p - lo_p)) * span
    }
  }
  list(
    n_target = n_target,
    status = "interpolated",
    n_grid_min = grid_min,
    n_grid_max = grid_max
  )
}
