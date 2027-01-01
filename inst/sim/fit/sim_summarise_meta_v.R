phase18_summarise_meta_v_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  if (is.data.frame(truth)) {
    truth <- attr(truth, "truth", exact = TRUE)
  }
  if (!is.list(truth) || !identical(truth$surface, "meta_v")) {
    stop("`truth` must be a meta_V truth object.", call. = FALSE)
  }
  mu_truth <- truth$beta_mu
  if (!is.numeric(mu_truth) || !is.null(dim(mu_truth)) || length(mu_truth) != 2L ||
      !setequal(names(mu_truth), c("(Intercept)", "x")) || any(!is.finite(mu_truth))) {
    stop("`truth$beta_mu` must contain finite named (Intercept) and x coefficients.",
      call. = FALSE)
  }
  if (!is.numeric(truth$sigma) || !is.null(dim(truth$sigma)) ||
      length(truth$sigma) != 1L || !is.finite(truth$sigma) || truth$sigma <= 0) {
    stop("`truth$sigma` must be one positive finite number.", call. = FALSE)
  }
  if (length(truth$known_v_type) != 1L ||
      !truth$known_v_type %in% c("vector", "dense")) {
    stop("`truth$known_v_type` must be 'vector' or 'dense'.", call. = FALSE)
  }
  if (!is.list(fit) || !length(fit)) {
    stop("`fit` must be a non-empty meta_V fit.", call. = FALSE)
  }
  mu_coef <- tryCatch(stats::coef(fit, dpar = "mu"), error = function(e) NULL)
  if (!is.numeric(mu_coef) || !is.null(dim(mu_coef)) ||
      !all(names(mu_truth) %in% names(mu_coef)) || anyDuplicated(names(mu_coef))) {
    stop("`fit` must have named location coefficients matching `truth$beta_mu`.",
      call. = FALSE)
  }
  mu_est <- mu_coef[names(mu_truth)]
  if (any(!is.finite(mu_est))) {
    stop("`fit` must have finite location coefficients.", call. = FALSE)
  }
  sigma_est <- tryCatch(stats::sigma(fit), error = function(e) NULL)
  if (!is.numeric(sigma_est) || !length(sigma_est) || any(!is.finite(sigma_est)) ||
      any(sigma_est < 0) || length(unique(as.numeric(sigma_est))) != 1L) {
    stop("`fit` must have one constant residual sigma estimate, finite and non-negative.",
      call. = FALSE)
  }
  sigma_est <- as.numeric(sigma_est)[[1L]]
  n_obs <- tryCatch(stats::nobs(fit), error = function(e) NULL)
  if (!is.numeric(n_obs) || length(n_obs) != 1L || !is.finite(n_obs) ||
      n_obs < 1 || n_obs != floor(n_obs)) {
    stop("`fit` must report a positive whole number of observations through nobs().",
      call. = FALSE)
  }

  estimate <- c(mu_est, sigma = sigma_est)
  truth_value <- c(mu_truth, sigma = truth$sigma)
  names(estimate) <- c(paste0("mu:", names(mu_est)), "sigma")
  names(truth_value) <- names(estimate)
  error <- as.numeric(estimate) - as.numeric(truth_value)
  if (any(!is.finite(error))) {
    stop("`fit` and `truth` produced non-finite estimation errors.", call. = FALSE)
  }
  std_error <- phase18_meta_v_standard_errors(fit, names(estimate))
  sigma_interval <- phase18_meta_v_sigma_interval(fit)

  out <- data.frame(
    surface = "meta_v",
    known_v_type = truth$known_v_type,
    cell_id = cell_id,
    replicate = replicate,
    parameter = names(estimate),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(std_error),
    error = error,
    converged = is.list(fit$opt) && isTRUE(fit$opt$convergence == 0),
    pdHess = is.list(fit$sdr) && isTRUE(fit$sdr$pdHess),
    nobs = n_obs,
    elapsed = elapsed,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    stringsAsFactors = FALSE
  )
  out$conf.low <- NA_real_
  out$conf.high <- NA_real_
  out$interval_method <- NA_character_
  out$interval_status <- "not_requested"
  out$conf.status <- NA_character_
  out$interval_message <- NA_character_
  sigma_row <- out$parameter == "sigma"
  out$conf.low[sigma_row] <- sigma_interval$lower
  out$conf.high[sigma_row] <- sigma_interval$upper
  out$interval_method[sigma_row] <- "wald"
  out$interval_status[sigma_row] <- sigma_interval$status
  out$conf.status[sigma_row] <- sigma_interval$conf_status
  out$interval_message[sigma_row] <- sigma_interval$message
  out
}

