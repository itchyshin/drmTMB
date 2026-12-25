phase18_spatial_q2_safe <- function(expr) {
  tryCatch(suppressWarnings(expr), error = function(e) NULL)
}

phase18_spatial_q2_finite <- function(value, size) {
  if (!is.numeric(value) || !is.null(dim(value)) || length(value) != size) {
    return(rep(NA_real_, size))
  }
  value <- as.numeric(value)
  value[!is.finite(value)] <- NA_real_
  value
}

phase18_spatial_q2_check_fit <- function(
  fit,
  cell_id,
  replicate,
  elapsed,
  warnings
) {
  if (!is.list(fit) || is.data.frame(fit)) {
    stop("`fit` must be a fitted model or a list-like fit.", call. = FALSE)
  }
  if (
    !is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))
  ) {
    stop(
      "`cell_id` must be one non-empty character string or NA_character_.",
      call. = FALSE
    )
  }
  if (
    !is.numeric(replicate) || !is.null(dim(replicate)) ||
      length(replicate) != 1L || is.nan(replicate) ||
      (!is.na(replicate) &&
        (!is.finite(replicate) || replicate <= 0 ||
          replicate != floor(replicate) || replicate > .Machine$integer.max))
  ) {
    stop(
      "`replicate` must be one positive whole number or NA_integer_.",
      call. = FALSE
    )
  }
  if (
    !is.numeric(elapsed) || !is.null(dim(elapsed)) ||
      length(elapsed) != 1L || is.nan(elapsed) ||
      (!is.na(elapsed) && (!is.finite(elapsed) || elapsed < 0))
  ) {
    stop(
      "`elapsed` must be one non-negative finite number or NA_real_.",
      call. = FALSE
    )
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop("`warnings` must be a non-missing character vector.", call. = FALSE)
  }
  invisible(NULL)
}

phase18_spatial_q2_check_profiles <- function(
  profile_parameters,
  profile_level,
  profile_args
) {
  if (
    !is.character(profile_parameters) || !is.null(dim(profile_parameters)) ||
      anyNA(profile_parameters) || any(!nzchar(trimws(profile_parameters)))
  ) {
    stop(
      "`profile_parameters` must be a character vector of non-empty names.",
      call. = FALSE
    )
  }
  if (
    !is.numeric(profile_level) || !is.null(dim(profile_level)) ||
      length(profile_level) != 1L || !is.finite(profile_level) ||
      profile_level <= 0 || profile_level >= 1
  ) {
    stop("`profile_level` must be one number between 0 and 1.", call. = FALSE)
  }
  if (
    !is.list(profile_args) || is.data.frame(profile_args) ||
      !is.null(dim(profile_args)) ||
      (length(profile_args) > 0L &&
        (is.null(names(profile_args)) || anyNA(names(profile_args)) ||
          any(!nzchar(trimws(names(profile_args)))) ||
          anyDuplicated(names(profile_args)) > 0L))
  ) {
    stop("`profile_args` must be a uniquely named list.", call. = FALSE)
  }
  if (any(names(profile_args) %in% c("object", "parm", "method", "level"))) {
    stop(
      "`profile_args` must not override object, parm, method or level.",
      call. = FALSE
    )
  }
  if ("ystep" %in% names(profile_args)) {
    step <- profile_args[["ystep"]]
    if (
      !is.numeric(step) || !is.null(dim(step)) ||
        length(step) != 1L || !is.finite(step) || step <= 0
    ) {
      stop(
        "`profile_args$ystep` must be one positive finite number.",
        call. = FALSE
      )
    }
  }
  invisible(NULL)
}

