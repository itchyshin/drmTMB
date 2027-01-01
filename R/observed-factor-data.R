# Return only variables entering the design directly. In particular, mi(x)
# owns x's state space, and g - g does not fit a coefficient for g.
drm_direct_fixed_columns <- function(rhs) {
  labels <- attr(stats::terms(stats::as.formula(call("~", rhs))), "term.labels")
  unique(unlist(lapply(labels, function(label) {
    drm_direct_term_columns(str2lang(label))
  }), use.names = FALSE))
}

drm_check_factor_support <- function(data, columns, observed, variable = NULL) {
  if (all(observed)) return(invisible(NULL))
  for (name in columns) {
    labels <- as.character(data[[name]])
    unsupported <- setdiff(labels[!observed], labels[observed])
    if (!length(unsupported)) next
    cli::cli_abort(c(
      "Fixed-effect predictor {.field {name}} has {length(unsupported)} unsupported level{?s}: {.val {unsupported}}.",
      "x" = if (is.null(variable)) {
        "No observed response at those levels."
      } else {
        "Neither the response nor {.field {variable}} was observed at those levels."
      },
      "i" = "Set {.code response = \"drop\"} in {.fn miss_control} or supply observations for those levels."
    ), class = "drmTMB_unobserved_factor_level")
  }
  invisible(NULL)
}

# 'fixed' lists direct predictors of the response distribution. 'impute'
# maps each mi() variable to its own vector of direct predictors.
drm_observed_factor_data <- function(data, response, fixed, impute = list(),
                                     policy = c("drop", "include")) {
  policy <- match.arg(policy)
  if (response %in% names(data)) {
    measured <- !is.na(data[[response]])
  } else if (policy == "drop") {
    cli::cli_abort("Factor preparation requires the mu response to be a data column.")
  } else {
    # A transformed response such as log(y) is measured where its variables are.
    variables <- intersect(all.vars(str2lang(response)), names(data))
    measured <- stats::complete.cases(data[variables])
  }
  rows <- if (policy == "drop") which(measured) else seq_len(nrow(data))
  if (policy == "drop") {
    data <- data[rows, , drop = FALSE]
  }
  # Leave missing ordinary predictors and an empty response to the model's
  # existing missing-data checks. Never trim the levels of mi() itself.
  candidates <- intersect(c(fixed, unlist(impute, use.names = FALSE)), names(data))
  candidates <- setdiff(candidates, c(response, names(impute)))
  categorical <- candidates[vapply(candidates, function(name) {
    value <- data[[name]]
    (is.factor(value) || is.character(value)) && !anyNA(value)
  }, logical(1))]
  if (!any(measured) || !length(categorical)) {
    return(list(data = data, original_row = rows))
  }
  if (policy == "include" && any(!measured)) {
    drm_check_factor_support(data, intersect(categorical, fixed), measured)
    # A row can inform z ~ g through y or z. Seeing another imputed
    # variable on that row does not supply information about z ~ g.
    for (variable in intersect(names(impute), names(data))) {
      drm_check_factor_support(
        data, intersect(categorical, impute[[variable]]),
        measured | !is.na(data[[variable]]), variable
      )
    }
  }
  for (name in categorical) {
    value <- drm_droplevels_keep_contrasts_factor(data[[name]], name)
    if (length(unique(value)) < 2L) {
      cli::cli_abort(c(
        "Fixed-effect factor {.field {name}} must have at least two levels.",
        "i" = "Remove {.field {name}} from the formula or include observations at another level."
      ), class = "drmTMB_one_level_factor")
    }
    data[[name]] <- value
  }
  list(data = data, original_row = rows)
}
