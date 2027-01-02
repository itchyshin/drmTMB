phase18_summarise_biv_gaussian_mu_sigma_slope_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  invalid_truth <- function() {
    stop("`truth` must be a bivariate Gaussian mu/sigma slope truth object.", call. = FALSE)
  }
  if (missing(truth)) invalid_truth()
  if (is.data.frame(truth)) truth <- attr(truth, "truth", exact = TRUE)
  if (!is.list(truth) || is.data.frame(truth) || anyDuplicated(names(truth)) ||
      !identical(truth[["surface"]], "biv_gaussian_mu_sigma_slope")) invalid_truth()
  fields <- list(
    beta_mu1 = c("(Intercept)", "x"), beta_mu2 = c("(Intercept)", "x"),
    beta_sigma1 = c("(Intercept)", "x"), beta_sigma2 = c("(Intercept)", "x"),
    sd_mu = "mu1:(0 + x | p | id)", sd_sigma = "sigma1:(0 + x | p | id)",
    cor_mu_sigma = "cor(mu1:x,sigma1:x | p | id)", residual_rho = "rho12"
  )
  for (key in names(fields)) {
    value <- truth[[key]]
    if (!is.numeric(value) || !is.null(dim(value)) ||
        !identical(names(value), fields[[key]]) || any(!is.finite(value))) {
      invalid_truth()
    }
    if (key %in% c("sd_mu", "sd_sigma") && any(value <= 0)) invalid_truth()
    if (key %in% c("cor_mu_sigma", "residual_rho") && abs(value) >= 1) invalid_truth()
  }
  whole <- function(x) {
    is.numeric(x) && is.null(dim(x)) && length(x) == 1L && is.finite(x) &&
      x > 0 && abs(x) <= .Machine$integer.max && x == trunc(x)
  }
  for (key in c("n_id", "n_each")) {
    if (key %in% names(truth) && !whole(truth[[key]])) invalid_truth()
  }
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop("`cell_id` must be a non-empty character scalar or NA_character_.", call. = FALSE)
  }
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_) &&
      !whole(replicate)) {
    stop("`replicate` must be a positive whole number or NA_integer_.", call. = FALSE)
  }
  if (!is.numeric(elapsed) || !is.null(dim(elapsed)) || length(elapsed) != 1L ||
      is.nan(elapsed) || (!is.na(elapsed) && (!is.finite(elapsed) || elapsed < 0))) {
    stop("`elapsed` must be a non-negative finite numeric scalar or NA_real_.", call. = FALSE)
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop("`warnings` must be a character vector without missing values.", call. = FALSE)
  }
  if (missing(fit) || !is.list(fit) || is.data.frame(fit) ||
      inherits(fit, c("try-error", "condition"))) fit <- NULL
  safe <- function(expr) tryCatch(suppressWarnings(expr), error = function(e) NULL)
  extract <- function(expr, keys = NULL) {
    value <- safe(expr)
    size <- if (is.null(keys)) 1L else length(keys)
    if (!is.numeric(value) || !is.null(dim(value)) || !length(value)) {
      return(rep(NA_real_, size))
    }
    value <- if (is.null(keys)) value[[1L]] else value[match(keys, names(value))]
    value[!is.finite(value)] <- NA_real_
    unname(value)
  }
  parameter <- c(
    paste0("mu1:", fields[["beta_mu1"]]), paste0("mu2:", fields[["beta_mu2"]]),
    paste0("sigma1:", fields[["beta_sigma1"]]),
    paste0("sigma2:", fields[["beta_sigma2"]]),
    paste0("sd:mu:", fields[["sd_mu"]]), paste0("sd:sigma:", fields[["sd_sigma"]]),
    paste0("cor:mu_sigma:", fields[["cor_mu_sigma"]]), "rho12"
  )
  truth_value <- unlist(truth[names(fields)], use.names = FALSE)
  estimate <- rep(NA_real_, length(parameter))
  if (!is.null(fit)) {
    estimate <- c(
      extract(stats::coef(fit, dpar = "mu1"), fields[["beta_mu1"]]),
      extract(stats::coef(fit, dpar = "mu2"), fields[["beta_mu2"]]),
      extract(stats::coef(fit, dpar = "sigma1"), fields[["beta_sigma1"]]),
      extract(stats::coef(fit, dpar = "sigma2"), fields[["beta_sigma2"]]),
      extract(fit[["sdpars"]][["mu"]], fields[["sd_mu"]]),
      extract(fit[["sdpars"]][["sigma"]], fields[["sd_sigma"]]),
      extract(fit[["corpars"]][["mu_sigma"]], fields[["cor_mu_sigma"]]),
      extract(rho12(fit))
    )
    estimate[!is.finite(estimate)] <- NA_real_
  }
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  convergence <- safe(fit[["opt"]][["convergence"]])
  converged <- is.numeric(convergence) && is.null(dim(convergence)) &&
    length(convergence) == 1L && isTRUE(convergence == 0)
  pd <- safe(fit[["sdr"]][["pdHess"]])
  n <- tryCatch(suppressWarnings(stats::nobs(fit)), error = function(e) NULL)
  if (!is.numeric(n) || !is.null(dim(n)) || length(n) != 1L || !is.finite(n) ||
      n < 0 || n > .Machine$integer.max || n != trunc(n)) n <- NA_integer_
  data.frame(
    surface = "biv_gaussian_mu_sigma_slope",
    cell_id = cell_id,
    replicate = replicate,
    parameter = parameter,
    parameter_class = c(
      rep("fixed_mu1", 2L), rep("fixed_mu2", 2L), rep("fixed_sigma1", 2L),
      rep("fixed_sigma2", 2L), rep("random_sd", 2L),
      "derived_random_correlation", "residual_rho12"
    ),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(phase18_biv_gaussian_mu_sigma_slope_std_error(fit, parameter)),
    error = unname(error),
    converged = converged,
    pdHess = is.null(dim(pd)) && isTRUE(pd),
    nobs = n,
    elapsed = elapsed,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    stringsAsFactors = FALSE
  )
}

phase18_biv_gaussian_mu_sigma_slope_std_error <- function(fit, parameter) {
  if (missing(parameter) || !is.character(parameter) || !is.null(dim(parameter)) ||
      anyNA(parameter) || any(!nzchar(trimws(parameter)))) {
    stop("`parameter` must be a character vector of non-empty names.", call. = FALSE)
  }
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  if (missing(fit) || !is.list(fit) || is.data.frame(fit) ||
      inherits(fit, c("try-error", "condition"))) return(out)
  tryCatch(suppressWarnings({
    coefficients <- summary(fit)[["coefficients"]]
    if (!is.list(coefficients) || !"std_error" %in% names(coefficients) ||
        is.null(row.names(coefficients))) return(out)
    se <- coefficients[["std_error"]]
    if (!is.numeric(se) || !is.null(dim(se)) ||
        length(se) != length(row.names(coefficients))) return(out)
    matched <- match(parameter, row.names(coefficients))
    ok <- !is.na(matched) & is.finite(se[matched]) & se[matched] >= 0
    out[ok] <- se[matched[ok]]
    out
  }), error = function(e) out)
}
