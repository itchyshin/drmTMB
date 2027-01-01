phase18_gls_fit_object <- function(fit) {
  if (!is.list(fit) || is.data.frame(fit) || !length(fit) || !is.null(dim(fit))) {
    stop("`fit` must be a non-empty Gaussian location-scale fit object.",
         call. = FALSE)
  }
  invisible(fit)
}

phase18_gls_fit_number <- function(x, name, whole = FALSE, minimum = -Inf,
                                   allow_na = FALSE) {
  ok <- is.numeric(x) && !is.object(x) && is.null(dim(x)) && length(x) == 1L
  if (ok && allow_na && is.na(x) && !is.nan(x)) return(invisible(x))
  if (ok) ok <- is.finite(x) && x >= minimum
  if (ok && whole) ok <- x == trunc(x) && x <= .Machine$integer.max
  if (!ok) {
    stop("`", name, "` must be one finite ",
         if (whole) "whole number within the integer range" else "number",
         if (is.finite(minimum)) paste0(" at least ", minimum) else "",
         if (allow_na) " or a numeric NA" else "", ".", call. = FALSE)
  }
  invisible(x)
}

phase18_gls_truth_pair <- function(x, expected, name) {
  if (!is.numeric(x) || is.object(x) || !is.null(dim(x)) || length(x) != 2L ||
      any(!is.finite(x)) || is.null(names(x)) || anyNA(names(x)) ||
      anyDuplicated(names(x)) || !setequal(names(x), expected)) {
    stop("`truth$", name, "` must be a finite named numeric pair: ",
         paste(expected, collapse = ", "), ".", call. = FALSE)
  }
  x
}

phase18_gls_estimates <- function(fit, dpar, expected) {
  if (!is.character(dpar) || !is.null(dim(dpar)) || length(dpar) != 1L ||
      is.na(dpar) || !dpar %in% c("mu", "sigma")) {
    stop("`dpar` must be `mu` or `sigma`.", call. = FALSE)
  }
  if (!is.character(expected) || !is.null(dim(expected)) || !length(expected) ||
      anyNA(expected) || any(!nzchar(trimws(expected))) || anyDuplicated(expected)) {
    stop("`expected` must contain distinct non-empty coefficient names.",
         call. = FALSE)
  }
  value <- tryCatch(
    stats::coef(fit, dpar = dpar),
    error = function(e) {
      stop("Cannot extract `", dpar, "` coefficients from `fit`: ",
           conditionMessage(e), call. = FALSE)
    }
  )
  if (!is.numeric(value) || is.object(value) || !is.null(dim(value)) ||
      !length(value) || is.null(names(value)) || anyNA(names(value)) ||
      any(!nzchar(trimws(names(value)))) || anyDuplicated(names(value))) {
    stop("`fit` must provide a named numeric vector of `", dpar,
         "` coefficients.", call. = FALSE)
  }
  # Preserve the requested parameter names even when a coefficient was dropped.
  out <- value[match(expected, names(value))]
  names(out) <- expected
  out[!is.finite(out)] <- NA_real_
  out
}