phase18_summarise_spatial_q2_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character(),
  profile_parameters = character(),
  profile_level = 0.70,
  profile_args = list(ystep = 0.50)
) {
  if (missing(fit) || missing(truth)) {
    stop("`fit` and `truth` are required.", call. = FALSE)
  }
  if (is.data.frame(truth)) {
    truth <- attr(truth, "truth", exact = TRUE)
  }
  if (!is.list(truth) || !identical(truth[["surface"]], "spatial_q2")) {
    stop("`truth` must be a spatial q2 truth object.", call. = FALSE)
  }

  check_truth <- function(field, expected = NULL, positive = FALSE) {
    value <- truth[[field]]
    size <- if (is.null(expected)) 1L else length(expected)
    if (
      !is.numeric(value) || !is.null(dim(value)) || length(value) != size ||
        (!is.null(expected) && !setequal(names(value), expected)) ||
        any(!is.finite(value)) || (positive && any(value <= 0))
    ) {
      stop(
        "`truth$", field, "` must contain ", size, " finite ",
        if (positive) "positive " else "",
        "value(s)",
        if (!is.null(expected)) {
          paste0(" named ", paste(expected, collapse = ", "))
        } else {
          ""
        },
        ".",
        call. = FALSE
      )
    }
    value
  }
  beta_mu1 <- check_truth("beta_mu1", c("(Intercept)", "x"))
  beta_mu2 <- check_truth("beta_mu2", c("(Intercept)", "x"))
  sigma_truth <- check_truth("sigma", c("sigma1", "sigma2"), positive = TRUE)
  sd_truth <- check_truth("sd_spatial", c("mu1", "mu2"), positive = TRUE)
  rho_spatial_truth <- check_truth("rho_spatial")
  rho12_truth <- check_truth("rho12")
  if (abs(rho_spatial_truth) >= 1 || abs(rho12_truth) >= 1) {
    stop(
      "`truth$rho_spatial` and `truth$rho12` must have absolute value below 1.",
      call. = FALSE
    )
  }
  geometry <- truth[["geometry"]]
  if (
    !is.character(geometry) || !is.null(dim(geometry)) ||
      length(geometry) != 1L || is.na(geometry) ||
      !geometry %in% c("ring", "stretched", "clustered")
  ) {
    stop(
      "`truth$geometry` must be 'ring', 'stretched' or 'clustered'.",
      call. = FALSE
    )
  }

  phase18_spatial_q2_check_fit(fit, cell_id, replicate, elapsed, warnings)
  phase18_spatial_q2_check_profiles(
    profile_parameters, profile_level, profile_args
  )

  safe <- phase18_spatial_q2_safe
  finite <- phase18_spatial_q2_finite
  scalar <- function(expr) finite(safe(expr), 1L)
  sigma_estimate <- safe(stats::sigma(fit))
  sigma1 <- scalar(sigma_estimate[["sigma1"]][[1L]])
  sigma2 <- scalar(sigma_estimate[["sigma2"]][[1L]])
  sd_estimate <- safe(fit[["sdpars"]][["mu"]])
  cor_estimate <- safe(fit[["corpars"]][["spatial"]])

  truth_value <- c(
    beta_mu1,
    beta_mu2,
    sigma1 = sigma_truth[["sigma1"]],
    sigma2 = sigma_truth[["sigma2"]],
    spatial_sd1 = sd_truth[["mu1"]],
    spatial_sd2 = sd_truth[["mu2"]],
    spatial_cor = rho_spatial_truth,
    rho12 = rho12_truth
  )
  names(truth_value) <- c(
    paste0("mu1:", names(beta_mu1)),
    paste0("mu2:", names(beta_mu2)),
    "sigma1",
    "sigma2",
    "spatial:sd1",
    "spatial:sd2",
    "spatial:cor",
    "rho12"
  )

  estimate <- c(
    finite(safe(stats::coef(fit, dpar = "mu1")[names(beta_mu1)]), 2L),
    finite(safe(stats::coef(fit, dpar = "mu2")[names(beta_mu2)]), 2L),
    sigma1 = sigma1,
    sigma2 = sigma2,
    spatial_sd1 = scalar(sd_estimate[[1L]]),
    spatial_sd2 = scalar(sd_estimate[[2L]]),
    spatial_cor = scalar(cor_estimate[[1L]]),
    rho12 = scalar(rho12(fit)[[1L]])
  )
  names(estimate) <- names(truth_value)
  std_error <- phase18_spatial_q2_fixed_effect_se(fit, names(estimate))

  convergence <- safe(fit[["opt"]][["convergence"]])
  pd_hess <- safe(fit[["sdr"]][["pdHess"]])
  n_obs <- safe(stats::nobs(fit))
  if (
    !is.numeric(n_obs) || !is.null(dim(n_obs)) ||
      length(n_obs) != 1L || !is.finite(n_obs) ||
      n_obs < 0 || n_obs != floor(n_obs)
  ) {
    n_obs <- NA_integer_
  }

  out <- data.frame(
    surface = "spatial_q2",
    geometry = unname(geometry),
    cell_id = unname(cell_id),
    replicate = unname(replicate),
    parameter = names(estimate),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(std_error),
    error = finite(estimate - truth_value, length(estimate)),
    converged = is.numeric(convergence) &&
      is.null(dim(convergence)) && length(convergence) == 1L &&
      is.finite(convergence) && isTRUE(convergence == 0),
    pdHess = is.logical(pd_hess) &&
      is.null(dim(pd_hess)) && isTRUE(pd_hess),
    nobs = unname(n_obs),
    elapsed = unname(elapsed),
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    row.names = NULL,
    stringsAsFactors = FALSE
  )

  profile_map <- phase18_spatial_q2_profile_parameter_map(
    fit,
    parameters = profile_parameters
  )

  # Construct the fallback without invoking a fit-dependent profile helper.
  empty_profiles <- function() {
    result <- out
    n <- nrow(result)
    result$profile.conf.low <- rep(NA_real_, n)
    result$profile.conf.high <- rep(NA_real_, n)
    result$profile.conf.level <- rep(as.numeric(profile_level), n)
    result$profile.method <- rep(NA_character_, n)
    result$profile.status <- rep("not_requested", n)
    result$profile.message <- rep("", n)
    result
  }

  failed_profiles <- function(message) {
    result <- empty_profiles()
    requested <- result[["parameter"]] %in% names(profile_map)
    if (any(requested)) {
      result$profile.status[requested] <- "failed"
      result$profile.message[requested] <- message
    }
    result
  }

  result <- tryCatch(
    suppressWarnings(phase18_profile_interval_columns(
      out,
      fit = fit,
      parameters = profile_map,
      conf.level = profile_level,
      interval_scale = "response",
      profile_args = profile_args
    )),
    error = function(e) failed_profiles(conditionMessage(e))
  )

  if (
    !is.data.frame(result) ||
      !identical(result[["parameter"]], out[["parameter"]]) ||
      !all(c(
        "profile.conf.low", "profile.conf.high",
        "profile.status", "profile.message"
      ) %in% names(result)) ||
      !is.character(result[["profile.status"]]) ||
      !is.character(result[["profile.message"]])
  ) {
    stop("Invalid profile interval result.", call. = FALSE)
  }

  unavailable <- result[["parameter"]] %in% setdiff(
    profile_parameters, names(profile_map)
  )
  if (any(unavailable)) {
    result$profile.status[unavailable] <- "failed"
    result$profile.message[unavailable] <- "Profile parameter unavailable in fit."
  }

  for (column in c("profile.conf.low", "profile.conf.high")) {
    result[[column]] <- finite(result[[column]], nrow(result))
  }

  invalid <- result[["parameter"]] %in% names(profile_map) &
    (!is.finite(result[["profile.conf.low"]]) |
      !is.finite(result[["profile.conf.high"]])) &
    result[["profile.status"]] %in% c("ok", "success", "complete")
  if (any(invalid)) {
    result$profile.status[invalid] <- "failed"
    result$profile.message[invalid] <-
      "Profile interval has missing or non-finite bounds."
  }
  result
}

