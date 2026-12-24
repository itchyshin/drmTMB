phase18_correlation_target_inventory <- function(fit) {
  if (!inherits(fit, "drmTMB")) {
    stop("`fit` must be a drmTMB object.", call. = FALSE)
  }

  pairs <- corpairs(fit)
  phase18_correlation_check_table(pairs, "pairs")
  if (nrow(pairs) == 0L) {
    return(phase18_empty_correlation_target_inventory())
  }
  phase18_correlation_check_table(pairs, "pairs", c(
    "level", "group", "block", "from_dpar", "to_dpar", "class",
    "parameter", "estimate", "min", "max", "n_values", "modelled"
  ))
  for (column in c("estimate", "min", "max", "n_values")) {
    value <- pairs[[column]]
    if (!is.numeric(value) && !(is.logical(value) && all(is.na(value)))) {
      stop("`pairs$", column, "` must be numeric.", call. = FALSE)
    }
    value[!is.finite(value)] <- NA_real_
    pairs[[column]] <- value
  }
  if (any(pairs$min > pairs$max, na.rm = TRUE)) {
    stop("`pairs` contains reversed min/max bounds.", call. = FALSE)
  }
  if (any(pairs$n_values < 0 | pairs$n_values != floor(pairs$n_values), na.rm = TRUE)) {
    stop("`n_values` must contain non-negative counts.", call. = FALSE)
  }
  targets <- profile_targets(fit)
  target_index <- phase18_match_correlation_profile_targets(pairs, targets)
  if (nrow(targets) > 0L) {
    phase18_correlation_check_table(targets, "targets", c(
      "parm", "profile_ready", "target_type", "profile_note"
    ))
    if (!is.logical(targets$profile_ready)) {
      stop("`targets$profile_ready` must be logical.", call. = FALSE)
    }
  }

  profile_target <- rep(NA_character_, nrow(pairs))
  profile_ready <- rep(FALSE, nrow(pairs))
  target_type <- rep(NA_character_, nrow(pairs))
  profile_note <- rep(NA_character_, nrow(pairs))
  matched <- !is.na(target_index)
  if (any(matched)) {
    index <- target_index[matched]
    profile_target[matched] <- as.character(targets$parm[index])
    profile_ready[matched] <- targets$profile_ready[index] %in% TRUE
    target_type[matched] <- as.character(targets$target_type[index])
    profile_note[matched] <- as.character(targets$profile_note[index])
  }

  interval_status <- vapply(
    seq_len(nrow(pairs)),
    function(i) {
      phase18_correlation_interval_status(
        pair = pairs[i, , drop = FALSE],
        matched = matched[[i]],
        profile_ready = profile_ready[[i]],
        target_type = target_type[[i]]
      )
    },
    character(1L)
  )
  interval_route <- vapply(
    seq_len(nrow(pairs)),
    function(i) {
      phase18_correlation_interval_route(
        pair = pairs[i, , drop = FALSE],
        interval_status = interval_status[[i]]
      )
    },
    character(1L)
  )

  out <- data.frame(
    artifact_grain = "inventory",
    level = pairs$level,
    group = pairs$group,
    block = pairs$block,
    from_dpar = pairs$from_dpar,
    to_dpar = pairs$to_dpar,
    class = pairs$class,
    parameter = pairs$parameter,
    estimate = pairs$estimate,
    min = pairs$min,
    max = pairs$max,
    n_values = pairs$n_values,
    modelled = pairs$modelled,
    profile_target = profile_target,
    target_type = target_type,
    profile_ready = profile_ready,
    profile_note = profile_note,
    interval_route = interval_route,
    interval_status = interval_status,
    stringsAsFactors = FALSE
  )
  row.names(out) <- NULL
  out
}

phase18_correlation_check_table <- function(x, name, required = character()) {
  if (!is.data.frame(x) || anyDuplicated(names(x)) || anyNA(names(x))) {
    stop("`", name, "` must be a data frame with unique column names.", call. = FALSE)
  }
  missing <- setdiff(required, names(x))
  if (length(missing)) {
    stop("`", name, "` must contain ", paste(missing, collapse = ", "), ".", call. = FALSE)
  }
  for (column in required) {
    value <- x[[column]]
    if (!is.atomic(value) || !is.null(dim(value))) {
      stop("`", name, "$", column, "` must be a vector.", call. = FALSE)
    }
  }
  invisible(x)
}

