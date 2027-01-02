# Joint routes use the same prepared likelihood as direct Julia. Keep R's
# formula preparation here and pass only versioned primitive data to Julia.
drm_julia_joint_requested <- function(formula, impute, missing) {
  if (!is.null(impute) ||
      (is.list(missing) && identical(missing$predictor, "model"))) {
    return(TRUE)
  }
  if (is.null(formula) || is.null(formula$entries)) {
    return(FALSE)
  }
  any(vapply(formula$entries, function(entry) {
    length(drm_find_mi_calls(entry$rhs)) > 0L
  }, logical(1)))
}

drm_julia_require_joint_capability <- function(
  available = isTRUE(JuliaCall::julia_eval("isdefined(drmTMB_backend, :drm_bridge_joint)"))
) {
  if (!isTRUE(available)) {
    cli::cli_abort(c(
      "Your DRModels.jl / DRM.jl checkout is too old for this joint missing-predictor model.",
      i = "The loaded checkout does not provide {.code drm_bridge_joint}.",
      i = "Update the checkout referenced by {.envvar DRMODELS_JL_PATH} (or legacy {.envvar DRM_JL_PATH}), restart R, and retry."
    ))
  }
  invisible(TRUE)
}

drm_julia_call_joint <- function(payload) {
  if (!is.list(payload) || !length(payload) || is.null(names(payload))) {
    cli::cli_abort("{.arg payload} must be a non-empty named list.")
  }
  fields <- names(payload)
  if (anyNA(fields) || any(!nzchar(fields)) || anyDuplicated(fields)) {
    cli::cli_abort("{.arg payload} names must be unique, non-empty and non-missing.")
  }
  schema <- payload[["schema"]]
  if (!is.character(schema) || length(schema) != 1L || is.na(schema) || !nzchar(schema)) {
    cli::cli_abort("{.code payload$schema} must be a single non-empty, non-missing string.")
  }

  if (!requireNamespace("JuliaCall", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} requires the {.pkg JuliaCall} package.",
      i = "Install it with {.code install.packages(\"JuliaCall\")}, then retry."
    ))
  }
  drm_julia_setup()
  drm_julia_require_joint_capability()
  JuliaCall::julia_call("drmTMB_backend.drm_bridge_joint", payload)
}

drmTMB_julia_joint_bridge <- function(
  formula, family, data, env, weights_missing, control, impute, missing,
  REML = FALSE, call
) {
  if (!is.logical(REML) || length(REML) != 1L || is.na(REML)) {
    cli::cli_abort("{.arg REML} must be a single non-missing logical value.")
  }
  if (!is.logical(weights_missing) || length(weights_missing) != 1L || is.na(weights_missing)) {
    cli::cli_abort("{.arg weights_missing} must be a single non-missing logical value.")
  }
  call_weights <- drm_eval_call_weights(call, data, env)
  drm_abort_julia_mi_nonunit_weights(call_weights)
  if (drm_weights_are_unit(call_weights)) {
    weights_missing <- TRUE
  }
  prepared <- tryCatch(drm_julia_joint_prepare(
    formula = formula, family = family, data = data, env = env,
    weights_missing = weights_missing, control = control, impute = impute,
    missing = missing, REML = REML
  ), error = function(cnd) cli::cli_abort(c(
    "Could not prepare the Julia joint missing-predictor model.",
    i = "Supported: Gaussian response with one Gaussian/Bernoulli/ordinal/categorical predictor or two Gaussian predictors, each with a bare additive mi() term and fixed-effect impute model."
  ), parent = cnd))
  result <- drm_julia_call_joint(prepared$payload)
  drm_julia_joint_result(result, prepared, call, formula, family)
}