phase18_summarise_gaussian_ls_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  if (is.data.frame(truth)) truth <- attr(truth, "truth", exact = TRUE)
  required <- c("surface", "beta_mu", "beta_sigma")
  recognised <- c(required, "n", "collinearity")
  if (!is.list(truth) || is.data.frame(truth) || !is.null(dim(truth)) ||
      !all(required %in% names(truth)) ||
      anyDuplicated(names(truth)[names(truth) %in% recognised]) ||
      !identical(truth[["surface"]], "gaussian_ls")) {
    stop("`truth` must be a Gaussian location-scale truth object.", call. = FALSE)
  }
  mu_truth <- phase18_gls_truth_pair(truth[["beta_mu"]], c("(Intercept)", "x"),
                                    "beta_mu")
  sigma_truth <- phase18_gls_truth_pair(truth[["beta_sigma"]], c("(Intercept)", "z"),
                                       "beta_sigma")
  if ("n" %in% names(truth)) {
    phase18_gls_fit_number(truth[["n"]], "truth$n", whole = TRUE, minimum = 1)
  }
  if ("collinearity" %in% names(truth)) {
    phase18_gls_fit_number(truth[["collinearity"]], "truth$collinearity")
    if (abs(truth[["collinearity"]]) > 1) {
      stop("`truth$collinearity` must be in [-1, 1].", call. = FALSE)
    }
  }
  phase18_gls_fit_object(fit)
  if (!is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop("`cell_id` must be one non-empty character string or NA_character_.",
         call. = FALSE)
  }
  phase18_gls_fit_number(replicate, "replicate", whole = TRUE, minimum = 1,
                         allow_na = TRUE)
  phase18_gls_fit_number(elapsed, "elapsed", minimum = 0, allow_na = TRUE)
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop("`warnings` must be a character vector without missing values.",
         call. = FALSE)
  }
  mu_est <- phase18_gls_estimates(fit, "mu", names(mu_truth))
  sigma_est <- phase18_gls_estimates(fit, "sigma", names(sigma_truth))
  estimate <- c(mu_est, sigma_est)
  truth_value <- c(mu_truth, sigma_truth)
  names(estimate) <- c(
    paste0("mu:", names(mu_est)),
    paste0("sigma:", names(sigma_est))
  )
  names(truth_value) <- names(estimate)
  # Reject invalid observation counts before invoking potentially expensive
  # summary methods on malformed or empty fits.
  observations <- tryCatch(
    stats::nobs(fit),
    error = function(e) {
      stop("Cannot extract `nobs` from `fit`: ", conditionMessage(e),
           call. = FALSE)
    }
  )
  phase18_gls_fit_number(observations, "nobs", whole = TRUE, minimum = 1)
  std_error <- phase18_gaussian_ls_fixed_effect_se(fit, names(estimate))
  opt <- fit[["opt"]]
  sdr <- fit[["sdr"]]
  convergence <- if (is.list(opt) && is.null(dim(opt))) {
    opt[["convergence"]]
  } else NULL
  hessian <- if (is.list(sdr) && is.null(dim(sdr))) {
    sdr[["pdHess"]]
  } else NULL
  converged <- is.numeric(convergence) && !is.object(convergence) &&
    is.null(dim(convergence)) && length(convergence) == 1L &&
    is.finite(convergence) && isTRUE(convergence == 0)
  pd_hess <- is.logical(hessian) && !is.object(hessian) &&
    is.null(dim(hessian)) && isTRUE(hessian)
  error <- as.numeric(estimate) - as.numeric(truth_value)
  error[!is.finite(error)] <- NA_real_
  data.frame(
    surface = "gaussian_ls",
    cell_id = cell_id,
    replicate = replicate,
    parameter = names(estimate),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(std_error),
    error = unname(error),
    converged = converged,
    pdHess = pd_hess,
    nobs = observations,
    elapsed = elapsed,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    stringsAsFactors = FALSE
  )
}

phase18_gaussian_ls_fixed_effect_se <- function(fit, parameter) {
  phase18_gls_fit_object(fit)
  if (!is.character(parameter) || !is.null(dim(parameter)) || !length(parameter) ||
      anyNA(parameter) || any(!nzchar(trimws(parameter))) ||
      anyDuplicated(parameter)) {
    stop("`parameter` must contain distinct non-empty character names.",
         call. = FALSE)
  }
  out <- rep(NA_real_, length(parameter))
  names(out) <- parameter
  coefficients <- tryCatch(
    summary(fit)[["coefficients"]],
    error = function(e) NULL
  )
  # Failed Hessian/summary calculations are a normal simulation outcome.
  # Keep the fixed output shape and report unavailable SEs as numeric NA.
  if (is.null(coefficients) || !is.data.frame(coefficients) ||
      !nrow(coefficients) || !"std_error" %in% names(coefficients)) {
    return(out)
  }
  if (sum(names(coefficients) == "std_error", na.rm = TRUE) != 1L) {
    stop("The coefficient table has an ambiguous `std_error` column.",
         call. = FALSE)
  }
  labels <- row.names(coefficients)
  if (is.null(labels) || anyNA(labels) || anyDuplicated(labels)) return(out)
  se <- coefficients[["std_error"]]
  if (!is.numeric(se) || is.object(se) || !is.null(dim(se)) ||
      length(se) != nrow(coefficients)) {
    stop("The coefficient `std_error` column must be a numeric vector.",
         call. = FALSE)
  }
  matched <- match(parameter, labels)
  ok <- !is.na(matched)
  out[ok] <- se[matched[ok]]
  out[!is.finite(out) | out < 0] <- NA_real_
  out
}
