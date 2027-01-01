phase18_biv_gaussian_q4_location_validate_truth <- function(truth) {
  if (is.data.frame(truth)) {
    truth <- attr(truth, 'truth', exact = TRUE)
  }
  if (!is.list(truth) || is.data.frame(truth) || is.null(names(truth)) ||
      anyNA(names(truth)) || anyDuplicated(names(truth)) ||
      !identical(truth[['surface']], 'biv_gaussian_q4_location')) {
    stop('`truth` must be a bivariate Gaussian q4 location truth object.', call. = FALSE)
  }
  fixed <- c('(Intercept)', 'x')
  required <- list(
    beta_mu1 = fixed, beta_mu2 = fixed, sigma = c('sigma1', 'sigma2'),
    sd_mu = c(
      'mu1:(1 + x | p | id):(Intercept)', 'mu1:(1 + x | p | id):x',
      'mu2:(1 + x | p | id):(Intercept)', 'mu2:(1 + x | p | id):x'
    ),
    cor_mu = c(
      'cor(mu1:(Intercept),mu1:x | p | id)',
      'cor(mu1:(Intercept),mu2:(Intercept) | p | id)',
      'cor(mu1:(Intercept),mu2:x | p | id)',
      'cor(mu1:x,mu2:(Intercept) | p | id)',
      'cor(mu1:x,mu2:x | p | id)',
      'cor(mu2:(Intercept),mu2:x | p | id)'
    ),
    residual_rho = 'rho12'
  )
  for (name in names(required)) {
    x <- truth[[name]]
    expected <- required[[name]]
    if (!is.numeric(x) || !is.null(dim(x)) || length(x) != length(expected) ||
        any(!is.finite(x)) || is.null(names(x)) || anyNA(names(x)) ||
        anyDuplicated(names(x)) || !setequal(names(x), expected)) {
      stop('`truth$', name, '` must be a finite numeric vector named with ',
           paste(expected, collapse = ', '), '.', call. = FALSE)
    }
  }
  truth$sigma <- truth$sigma[required$sigma]
  truth
}

phase18_biv_gaussian_q4_location_metadata <- function(cell_id, replicate, elapsed, warnings) {
  if (length(cell_id) != 1L || !is.null(dim(cell_id)) ||
      !(is.character(cell_id) || identical(cell_id, NA))) {
    stop('`cell_id` must be a single character value or NA.', call. = FALSE)
  }
  if (length(replicate) != 1L || !is.null(dim(replicate)) ||
      !(is.numeric(replicate) || identical(replicate, NA)) ||
      is.nan(replicate) || (!is.na(replicate) &&
      (!is.finite(replicate) || replicate != trunc(replicate) ||
       abs(replicate) > .Machine$integer.max))) {
    stop('`replicate` must be a single integer-like value or NA.', call. = FALSE)
  }
  if (length(elapsed) != 1L || !is.null(dim(elapsed)) ||
      !(is.numeric(elapsed) || identical(elapsed, NA))) {
    stop('`elapsed` must be a single numeric value or NA.', call. = FALSE)
  }
  if (!is.null(warnings) && (!is.character(warnings) || !is.null(dim(warnings)))) {
    stop('`warnings` must be a character vector or NULL.', call. = FALSE)
  }
  list(
    cell_id = if (is.na(cell_id)) NA_character_ else unname(cell_id),
    replicate = if (is.na(replicate)) NA_integer_ else unname(replicate),
    elapsed = if (is.finite(elapsed)) unname(elapsed) else NA_real_,
    warnings = if (is.null(warnings)) character() else warnings
  )
}

