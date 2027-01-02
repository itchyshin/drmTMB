phase18_summarise_positive_continuous_mu_ri_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character(),
  profile_random_sd = TRUE,
  profile_level = 0.70
) {
  if (missing(fit) || !is.list(fit) || is.data.frame(fit)) {
    stop("`fit` must be a non-NULL fitted model list.", call. = FALSE)
  }
  if (missing(truth)) {
    stop("`truth` is required.", call. = FALSE)
  }
  if (is.data.frame(truth)) {
    truth <- attr(truth, "truth", exact = TRUE)
  }
  valid_truth <- function(x, expected) {
    is.numeric(x) && is.null(dim(x)) && length(x) == length(expected) &&
      all(is.finite(x)) && setequal(names(x), expected)
  }
  if (
    !is.list(truth) ||
      !identical(truth[["surface"]], "positive_continuous_mu_random_intercept") ||
      !is.character(truth[["family"]]) || length(truth[["family"]]) != 1L ||
      !is.null(dim(truth[["family"]])) ||
      !truth[["family"]] %in% c("lognormal", "gamma") ||
      !valid_truth(truth[["beta_mu"]], c("(Intercept)", "x")) ||
      !valid_truth(truth[["beta_sigma"]], c("(Intercept)", "z")) ||
      !valid_truth(truth[["sd"]], "(1 | id)") || truth[["sd"]] <= 0
  ) {
    stop(
      "`truth` must be a positive-continuous mu random-intercept truth object.",
      call. = FALSE
    )
  }
  if (
    !is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(cell_id))
  ) {
    stop("`cell_id` must be one non-empty string or NA_character_.", call. = FALSE)
  }
  if (
    !is.numeric(replicate) || !is.null(dim(replicate)) ||
      length(replicate) != 1L || is.nan(replicate) ||
      (!is.na(replicate) && (!is.finite(replicate) || replicate < 1 ||
        replicate != floor(replicate) || replicate > .Machine$integer.max))
  ) {
    stop("`replicate` must be one positive integer or NA.", call. = FALSE)
  }
  if (
    !is.numeric(elapsed) || !is.null(dim(elapsed)) || length(elapsed) != 1L ||
      is.nan(elapsed) || (!is.na(elapsed) && (!is.finite(elapsed) || elapsed < 0))
  ) {
    stop("`elapsed` must be one non-negative finite number or NA.", call. = FALSE)
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop("`warnings` must be a character vector without missing values.", call. = FALSE)
  }

  field <- function(x, key) {
    if (is.list(x)) x[[key]] else NULL
  }
  extract <- function(x, target) {
    out <- rep(NA_real_, length(target))
    if (is.numeric(x) && is.null(dim(x)) && !is.null(names(x))) {
      values <- x[match(names(target), names(x))]
      ok <- is.finite(values)
      out[ok] <- values[ok]
    }
    out
  }
  fixed <- function(dpar, target) {
    values <- tryCatch(stats::coef(fit, dpar = dpar), error = function(e) NULL)
    extract(values, target)
  }
  mu_truth <- truth[["beta_mu"]]
  sigma_truth <- truth[["beta_sigma"]]
  sd_truth <- truth[["sd"]]
  estimate <- c(
    fixed("mu", mu_truth),
    fixed("sigma", sigma_truth),
    extract(field(fit[["sdpars"]], "mu"), sd_truth)
  )
  truth_value <- c(mu_truth, sigma_truth, sd_truth)
  parameter <- c(
    paste0("mu:", names(mu_truth)),
    paste0("sigma:", names(sigma_truth)),
    paste0("sd:mu:", names(sd_truth))
  )
  error <- estimate - unname(truth_value)
  error[!is.finite(error)] <- NA_real_
  convergence <- field(fit[["opt"]], "convergence")
  nobs <- tryCatch(stats::nobs(fit), error = function(e) NULL)
  if (
    !is.numeric(nobs) || !is.null(dim(nobs)) || length(nobs) != 1L ||
      !is.finite(nobs) || nobs < 0 || nobs != floor(nobs)
  ) {
    nobs <- NA_real_
  }

  out <- data.frame(
    surface = "positive_continuous_mu_random_intercept",
    family = truth[["family"]],
    cell_id = cell_id,
    replicate = replicate,
    parameter = parameter,
    parameter_class = c(
      rep("fixed_mu", length(mu_truth)),
      rep("fixed_sigma", length(sigma_truth)),
      rep("random_sd", length(sd_truth))
    ),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(
      phase18_positive_continuous_mu_ri_std_error(fit, parameter)
    ),
    error = unname(error),
    converged = is.numeric(convergence) && is.null(dim(convergence)) &&
      isTRUE(convergence == 0),
    pdHess = isTRUE(field(fit[["sdr"]], "pdHess")),
    nobs = nobs,
    elapsed = elapsed,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    stringsAsFactors = FALSE
  )
  phase18_positive_continuous_mu_ri_attach_profiles(
    out,
    fit = fit,
    profile_random_sd = profile_random_sd,
    profile_level = profile_level
  )
}

