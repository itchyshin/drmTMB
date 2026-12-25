phase18_animal_mu_slope_fit_values <- function(x, index) {
  out <- rep(NA_real_, length(index))
  if (!is.numeric(x) || !is.null(dim(x))) return(out)
  values <- unname(x[index])
  ok <- is.finite(values)
  out[ok] <- values[ok]
  out
}

phase18_summarise_animal_mu_slope_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  if (is.data.frame(truth)) truth <- attr(truth, 'truth', exact = TRUE)
  if (!is.list(truth) || !identical(truth[['surface']], 'animal_mu_slope') ||
      anyDuplicated(names(truth))) {
    stop('`truth` must be an animal mu slope truth object.', call. = FALSE)
  }
  mu_truth <- truth[['beta_mu']]
  sd_truth <- truth[['sd']]
  sigma <- truth[['sigma']]
  valid_pair <- function(x) {
    is.numeric(x) && is.null(dim(x)) && length(x) == 2L && all(is.finite(x)) &&
      !is.null(names(x)) && !anyNA(names(x)) && all(nzchar(trimws(names(x)))) &&
      !anyDuplicated(names(x))
  }
  if (!valid_pair(mu_truth) || !valid_pair(sd_truth) || any(sd_truth <= 0) ||
      !is.numeric(sigma) || !is.null(dim(sigma)) || length(sigma) != 1L ||
      !is.finite(sigma) || sigma <= 0) {
    stop('`truth` requires finite named beta_mu and positive sd pairs and a positive sigma.', call. = FALSE)
  }
  if (!is.character(cell_id) || length(cell_id) != 1L || !is.null(dim(cell_id)) ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be a non-empty character scalar or NA_character_.', call. = FALSE)
  }
  if (!is.numeric(replicate) || !is.null(dim(replicate)) || length(replicate) != 1L ||
      is.nan(replicate) || (!is.na(replicate) && (!is.finite(replicate) ||
      replicate < 1 || replicate != trunc(replicate) || replicate > .Machine$integer.max))) {
    stop('`replicate` must be a positive integer or NA_integer_.', call. = FALSE)
  }
  if (!is.numeric(elapsed) || length(elapsed) != 1L || !is.null(dim(elapsed)) ||
      is.nan(elapsed) || (!is.na(elapsed) && (!is.finite(elapsed) || elapsed < 0))) {
    stop('`elapsed` must be a non-negative finite scalar or NA_real_.', call. = FALSE)
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop('`warnings` must be a character vector without missing values.', call. = FALSE)
  }
  usable <- is.list(fit) && !is.data.frame(fit) &&
    !inherits(fit, c('try-error', 'error', 'condition')) &&
    !isTRUE(fit[['failed']]) && !identical(fit[['status']], 'failed')
  safe <- function(expr) {
    if (!usable) return(NULL)
    tryCatch(expr, error = function(e) NULL)
  }
  mu_est <- phase18_animal_mu_slope_fit_values(
    safe(stats::coef(fit, dpar = 'mu')), names(mu_truth))
  log_sigma <- phase18_animal_mu_slope_fit_values(
    safe(stats::coef(fit, dpar = 'sigma')), 1L)
  sigma_est <- exp(log_sigma)
  sd_est <- phase18_animal_mu_slope_fit_values(
    safe(fit[['sdpars']][['mu']]), names(sd_truth))
  parameter <- c(paste0('mu:', names(mu_truth)), 'sigma', paste0('sd:mu:', names(sd_truth)))
  estimate <- c(mu_est, sigma_est, sd_est)
  estimate[!is.finite(estimate)] <- NA_real_
  truth_value <- c(mu_truth, sigma = sigma, sd_truth)
  names(estimate) <- names(truth_value) <- parameter
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  se <- phase18_animal_mu_slope_std_error(if (usable) fit else NULL, parameter)
  convergence <- safe(fit[['opt']][['convergence']])
  pd <- safe(fit[['sdr']][['pdHess']])
  n <- safe(suppressWarnings(stats::nobs(fit)))
  if (!is.numeric(n) || length(n) != 1L || !is.null(dim(n)) || !is.finite(n) || n < 0) n <- NA_integer_
  data.frame(
    surface = 'animal_mu_slope', cell_id = cell_id, replicate = replicate,
    parameter = parameter,
    parameter_class = c(rep('fixed_mu', length(mu_est)), 'residual_sigma',
                        rep('animal_sd', length(sd_est))),
    truth = unname(truth_value), estimate = unname(estimate),
    std.error = unname(se), error = unname(error),
    converged = is.numeric(convergence) && isTRUE(convergence == 0),
    pdHess = isTRUE(pd), nobs = n, elapsed = elapsed,
    warning_count = length(warnings), warnings = paste(warnings, collapse = ' | '),
    stringsAsFactors = FALSE
  )
}

phase18_animal_mu_slope_std_error <- function(fit, parameter) {
  if (!is.character(parameter) || !is.null(dim(parameter)) || anyNA(parameter) ||
      any(!nzchar(trimws(parameter)))) {
    stop('`parameter` must be a vector of non-empty character names.', call. = FALSE)
  }
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  if (!is.list(fit) || inherits(fit, c('try-error', 'error', 'condition'))) return(out)
  coefficients <- tryCatch(summary(fit)[['coefficients']], error = function(e) NULL)
  if (!is.list(coefficients) || is.null(row.names(coefficients))) return(out)
  se <- coefficients[['std_error']]
  if (!is.numeric(se) || !is.null(dim(se))) return(out)
  values <- se[match(parameter, row.names(coefficients))]
  ok <- is.finite(values)
  out[ok] <- values[ok]
  out
}
