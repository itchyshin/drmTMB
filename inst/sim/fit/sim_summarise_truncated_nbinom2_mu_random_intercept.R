phase18_truncated_nbinom2_mu_ri_safe <- function(expr) {
  tryCatch(suppressWarnings(expr), error = function(e) NULL)
}

phase18_truncated_nbinom2_mu_ri_finite <- function(value, size) {
  if (!is.numeric(value) || !is.null(dim(value)) || length(value) != size) {
    return(rep(NA_real_, size))
  }
  value <- as.numeric(value)
  value[!is.finite(value)] <- NA_real_
  value
}

phase18_truncated_nbinom2_mu_ri_check_fit <- function(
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

phase18_truncated_nbinom2_mu_ri_check_profile <- function(
  profile_random_sd,
  profile_level
) {
  if (
    !is.logical(profile_random_sd) || !is.null(dim(profile_random_sd)) ||
      length(profile_random_sd) != 1L || is.na(profile_random_sd)
  ) {
    stop("`profile_random_sd` must be TRUE or FALSE.", call. = FALSE)
  }
  if (
    !is.numeric(profile_level) || !is.null(dim(profile_level)) ||
      length(profile_level) != 1L || !is.finite(profile_level) ||
      profile_level <= 0 || profile_level >= 1
  ) {
    stop("`profile_level` must be one number between 0 and 1.", call. = FALSE)
  }
  invisible(NULL)
}

phase18_summarise_truncated_nbinom2_mu_ri_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character(),
  profile_random_sd = TRUE,
  profile_level = 0.70
) {
  if (missing(fit) || missing(truth)) {
    stop("`fit` and `truth` are required.", call. = FALSE)
  }
  if (is.data.frame(truth)) {
    truth <- attr(truth, "truth", exact = TRUE)
  }
  if (
    !is.list(truth) ||
      !identical(truth[["surface"]], "truncated_nbinom2_mu_random_intercept")
  ) {
    stop(
      "`truth` must be a truncated NB2 mu random-intercept truth object.",
      call. = FALSE
    )
  }
  check_truth <- function(field, expected, positive = FALSE) {
    value <- truth[[field]]
    if (
      !is.numeric(value) || !is.null(dim(value)) ||
        length(value) != length(expected) ||
        !setequal(names(value), expected) ||
        any(!is.finite(value)) || (positive && any(value <= 0))
    ) {
      stop(
        "`truth$", field, "` must contain finite ",
        if (positive) "positive " else "",
        "values named ", paste(expected, collapse = ", "), ".",
        call. = FALSE
      )
    }
    value
  }
  mu_truth <- check_truth("beta_mu", c("(Intercept)", "x"))
  sigma_truth <- check_truth("beta_sigma", c("(Intercept)", "z"))
  sd_truth <- check_truth("sd", "(1 | id)", positive = TRUE)

  phase18_truncated_nbinom2_mu_ri_check_fit(
    fit, cell_id, replicate, elapsed, warnings
  )
  phase18_truncated_nbinom2_mu_ri_check_profile(
    profile_random_sd, profile_level
  )

  safe <- phase18_truncated_nbinom2_mu_ri_safe
  finite <- phase18_truncated_nbinom2_mu_ri_finite
  extract <- function(value, target) {
    finite(safe(value[names(target)]), length(target))
  }
  mu_est <- extract(stats::coef(fit, dpar = "mu"), mu_truth)
  sigma_est <- extract(stats::coef(fit, dpar = "sigma"), sigma_truth)
  sd_est <- extract(fit[["sdpars"]][["mu"]], sd_truth)

  estimate <- c(mu_est, sigma_est, sd_est)
  truth_value <- c(mu_truth, sigma_truth, sd_truth)
  parameter <- c(
    paste0("mu:", names(mu_truth)),
    paste0("sigma:", names(sigma_truth)),
    paste0("sd:mu:", names(sd_truth))
  )
  names(estimate) <- parameter
  names(truth_value) <- parameter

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
    surface = "truncated_nbinom2_mu_random_intercept",
    cell_id = unname(cell_id),
    replicate = unname(replicate),
    parameter = parameter,
    parameter_class = c(
      rep("fixed_mu", length(mu_est)),
      rep("fixed_sigma", length(sigma_est)),
      rep("random_sd", length(sd_est))
    ),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(
      phase18_truncated_nbinom2_mu_ri_std_error(fit, parameter)
    ),
    error = finite(estimate - truth_value, length(parameter)),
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
  phase18_truncated_nbinom2_mu_ri_attach_profiles(
    out,
    fit = fit,
    profile_random_sd = profile_random_sd,
    profile_level = profile_level
  )
}