phase18_match_correlation_profile_targets <- function(pairs, targets) {
  phase18_correlation_check_table(pairs, "pairs")
  phase18_correlation_check_table(targets, "targets")
  if (nrow(pairs) == 0L) {
    return(integer())
  }
  if (nrow(targets) == 0L) {
    return(rep(NA_integer_, nrow(pairs)))
  }
  phase18_correlation_check_table(pairs, "pairs", c("level", "parameter", "modelled"))
  if (!is.logical(pairs$modelled)) {
    stop("`pairs$modelled` must be logical.", call. = FALSE)
  }
  phase18_correlation_check_table(targets, "targets", "parm")
  pairs$level <- as.character(pairs$level)
  pairs$parameter <- as.character(pairs$parameter)
  targets$parm <- as.character(targets$parm)
  valid_key <- !is.na(pairs$level) & !is.na(pairs$parameter) &
    nzchar(trimws(pairs$level)) & nzchar(trimws(pairs$parameter)) &
    !is.na(pairs$modelled)
  random <- valid_key & !(pairs$level == "residual" & pairs$parameter == "rho12")
  if (any(random)) {
    phase18_correlation_check_table(targets, "targets", c("target_class", "term"))
    targets$target_class <- as.character(targets$target_class)
    targets$term <- as.character(targets$term)
  }

  vapply(
    seq_len(nrow(pairs)),
    function(i) {
      pair <- pairs[i, , drop = FALSE]
      if (!valid_key[[i]]) {
        return(NA_integer_)
      }
      if (
        identical(pair$level[[1L]], "residual") &&
          identical(pair$parameter[[1L]], "rho12") &&
          !isTRUE(pair$modelled[[1L]])
      ) {
        hit <- which(targets$parm == "rho12")
        return(if (length(hit) == 1L) hit[[1L]] else NA_integer_)
      }
      if (
        identical(pair$level[[1L]], "residual") &&
          identical(pair$parameter[[1L]], "rho12")
      ) {
        return(NA_integer_)
      }

      hit <- which(
        !is.na(targets$parm) & nzchar(trimws(targets$parm)) &
          targets$target_class == "random-effect-correlation" &
          targets$term == pair$parameter[[1L]]
      )
      if (identical(pair$level[[1L]], "phylogenetic")) {
        hit <- hit[startsWith(targets$parm[hit], "cor:phylo:")]
      } else if (identical(pair$level[[1L]], "group")) {
        hit <- hit[!startsWith(targets$parm[hit], "cor:phylo:")]
      }
      if (length(hit) == 1L) {
        return(hit[[1L]])
      }
      NA_integer_
    },
    integer(1L)
  )
}

phase18_correlation_interval_status <- function(
  pair,
  matched,
  profile_ready,
  target_type
) {
  phase18_correlation_check_table(pair, "pair", "modelled")
  if (nrow(pair) != 1L || !is.logical(pair$modelled)) {
    stop("`pair` must contain one row with logical `modelled`.", call. = FALSE)
  }
  if (is.factor(target_type)) target_type <- as.character(target_type)
  if (!isTRUE(matched)) {
    if (isTRUE(pair$modelled[[1L]])) {
      return("newdata_required")
    }
    return("target_unavailable")
  }
  if (isTRUE(profile_ready)) {
    return("profile_ready")
  }
  if (identical(target_type, "derived")) {
    return("derived_interval_unavailable")
  }
  "profile_unavailable"
}

phase18_correlation_interval_route <- function(pair, interval_status) {
  phase18_correlation_check_table(pair, "pair", "level")
  if (nrow(pair) != 1L) {
    stop("`pair` must contain exactly one row.", call. = FALSE)
  }
  if (is.factor(interval_status)) interval_status <- as.character(interval_status)
  if (identical(interval_status, "profile_ready")) {
    return("direct_profile")
  }
  if (identical(interval_status, "newdata_required")) {
    level <- as.character(pair$level[[1L]])
    if (is.na(level) || !nzchar(trimws(level))) return("not_available")
    if (identical(level, "residual")) {
      return("response_scale_profile_newdata")
    }
    return("corpair_profile_newdata")
  }
  "not_available"
}

phase18_empty_correlation_target_inventory <- function() {
  data.frame(
    artifact_grain = character(),
    level = character(),
    group = character(),
    block = character(),
    from_dpar = character(),
    to_dpar = character(),
    class = character(),
    parameter = character(),
    estimate = numeric(),
    min = numeric(),
    max = numeric(),
    n_values = integer(),
    modelled = logical(),
    profile_target = character(),
    target_type = character(),
    profile_ready = logical(),
    profile_note = character(),
    interval_route = character(),
    interval_status = character(),
    stringsAsFactors = FALSE
  )
}
