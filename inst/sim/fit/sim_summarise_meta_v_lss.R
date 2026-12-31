phase18_summarise_meta_v_lss_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character(),
  layer_estimates = numeric()
) {
  if (is.data.frame(truth)) truth <- attr(truth, "truth", exact = TRUE)
  if (!is.list(truth) || !identical(truth$surface, "meta_v_lss")) {
    stop("`truth` must be a meta_V L/LS/LSS/LSSS/DH truth object.", call. = FALSE)
  }
  if (!is.numeric(layer_estimates) || !is.null(dim(layer_estimates)) ||
      (length(layer_estimates) > 0L &&
       (is.null(names(layer_estimates)) || anyNA(names(layer_estimates)) ||
        any(!nzchar(names(layer_estimates))) || anyDuplicated(names(layer_estimates))))) {
    stop("`layer_estimates` must be a named numeric vector with unique non-empty names.",
      call. = FALSE)
  }
  if (any(is.infinite(layer_estimates)) || any(is.nan(layer_estimates))) {
    stop("`layer_estimates` must contain finite values or NA.", call. = FALSE)
  }
  target <- phase18_meta_v_lss_targets(truth)
  if (length(truth$known_v_type) != 1L ||
      !truth$known_v_type %in% c("vector", "dense")) {
    stop("`truth$known_v_type` must be 'vector' or 'dense'.", call. = FALSE)
  }
  unknown <- setdiff(names(layer_estimates), target$parameter)
  if (length(unknown)) {
    stop("`layer_estimates` contains unknown targets: ", paste(unknown, collapse = ", "),
      ".", call. = FALSE)
  }
  if (!is.list(fit) || !length(fit)) {
    stop("`fit` must be a non-empty meta_V LSS fit.", call. = FALSE)
  }
  n_obs <- tryCatch(stats::nobs(fit), error = function(e) NULL)
  if (!is.numeric(n_obs) || length(n_obs) != 1L || !is.finite(n_obs) ||
      n_obs < 1 || n_obs != floor(n_obs)) {
    stop("`fit` must report a positive whole number of observations through nobs().",
      call. = FALSE)
  }
  estimate <- rep(NA_real_, nrow(target))
  names(estimate) <- target$parameter
  if (length(layer_estimates)) {
    estimate[names(layer_estimates)] <- layer_estimates
  }
  estimate <- phase18_meta_v_lss_fill_fixed_estimates(estimate, fit)
  error <- as.numeric(estimate) - as.numeric(target$truth)
  if (any(is.infinite(error)) || any(is.nan(error))) {
    stop("`fit` and `truth` produced non-finite estimation errors.", call. = FALSE)
  }
  out <- cbind(
    data.frame(
      surface = "meta_v_lss", layer = truth$layer,
      known_v_type = truth$known_v_type, cell_id = cell_id, replicate = replicate,
      parameter = target$parameter, component = target$component,
      estimable_by_formula = target$estimable_by_formula,
      truth = target$truth, estimate = unname(estimate),
      std.error = NA_real_, error = error,
      converged = is.list(fit$opt) && isTRUE(fit$opt$convergence == 0),
      pdHess = is.list(fit$sdr) && isTRUE(fit$sdr$pdHess), nobs = n_obs, elapsed = elapsed,
      warning_count = length(warnings), warnings = paste(warnings, collapse = " | "),
      stringsAsFactors = FALSE
    ),
    data.frame(
      conf.low = NA_real_, conf.high = NA_real_, interval_method = NA_character_,
      interval_status = "not_requested", conf.status = NA_character_,
      interval_message = NA_character_, stringsAsFactors = FALSE
    )
  )
  out
}