phase18_meta_v_sigma_interval <- function(fit) {
  failed <- function(message) {
    list(
      lower = NA_real_, upper = NA_real_, status = "failed", conf_status = NA_character_,
      message = message
    )
  }
  ci <- tryCatch(
    stats::confint(fit, parm = "sigma", method = "wald"),
    error = function(e) e
  )
  if (inherits(ci, "error")) {
    return(failed(conditionMessage(ci)))
  }
  if (!is.data.frame(ci) || nrow(ci) != 1L) {
    return(failed("confint() did not return one sigma row"))
  }
  if (!all(c("lower", "upper", "conf.status") %in% names(ci)) ||
      !is.numeric(ci$lower) || !is.numeric(ci$upper) ||
      length(ci$lower) != 1L || length(ci$upper) != 1L ||
      (!is.character(ci$conf.status) && !is.factor(ci$conf.status)) ||
      length(ci$conf.status) != 1L || anyNA(ci$conf.status) ||
      !nzchar(as.character(ci$conf.status[[1L]]))) {
    return(failed("confint() returned malformed sigma bounds or conf.status"))
  }
  lower <- as.numeric(ci$lower[[1L]])
  upper <- as.numeric(ci$upper[[1L]])
  conf_status <- as.character(ci$conf.status[[1L]])
  boundary <- conf_status %in% c("wald", "wald_nonfinite") &&
    identical(lower, 0) && identical(upper, Inf)
  status <- if (boundary) {
    "degenerate_zero_infinite"
  } else if (identical(conf_status, "wald") && is.finite(lower) &&
             is.finite(upper) && lower >= 0 && upper >= lower) {
    "ok"
  } else {
    "failed"
  }
  list(
    lower = lower,
    upper = upper,
    status = status,
    conf_status = conf_status,
    message = if (identical(status, "failed")) conf_status else ""
  )
}

phase18_meta_v_standard_errors <- function(fit, parameter) {
  out <- rep(NA_real_, length(parameter))
  names(out) <- parameter
  if (!length(parameter)) {
    return(out)
  }
  fit_summary <- tryCatch(
    summary(fit),
    error = function(e) NULL
  )
  if (!is.list(fit_summary)) {
    return(out)
  }

  coefficients <- fit_summary$coefficients
  if (is.data.frame(coefficients) && nrow(coefficients) > 0L &&
      "std_error" %in% names(coefficients) && is.numeric(coefficients$std_error) &&
      is.null(dim(coefficients$std_error))) {
    matched <- match(parameter, row.names(coefficients))
    ok <- !is.na(matched)
    out[ok] <- coefficients$std_error[matched[ok]]
  }

  parameters <- fit_summary$parameters
  if ("sigma" %in% parameter && is.data.frame(parameters) &&
      all(c("parm", "std_error") %in% names(parameters)) &&
      (is.character(parameters$parm) || is.factor(parameters$parm)) &&
      is.numeric(parameters$std_error) && is.null(dim(parameters$std_error))) {
    sigma_row <- which(parameters$parm == "sigma")
    if (length(sigma_row) >= 1L) {
      out[["sigma"]] <- parameters$std_error[[sigma_row[[1L]]]]
    }
  }
  out[!is.finite(out) | out < 0] <- NA_real_
  out
}