phase18_summarise_biv_gaussian_q4_location_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  truth <- phase18_biv_gaussian_q4_location_validate_truth(truth)
  meta <- phase18_biv_gaussian_q4_location_metadata(cell_id, replicate, elapsed, warnings)
  blocks <- truth[c('beta_mu1', 'beta_mu2', 'sigma', 'sd_mu', 'cor_mu', 'residual_rho')]
  truth_value <- unname(do.call(c, unname(blocks)))
  parameter <- c(
    paste0('mu1:', names(truth$beta_mu1)), paste0('mu2:', names(truth$beta_mu2)),
    names(truth$sigma), paste0('sd:mu:', names(truth$sd_mu)),
    paste0('cor:re_cov:', names(truth$cor_mu)), 'rho12'
  )
  parameter_class <- rep(
    c('fixed_mu1', 'fixed_mu2', 'residual_sigma', 'random_sd',
      'derived_random_correlation', 'residual_rho12'), lengths(blocks)
  )
  missing_values <- rep(NA_real_, length(parameter))
  failed <- list(estimate = missing_values, se = missing_values,
                 converged = FALSE, pdHess = FALSE, nobs = NA_real_)
  extract <- function() {
    if (is.null(fit) || inherits(fit, 'try-error') || !inherits(fit, 'drmTMB') ||
        !is.list(fit)) return(failed)
    take <- function(x, expected) {
      if (!is.numeric(x) || !is.null(dim(x)) || is.null(names(x)) ||
          anyNA(names(x)) || anyDuplicated(names(x)) || !all(expected %in% names(x))) {
        stop('Incomplete fitted parameter block.', call. = FALSE)
      }
      unname(x[expected])
    }
    sigma_est <- function(dpar) {
      x <- stats::coef(fit, dpar = dpar)
      if (!is.numeric(x) || !is.null(dim(x)) || !length(x)) {
        stop('Missing fitted scale coefficient.', call. = FALSE)
      }
      value <- unname(x[[1L]])
      if (!is.finite(value)) return(NA_real_)
      exp(value)
    }
    rho <- rho12(fit)[[1L]]
    if (!is.numeric(rho) || length(rho) != 1L || !is.null(dim(rho))) return(failed)
    estimate <- c(
      take(stats::coef(fit, dpar = 'mu1'), names(truth$beta_mu1)),
      take(stats::coef(fit, dpar = 'mu2'), names(truth$beta_mu2)),
      sigma_est('sigma1'), sigma_est('sigma2'),
      take(fit[['sdpars']][['mu']], names(truth$sd_mu)),
      take(fit[['corpars']][['re_cov']], names(truth$cor_mu)),
      unname(rho)
    )
    if (length(estimate) != length(parameter)) return(failed)
    estimate[!is.finite(estimate)] <- NA_real_
    observations <- stats::nobs(fit)
    if (!is.numeric(observations) || length(observations) != 1L ||
        !is.null(dim(observations)) || !is.finite(observations) ||
        observations < 0 || observations != trunc(observations)) return(failed)
    convergence <- fit[['opt']][['convergence']]
    if (!is.numeric(convergence) || length(convergence) != 1L ||
        !is.null(dim(convergence)) || !is.finite(convergence)) return(failed)
    hessian <- tryCatch({
      pd <- fit[['sdr']][['pdHess']]
      is.null(dim(pd)) && isTRUE(pd)
    }, error = function(e) FALSE)
    se <- phase18_biv_gaussian_q4_location_std_error(fit, parameter)
    list(estimate = unname(estimate), se = unname(se),
         converged = isTRUE(convergence == 0), pdHess = hessian,
         nobs = unname(observations))
  }
  result <- tryCatch(extract(), error = function(e) failed)
  error <- result$estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  data.frame(
    surface = 'biv_gaussian_q4_location',
    cell_id = meta$cell_id, replicate = meta$replicate,
    parameter = parameter, parameter_class = parameter_class,
    truth = truth_value, estimate = result$estimate, std.error = result$se,
    error = error, converged = result$converged, pdHess = result$pdHess,
    nobs = result$nobs, elapsed = meta$elapsed,
    warning_count = length(meta$warnings),
    warnings = paste(meta$warnings, collapse = ' | '),
    stringsAsFactors = FALSE
  )
}

phase18_biv_gaussian_q4_location_std_error <- function(fit, parameter) {
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  tryCatch({
    coefficients <- summary(fit)$coefficients
    if (is.null(coefficients) || !'std_error' %in% names(coefficients) ||
        is.null(row.names(coefficients))) return(out)
    values <- coefficients[['std_error']]
    if (!is.numeric(values) || !is.null(dim(values)) ||
        length(values) != length(row.names(coefficients))) return(out)
    matched <- match(parameter, row.names(coefficients))
    ok <- !is.na(matched)
    out[ok] <- values[matched[ok]]
    out[!is.finite(out)] <- NA_real_
    out
  }, error = function(e) stats::setNames(rep(NA_real_, length(parameter)), parameter))
}
