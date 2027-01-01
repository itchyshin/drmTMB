phase18_summarise_spatial_mu_slope_fit <- function(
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
  if (!is.list(truth) || is.data.frame(truth) || anyDuplicated(names(truth)) ||
      !identical(truth[["surface"]], "spatial_mu_slope")) {
    stop("`truth` must be a spatial mu slope truth object.", call. = FALSE)
  }

  mu_truth <- truth[["beta_mu"]]
  sigma <- truth[["sigma"]]
  sd_truth <- truth[["sd"]]
  valid_pair <- function(x, expected) {
    is.numeric(x) && is.null(dim(x)) && length(x) == 2L &&
      all(is.finite(x)) && setequal(names(x), expected)
  }
  if (!valid_pair(mu_truth, c("(Intercept)", "x")) ||
      !valid_pair(sd_truth, c("spatial(1 | site)", "spatial(0 + x | site)")) ||
      any(sd_truth <= 0) || !is.numeric(sigma) || !is.null(dim(sigma)) ||
      length(sigma) != 1L || !is.finite(sigma) || sigma <= 0) {
    stop("`truth` must be a spatial mu slope truth object.", call. = FALSE)
  }
  if (!is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop("`cell_id` must be one non-empty string or NA_character_.", call. = FALSE)
  }
  if (!is.numeric(replicate) || !is.null(dim(replicate)) ||
      length(replicate) != 1L || is.nan(replicate) ||
      (!is.na(replicate) && (!is.finite(replicate) || replicate < 1 ||
       replicate != trunc(replicate) || replicate > .Machine$integer.max))) {
    stop("`replicate` must be a positive whole number or NA_integer_.", call. = FALSE)
  }
  if (!is.numeric(elapsed) || !is.null(dim(elapsed)) || length(elapsed) != 1L ||
      is.nan(elapsed) || (!is.na(elapsed) && (!is.finite(elapsed) || elapsed < 0))) {
    stop("`elapsed` must be one non-negative finite number or NA_real_.", call. = FALSE)
  }
  if (is.null(warnings)) warnings <- character()
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop("`warnings` must be a character vector without missing values.", call. = FALSE)
  }

  if (missing(fit) || !is.list(fit) || is.data.frame(fit) ||
      inherits(fit, c("try-error", "error", "condition"))) {
    fit <- NULL
  }
  safe <- function(expr) {
    tryCatch(suppressWarnings(expr), error = function(e) NULL)
  }
  extract <- function(x, wanted) {
    out <- stats::setNames(rep(NA_real_, length(wanted)), wanted)
    if (!is.numeric(x) || !is.null(dim(x)) || is.null(names(x))) return(out)
    index <- match(wanted, names(x))
    ok <- !is.na(index) & !wanted %in% names(x)[duplicated(names(x))]
    out[ok] <- x[index[ok]]
    out[!is.finite(out)] <- NA_real_
    out
  }
  mu_est <- extract(safe(stats::coef(fit, dpar = "mu")), names(mu_truth))
  log_sigma <- safe(stats::coef(fit, dpar = "sigma"))
  sigma_est <- NA_real_
  if (is.numeric(log_sigma) && is.null(dim(log_sigma)) &&
      length(log_sigma) >= 1L && is.finite(log_sigma[[1L]])) {
    sigma_est <- exp(unname(log_sigma[[1L]]))
    if (!is.finite(sigma_est)) sigma_est <- NA_real_
  }
  sd_est <- extract(safe(fit[["sdpars"]][["mu"]]), names(sd_truth))

  estimate <- c(mu_est, sigma = sigma_est, sd_est)
  truth_value <- c(mu_truth, sigma = sigma, sd_truth)
  parameter <- c(
    paste0("mu:", names(mu_truth)),
    "sigma",
    paste0("sd:mu:", names(sd_truth))
  )
  names(estimate) <- parameter
  names(truth_value) <- parameter
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  convergence <- safe(fit[["opt"]][["convergence"]])
  converged <- is.numeric(convergence) && is.null(dim(convergence)) &&
    length(convergence) == 1L && is.finite(convergence) && convergence == 0
  pdHess <- isTRUE(safe(fit[["sdr"]][["pdHess"]]))
  nobs <- tryCatch(
    suppressWarnings(stats::nobs(fit)),
    error = function(e) NA_integer_
  )
  if (!is.numeric(nobs) || !is.null(dim(nobs)) || length(nobs) != 1L ||
      !is.finite(nobs) || nobs < 0 || nobs != trunc(nobs)) {
    nobs <- NA_integer_
  }

  data.frame(
    surface = "spatial_mu_slope",
    cell_id = cell_id,
    replicate = replicate,
    parameter = parameter,
    parameter_class = c(
      rep("fixed_mu", length(mu_est)),
      "residual_sigma",
      rep("spatial_sd", length(sd_est))
    ),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(phase18_spatial_mu_slope_std_error(fit, parameter)),
    error = unname(error),
    converged = converged,
    pdHess = pdHess,
    nobs = nobs,
    elapsed = elapsed,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    stringsAsFactors = FALSE
  )
}

phase18_spatial_mu_slope_std_error <- function(fit, parameter) {
  if (!is.character(parameter) || !is.null(dim(parameter)) ||
      anyNA(parameter) || any(!nzchar(trimws(parameter)))) {
    stop("`parameter` must be a character vector of non-empty names.", call. = FALSE)
  }
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  if (missing(fit) || !is.list(fit) || is.data.frame(fit) ||
      inherits(fit, c("try-error", "error", "condition"))) return(out)
  tryCatch(suppressWarnings({
    coefficients <- summary(fit)[["coefficients"]]
    if (is.null(coefficients) || !"std_error" %in% names(coefficients) ||
        is.null(row.names(coefficients))) return(out)
    se <- coefficients[["std_error"]]
    if (!is.numeric(se) || !is.null(dim(se)) ||
        length(se) != length(row.names(coefficients))) return(out)
    matched <- match(parameter, row.names(coefficients))
    ok <- !is.na(matched)
    out[ok] <- se[matched[ok]]
    out[!is.finite(out)] <- NA_real_
    out
  }), error = function(e) out)
}