phase18_meta_v_lss_targets <- function(truth) {
  if (!is.list(truth) || length(truth$layer) != 1L ||
      !truth$layer %in% c("L", "LS", "LSS", "LSSS", "DH")) {
    stop("`truth$layer` must be one of L, LS, LSS, LSSS, or DH.", call. = FALSE)
  }
  check_beta <- function(name, expected) {
    value <- truth[[name]]
    if (!is.numeric(value) || !is.null(dim(value)) || is.null(names(value)) ||
        anyNA(names(value)) || anyDuplicated(names(value)) ||
        !all(expected %in% names(value)) || any(!is.finite(value))) {
      stop("`truth$", name, "` must contain finite named coefficients for ",
        paste(expected, collapse = " and "), ".", call. = FALSE)
    }
  }
  check_sd <- function(name) {
    value <- truth[[name]]
    if (!is.numeric(value) || !is.null(dim(value)) || length(value) != 1L ||
        !is.finite(value) || value <= 0) {
      stop("`truth$", name, "` must be one positive finite number.", call. = FALSE)
    }
  }
  check_beta("beta_mu", c("(Intercept)", "x"))
  check_beta("beta_sigma", if (truth$layer == "L") "(Intercept)" else c("(Intercept)", "z"))
  if (truth$layer %in% c("LSS", "LSSS")) {
    check_beta("beta_sd_study", c("(Intercept)", "z_study"))
  }
  if (truth$layer == "LSSS") {
    check_beta("beta_sd_effect", c("(Intercept)", "z_effect"))
  }
  if (truth$layer == "DH") check_sd("sd_sigma_study")
  check_sd("sampling_sd")
  add <- function(parameter, component, value, estimable) {
    data.frame(parameter = parameter, component = component, truth = unname(value),
      estimable_by_formula = estimable, stringsAsFactors = FALSE)
  }
  out <- rbind(
    add("mu:(Intercept)", "location_fixed", truth$beta_mu[["(Intercept)"]], TRUE),
    add("mu:x", "location_fixed", truth$beta_mu[["x"]], TRUE),
    add("sigma:(Intercept)", "residual_scale", truth$beta_sigma[["(Intercept)"]], TRUE)
  )
  if (truth$layer != "L") out <- rbind(out, add("sigma:z", "residual_scale", truth$beta_sigma[["z"]], TRUE))
  if (truth$layer %in% c("LSS", "LSSS")) out <- rbind(out,
    add("sd:study:(Intercept)", "study_location_sd", truth$beta_sd_study[["(Intercept)"]], TRUE),
    add("sd:study:z_study", "study_location_sd", truth$beta_sd_study[["z_study"]], TRUE)
  )
  if (truth$layer == "LSSS") out <- rbind(out,
    add("sd:effect:(Intercept)", "effect_location_sd", truth$beta_sd_effect[["(Intercept)"]], TRUE),
    add("sd:effect:z_effect", "effect_location_sd", truth$beta_sd_effect[["z_effect"]], TRUE)
  )
  if (truth$layer == "DH") out <- rbind(out,
    add("sd:sigma_study", "study_scale_sd", truth$sd_sigma_study, TRUE)
  )
  rbind(out, add("known_V:sampling_sd", "known_sampling", truth$sampling_sd, FALSE))
}

phase18_meta_v_lss_fill_fixed_estimates <- function(estimate, fit) {
  for (dpar in c("mu", "sigma")) {
    co <- tryCatch(stats::coef(fit, dpar = dpar), error = function(e) NULL)
    if (!is.numeric(co) || !is.null(dim(co)) || !length(co) || is.null(names(co))) {
      next
    }
    valid <- !is.na(names(co)) & nzchar(names(co)) & is.finite(co) &
      !duplicated(names(co)) & !duplicated(names(co), fromLast = TRUE)
    if (!any(valid)) next
    co <- co[valid]
    keys <- paste0(dpar, ":", names(co))
    matched <- intersect(names(estimate), keys)
    if (length(matched)) {
      estimate[matched] <- unname(co[match(matched, keys)])
    }
  }
  estimate
}