phase18_positive_continuous_mu_ri_attach_profiles <- function(
  summary,
  fit,
  profile_random_sd,
  profile_level
) {
  if (!is.list(fit) || is.data.frame(fit)) {
    stop("`fit` must be a non-NULL fitted model list.", call. = FALSE)
  }
  if (
    !is.data.frame(summary) || !nrow(summary) ||
      !is.character(summary[["parameter"]]) ||
      !is.character(summary[["parameter_class"]]) ||
      anyNA(summary[["parameter"]]) || anyNA(summary[["parameter_class"]])
  ) {
    stop("`summary` must contain parameter and parameter_class columns.", call. = FALSE)
  }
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

  summary$profile.conf.low <- NA_real_
  summary$profile.conf.high <- NA_real_
  summary$profile.conf.level <- profile_level
  summary$profile.method <- NA_character_
  summary$profile.status <- "not_requested"
  summary$profile.message <- ""
  if (!profile_random_sd) {
    return(summary)
  }

  first <- function(ci, key, fallback) {
    x <- if (is.list(ci)) ci[[key]] else NULL
    if (!length(x) || !is.null(dim(x))) {
      return(fallback)
    }
    if (is.character(fallback)) {
      if (is.character(x) && !is.na(x[[1L]])) return(x[[1L]])
    } else if (is.numeric(x) && is.finite(x[[1L]])) {
      return(as.double(x[[1L]]))
    }
    fallback
  }
  rows <- which(summary$parameter_class == "random_sd")
  for (row in rows) {
    ci <- tryCatch(
      stats::confint(
        fit,
        parm = summary$parameter[[row]],
        method = "profile",
        level = profile_level,
        trace = FALSE,
        ystep = 0.50
      ),
      error = function(e) e
    )
    summary$profile.method[[row]] <- "profile"
    if (inherits(ci, "error")) {
      summary$profile.status[[row]] <- "failed"
      summary$profile.message[[row]] <- conditionMessage(ci)
      next
    }
    low <- first(ci, "lower", NA_real_)
    high <- first(ci, "upper", NA_real_)
    status <- first(ci, "conf.status", "failed")
    if ((!is.finite(low) || !is.finite(high)) && status == "ok") {
      status <- "failed"
    }
    summary$profile.conf.low[[row]] <- low
    summary$profile.conf.high[[row]] <- high
    summary$profile.status[[row]] <- status
    summary$profile.message[[row]] <- first(ci, "profile.message", "")
  }
  summary
}

phase18_positive_continuous_mu_ri_std_error <- function(fit, parameter) {
  if (!is.list(fit) || is.data.frame(fit)) {
    stop("`fit` must be a non-NULL fitted model list.", call. = FALSE)
  }
  if (
    !is.character(parameter) || !is.null(dim(parameter)) ||
      anyNA(parameter) || any(!nzchar(parameter))
  ) {
    stop("`parameter` must contain non-empty parameter names.", call. = FALSE)
  }
  out <- rep(NA_real_, length(parameter))
  names(out) <- parameter
  tryCatch({
    coefficients <- summary(fit)[["coefficients"]]
    if (is.matrix(coefficients)) {
      se <- coefficients[, "std_error"]
    } else if (is.list(coefficients)) {
      se <- coefficients[["std_error"]]
    } else {
      return(out)
    }
    if (!is.numeric(se) || !is.null(dim(se))) return(out)
    matched <- match(parameter, row.names(coefficients))
    values <- se[matched]
    ok <- !is.na(matched) & is.finite(values) & values >= 0
    out[ok] <- values[ok]
    out
  }, error = function(e) out)
}
