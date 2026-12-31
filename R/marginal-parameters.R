#' Marginal summaries of predicted distributional parameters
#'
#' `marginal_parameters()` averages predicted distributional parameters over
#' fitted rows or a supplied `newdata` grid. It is a simple plug-in summary
#' layer built on [predict_parameters()], intended for interpretation tables and
#' plotting helpers that need averages rather than row-level predictions.
#'
#' This helper does not compute uncertainty, contrasts, or profile intervals.
#' It reports unweighted averages of already-predicted parameter values. For
#' population-level summaries, supply an explicit `newdata` grid; with
#' `newdata = NULL`, the fitted-row prediction contract is the same as
#' [predict.drmTMB()].
#'
#' Averaging uses a moment-appropriate scale so that dispersion and correlation
#' summaries stay interpretable. On `type = "response"`, standard-deviation
#' parameters (`sigma`, `sigma1`, `sigma2`, and random-effect `sd(...)` models)
#' are averaged on the variance scale (the reported value is the root of the
#' mean squared per-row SD), and correlation parameters (`rho12`) are averaged
#' on the Fisher-z scale. Location and other parameters use the arithmetic
#' mean. On `type = "link"`, all parameters are already on an unconstrained
#' scale, so the arithmetic mean of the linear predictor is reported unchanged.
#' These remain unweighted plug-in summaries, not exact marginal moments of the
#' mixture over rows.
#'
#' The returned table carries the same interval provenance columns as
#' [predict_parameters()]. In this first contract, marginal summaries are point
#' estimates with `conf.status = "not_requested"` and
#' `interval_source = "not_available"`.
#'
#' @param object A `drmTMB` fit.
#' @param newdata Optional data frame for prediction. If omitted, fitted rows
#'   are used.
#' @param dpar Optional character vector of distributional parameters to
#'   summarise, including fitted random-effect scale model names such as
#'   `"sd(id)"`. `NULL` summarises all fitted outcome distributional parameters
#'   (excluding imputation submodel parameters on joint `mi()` fits).
#' @param by Optional character vector of columns in `newdata` used to define
#'   marginal groups. `NULL` averages over all prediction rows for each
#'   distributional parameter.
#' @param type Prediction scale: `"response"` or `"link"`.
#' @param ... Reserved for future options.
#'
#' @return A data frame with one row per distributional parameter and grouping
#'   combination. The returned columns are `dpar`, `component`, `type`,
#'   optional `by` columns, `estimate`, `n`, `conf.status`, and
#'   `interval_source`.
#'
#' @examples
#' set.seed(20260523)
#' n <- 48
#' x <- seq(-1.5, 1.5, length.out = n)
#' habitat <- factor(rep(c("reef", "sand"), length.out = n))
#' eta <- 0.4 + 0.7 * x + ifelse(habitat == "reef", 0.25, -0.15)
#' sigma <- exp(-0.35 + 0.15 * x)
#' dat <- data.frame(y = eta + rnorm(n, sd = sigma), x = x, habitat = habitat)
#' fit <- drmTMB(bf(y ~ x + habitat, sigma ~ x), data = dat)
#' grid <- prediction_grid(
#'   fit,
#'   focal = "habitat",
#'   at = list(habitat = levels(dat$habitat)),
#'   margin = "empirical"
#' )
#' marginal_parameters(fit, newdata = grid, dpar = c("mu", "sigma"), by = "habitat")
#' @export
marginal_parameters <- function(object, ...) {
  UseMethod("marginal_parameters")
}

#' @rdname marginal_parameters
#' @export
marginal_parameters.drmTMB <- function(
  object,
  newdata = NULL,
  dpar = NULL,
  by = NULL,
  type = c("response", "link"),
  ...
) {
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort("{.arg ...} is reserved for future options.")
  }
  type <- match.arg(type)
  validate_marginal_parameters_newdata(newdata)
  by_info <- marginal_parameters_by_columns(newdata, by)
  if (is.null(dpar)) {
    dpar <- marginal_parameters_default_dpars(object)
  }

  pred <- predict_parameters(
    object,
    newdata = newdata,
    dpar = dpar,
    type = type,
    include_newdata = length(by_info$output) > 0L
  )
  marginalise_parameter_predictions(pred, by = by_info$output)
}

marginal_parameters_default_dpars <- function(object) {
  available <- names(object$coefficients)
  if (length(available) == 0L) {
    return(NULL)
  }
  imputation <- marginal_parameters_imputation_dpars(object)
  model_dpars <- object$model$dpars
  if (is.character(model_dpars) && length(model_dpars) > 0L) {
    outcome <- available[available %in% model_dpars]
    outcome <- setdiff(outcome, imputation)
    if (length(outcome) > 0L) {
      return(outcome)
    }
  }
  outcome <- setdiff(available, imputation)
  if (length(outcome) == 0L) {
    return(NULL)
  }
  outcome
}