phase18_truncated_nbinom2_mu_ri_attach_profiles <- function(
  summary,
  fit,
  profile_random_sd,
  profile_level
) {
  phase18_truncated_nbinom2_mu_ri_check_profile(
    profile_random_sd, profile_level
  )
  if (
    !is.data.frame(summary) ||
      !all(c("parameter", "parameter_class") %in% names(summary)) ||
      !is.character(summary[["parameter"]]) ||
      !is.character(summary[["parameter_class"]]) ||
      anyNA(summary[["parameter"]]) ||
      anyNA(summary[["parameter_class"]]) ||
      any(!nzchar(summary[["parameter"]]))
  ) {
    stop(
      "`summary` must be a data frame with parameter and parameter_class.",
      call. = FALSE
    )
  }
  if (!is.list(fit) || is.data.frame(fit)) {
    stop("`fit` must be a fitted model or a list-like fit.", call. = FALSE)
  }

  n <- nrow(summary)
  summary$profile.conf.low <- rep(NA_real_, n)
  summary$profile.conf.high <- rep(NA_real_, n)
  summary$profile.conf.level <- rep(as.numeric(profile_level), n)
  summary$profile.method <- rep(NA_character_, n)
  summary$profile.status <- rep("not_requested", n)
  summary$profile.message <- rep("", n)
  if (!profile_random_sd) {
    return(summary)
  }

  finite <- phase18_truncated_nbinom2_mu_ri_finite
  safe <- phase18_truncated_nbinom2_mu_ri_safe
  rows <- which(summary[["parameter_class"]] == "random_sd")
  for (row in rows) {
    ci <- tryCatch(
      suppressWarnings(stats::confint(
        fit,
        parm = summary[["parameter"]][[row]],
        method = "profile",
        level = profile_level,
        trace = FALSE,
        ystep = 0.50
      )),
      error = function(e) e
    )
    summary$profile.method[[row]] <- "profile"
    if (inherits(ci, "error")) {
      summary$profile.status[[row]] <- "failed"
      summary$profile.message[[row]] <- conditionMessage(ci)
      next
    }

    lower <- finite(safe(ci[["lower"]][[1L]]), 1L)
    upper <- finite(safe(ci[["upper"]][[1L]]), 1L)
    status <- safe(ci[["conf.status"]][[1L]])
    message <- safe(ci[["profile.message"]][[1L]])
    summary$profile.conf.low[[row]] <- lower
    summary$profile.conf.high[[row]] <- upper

    if (!is.character(status) || !is.null(dim(status)) ||
        length(status) != 1L || is.na(status) || !nzchar(status)) {
      status <- "failed"
    }
    if (!is.character(message) || !is.null(dim(message)) ||
        length(message) != 1L || is.na(message)) {
      message <- ""
    }
    if (!is.finite(lower) || !is.finite(upper)) {
      if (status %in% c("ok", "success", "complete")) {
        status <- "failed"
      }
      if (!nzchar(message)) {
        message <- "Profile interval has missing or non-finite bounds."
      }
    }
    summary$profile.status[[row]] <- status
    summary$profile.message[[row]] <- message
  }
  summary
}

phase18_truncated_nbinom2_mu_ri_std_error <- function(fit, parameter) {
  if (
    !is.character(parameter) || !is.null(dim(parameter)) ||
      anyNA(parameter) || any(!nzchar(parameter))
  ) {
    stop("`parameter` must be a vector of non-empty names.", call. = FALSE)
  }
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  safe <- phase18_truncated_nbinom2_mu_ri_safe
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