phase18_spatial_q2_fixed_effect_se <- function(fit, parameter) {
  if (
    !is.character(parameter) || !is.null(dim(parameter)) ||
      anyNA(parameter) || any(!nzchar(parameter))
  ) {
    stop("`parameter` must be a vector of non-empty names.", call. = FALSE)
  }
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  safe <- phase18_spatial_q2_safe
  coefficients <- safe(summary(fit)[["coefficients"]])
  if (is.data.frame(coefficients)) {
    values <- safe(coefficients[["std_error"]])
  } else if (is.matrix(coefficients) &&
             "std_error" %in% colnames(coefficients)) {
    values <- safe(coefficients[, "std_error", drop = TRUE])
  } else {
    return(out)
  }
  labels <- safe(rownames(coefficients))
  if (
    is.null(labels) || !is.numeric(values) || !is.null(dim(values)) ||
      length(values) != length(labels)
  ) {
    return(out)
  }
  matched <- match(parameter, labels)
  ok <- !is.na(matched)
  out[ok] <- values[matched[ok]]
  out[!is.finite(out)] <- NA_real_
  out
}

phase18_spatial_q2_profile_parameter_map <- function(
  fit,
  parameters = character()
) {
  if (!is.list(fit) || is.data.frame(fit)) {
    stop("`fit` must be a fitted model or a list-like fit.", call. = FALSE)
  }
  if (
    !is.character(parameters) || !is.null(dim(parameters)) ||
      anyNA(parameters) || any(!nzchar(trimws(parameters)))
  ) {
    stop("`parameters` must be a character vector.", call. = FALSE)
  }
  allowed <- c("spatial:sd1", "spatial:sd2", "spatial:cor", "rho12")
  if (any(!parameters %in% allowed)) {
    stop(
      "`parameters` must contain only ", paste(allowed, collapse = ", "), ".",
      call. = FALSE
    )
  }

  safe <- phase18_spatial_q2_safe
  sd_names <- safe(names(fit[["sdpars"]][["mu"]]))
  cor_names <- safe(names(fit[["corpars"]][["spatial"]]))
  map <- stats::setNames(character(), character())
  for (i in seq_len(min(2L, length(sd_names)))) {
    label <- sd_names[[i]]
    if (!is.na(label) && nzchar(trimws(label))) {
      map[paste0("spatial:sd", i)] <- paste0("sd:mu:", label)
    }
  }
  if (
    length(cor_names) > 0L && !is.na(cor_names[[1L]]) &&
      nzchar(trimws(cor_names[[1L]]))
  ) {
    map["spatial:cor"] <- paste0("cor:spatial:", cor_names[[1L]])
  }
  map["rho12"] <- "rho12"
  map[intersect(parameters, names(map))]
}