marginal_parameters_imputation_dpars <- function(object) {
  available <- names(object$coefficients)
  if (length(available) == 0L) {
    return(character())
  }
  from_metadata <- character()
  predictors <- list(
    object$model$missing_predictor,
    object$model$missing_predictor2
  )
  if (is.list(object$missing_data$predictors)) {
    predictors <- c(predictors, unname(object$missing_data$predictors))
  }
  for (predictor in predictors) {
    if (!is.list(predictor) || isFALSE(predictor$enabled)) {
      next
    }
    variable <- predictor$variable
    if (
      !is.character(variable) ||
        length(variable) != 1L ||
        is.na(variable) ||
        !nzchar(variable)
    ) {
      next
    }
    from_metadata <- c(
      from_metadata,
      paste0("mi_", variable),
      paste0("sigma_mi_", variable),
      paste0("zoi_mi_", variable),
      paste0("coi_mi_", variable),
      paste0("sd_mi_group_", variable)
    )
    struct_type <- predictor$structured$type
    if (
      is.character(struct_type) &&
        length(struct_type) == 1L &&
        !is.na(struct_type) &&
        nzchar(struct_type)
    ) {
      from_metadata <- c(
        from_metadata,
        paste0("sd_mi_", struct_type, "_", variable)
      )
    }
  }
  prefix_matches <- available[
    grepl("^(mi|sigma_mi|zoi_mi|coi_mi|sd_mi)_", available)
  ]
  intersect(available, unique(c(from_metadata, prefix_matches)))
}

validate_marginal_parameters_newdata <- function(newdata) {
  if (!is.null(newdata) && !is.data.frame(newdata)) {
    cli::cli_abort("{.arg newdata} must be a data frame.")
  }
  invisible(newdata)
}

marginal_parameters_by_columns <- function(newdata, by) {
  if (is.null(by)) {
    return(list(input = character(), output = character()))
  }
  if (!is.character(by) || length(by) < 1L || anyNA(by)) {
    cli::cli_abort(
      "{.arg by} must be a character vector of columns in {.arg newdata}."
    )
  }
  if (is.null(newdata)) {
    cli::cli_abort("{.arg by} requires {.arg newdata}.")
  }
  missing <- setdiff(by, names(newdata))
  if (length(missing) > 0L) {
    cli::cli_abort(c(
      "Column{?s} named in {.arg by} {?is/are} not present in {.arg newdata}: {.val {missing}}.",
      i = "Available columns: {.val {names(newdata)}}."
    ))
  }
  output_names <- predict_parameters_newdata_names(names(newdata))
  output <- output_names[match(by, names(newdata))]
  list(input = by, output = output)
}

marginalise_parameter_predictions <- function(pred, by) {
  # `n` is the output's row count, so a grouping column of that name moves aside.
  if ("n" %in% by) {
    renamed <- make.unique(c(names(pred), "newdata_n"), sep = "_")
    renamed <- renamed[[length(renamed)]]
    names(pred)[names(pred) == "n"] <- renamed
    by[by == "n"] <- renamed
  }
  group_cols <- c("dpar", "component", "type", by)
  # Match values before grouping so formatting cannot merge distinct keys.
  values <- do.call(c, unname(lapply(pred[group_cols], function(x) {
    if (is.matrix(x)) {
      return(lapply(seq_len(ncol(x)), function(j) x[, j, drop = TRUE]))
    }
    list(x)
  })))
  codes <- lapply(values, function(x) {
    if (is.factor(x)) x <- as.integer(x)
    match(x, x)
  })
  ord <- do.call(order, unname(codes))
  changed <- Reduce(`|`, lapply(codes, function(x) diff(x[ord]) != 0L))
  keys <- integer(nrow(pred))
  keys[ord] <- cumsum(c(TRUE, changed))
  # Number groups in first-seen order, not lexicographic order.
  groups <- split(seq_along(keys), match(keys, unique(keys)))
  rows <- lapply(unname(groups), function(idx) {
    first <- idx[[1L]]
    out <- pred[first, group_cols, drop = FALSE]
    out$estimate <- marginal_parameter_group_mean(
      pred$estimate[idx],
      component = pred$component[[first]],
      type = pred$type[[first]]
    )
    out$n <- length(idx)
    out$conf.status <- "not_requested"
    out$interval_source <- "not_available"
    row.names(out) <- NULL
    out
  })
  out <- {
    result <- do.call(rbind, rows)
    # Binding factor rows can turn missing codes into an explicit NA level.
    # Recover the original grouping values without re-encoding them.
    first_rows <- which(!duplicated(keys))
    original_groups <- pred[first_rows, group_cols, drop = FALSE]
    for (column in group_cols) {
      result[[column]] <- original_groups[[column]]
    }
    result
  }
  row.names(out) <- NULL
  out
}

# Average predicted distributional parameters on a moment-appropriate scale.
#
# A plain arithmetic mean of response-scale standard deviations is not the SD of
# any marginal distribution, and an arithmetic mean of response-scale
# correlations is not a valid pooled correlation. On the response scale we
# therefore average dispersion parameters on the variance scale (RMS of the
# per-row SDs) and correlation parameters on the Fisher-z scale. Location and
# other parameters keep the arithmetic mean. On the link scale the predictors
# are already unconstrained, so the arithmetic mean of the linear predictor is
# reported unchanged.
marginal_parameter_group_mean <- function(values, component, type) {
  if (!identical(type, "response")) {
    return(mean(values))
  }
  if (
    component %in% c("distributional-scale", "random-effect-sd-model")
  ) {
    return(sqrt(mean(values^2)))
  }
  if (identical(component, "residual-correlation")) {
    clamped <- pmax(pmin(values, 1 - 1e-12), -(1 - 1e-12))
    return(tanh(mean(atanh(clamped))))
  }
  mean(values)
}
