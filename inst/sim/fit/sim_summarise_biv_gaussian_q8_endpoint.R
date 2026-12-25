phase18_q8_summary_truth <- function(truth) {
  if (is.data.frame(truth)) truth <- attr(truth, 'truth', exact = TRUE)
  if (!is.list(truth) || is.data.frame(truth) || anyDuplicated(names(truth)) ||
      !identical(truth[['surface']], 'biv_gaussian_q8_endpoint')) {
    stop('`truth` must be a bivariate Gaussian q8 endpoint truth object.', call. = FALSE)
  }
  fixed <- c('(Intercept)', 'x')
  dpar <- rep(c('mu1', 'mu2', 'sigma1', 'sigma2'), each = 2L)
  term <- rep(fixed, 4L)
  members <- paste0(dpar, ':', term)
  sd_names <- paste0(dpar, ':(1 + x | p | id):', term)
  pairs <- which(lower.tri(matrix(0, 8L, 8L)), arr.ind = TRUE)
  expected <- list(
    beta_mu1 = fixed, beta_mu2 = fixed, beta_sigma1 = fixed, beta_sigma2 = fixed,
    sd_mu = sd_names[1:4], sd_sigma = sd_names[5:8],
    cor_re_cov = paste0('cor(', members[pairs[, 2L]], ',', members[pairs[, 1L]], ' | p | id)'),
    residual_rho = 'rho12'
  )
  for (field in names(expected)) {
    x <- truth[[field]]
    keys <- expected[[field]]
    if (!is.numeric(x) || !is.null(dim(x)) || length(x) != length(keys) ||
        any(!is.finite(x)) || is.null(names(x)) || anyNA(names(x)) ||
        anyDuplicated(names(x)) || !setequal(names(x), keys)) {
      stop('`truth$', field, '` must be a named finite numeric vector with the required parameter names.', call. = FALSE)
    }
    truth[[field]] <- x[keys]
  }
  truth
}

phase18_q8_summary_metadata <- function(cell_id, replicate, elapsed, warnings) {
  if (length(cell_id) != 1L || !is.null(dim(cell_id)) ||
      !(is.character(cell_id) || identical(cell_id, NA))) {
    stop('`cell_id` must be a single character value or NA.', call. = FALSE)
  }
  if (length(replicate) != 1L || !is.null(dim(replicate)) ||
      !(identical(replicate, NA) || (is.numeric(replicate) && !is.nan(replicate) &&
        (is.na(replicate) || (is.finite(replicate) && replicate == trunc(replicate) &&
          abs(replicate) <= .Machine$integer.max))))) {
    stop('`replicate` must be a single integer-like value or NA.', call. = FALSE)
  }
  if (length(elapsed) != 1L || !is.null(dim(elapsed)) ||
      !(is.numeric(elapsed) || identical(elapsed, NA))) {
    stop('`elapsed` must be a single numeric value or NA.', call. = FALSE)
  }
  if (!is.null(warnings) && (!is.character(warnings) || !is.null(dim(warnings)))) {
    stop('`warnings` must be a character vector or NULL.', call. = FALSE)
  }
  list(cell_id = as.character(cell_id), replicate = as.integer(replicate),
       elapsed = if (is.finite(elapsed)) as.numeric(elapsed) else NA_real_,
       warnings = if (is.null(warnings)) character() else warnings)
}

phase18_q8_extract_named <- function(x, keys) {
  if (!is.numeric(x) || !is.null(dim(x)) || is.null(names(x)) ||
      anyNA(names(x)) || anyDuplicated(names(x)) || !all(keys %in% names(x))) {
    stop('Incomplete fitted parameter vector.', call. = FALSE)
  }
  x <- as.numeric(x[keys])
  x[!is.finite(x)] <- NA_real_
  x
}

phase18_q8_extract_first <- function(x) {
  if (!is.numeric(x) || !length(x)) stop('Missing fitted scalar.', call. = FALSE)
  x <- as.numeric(x[[1L]])
  if (is.finite(x)) x else NA_real_
}

phase18_summarise_biv_gaussian_q8_endpoint_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  if (missing(truth)) stop('`truth` is required.', call. = FALSE)
  truth <- phase18_q8_summary_truth(truth)
  meta <- phase18_q8_summary_metadata(cell_id, replicate, elapsed, warnings)
  parameter <- c(
    paste0('mu1:', names(truth$beta_mu1)), paste0('mu2:', names(truth$beta_mu2)),
    paste0('sigma1:', names(truth$beta_sigma1)), paste0('sigma2:', names(truth$beta_sigma2)),
    paste0('sd:mu:', names(truth$sd_mu)), paste0('sd:sigma:', names(truth$sd_sigma)),
    paste0('cor:re_cov:', names(truth$cor_re_cov)), 'rho12'
  )
  parameter_class <- c(
    rep('fixed_mu1', 2L), rep('fixed_mu2', 2L), rep('fixed_sigma1', 2L),
    rep('fixed_sigma2', 2L), rep('random_sd', 8L),
    rep('derived_random_correlation', 28L), 'residual_rho12'
  )
  truth_value <- unname(c(truth$beta_mu1, truth$beta_mu2, truth$beta_sigma1,
                          truth$beta_sigma2, truth$sd_mu, truth$sd_sigma,
                          truth$cor_re_cov, truth$residual_rho))
  empty <- rep(NA_real_, length(parameter))
  result <- list(estimate = empty, se = empty, converged = FALSE,
                 pdHess = FALSE, nobs = NA_integer_)
  if (!missing(fit) && !is.null(fit) && !inherits(fit, 'try-error') &&
      inherits(fit, 'drmTMB') && is.list(fit)) {
    extracted <- tryCatch({
      convergence <- fit[['opt']][['convergence']]
      if (!is.numeric(convergence) || length(convergence) != 1L ||
          !is.null(dim(convergence)) || !is.finite(convergence)) {
        stop('Missing optimizer status.', call. = FALSE)
      }
      estimate <- c(
        phase18_q8_extract_named(stats::coef(fit, dpar = 'mu1'), names(truth$beta_mu1)),
        phase18_q8_extract_named(stats::coef(fit, dpar = 'mu2'), names(truth$beta_mu2)),
        phase18_q8_extract_named(stats::coef(fit, dpar = 'sigma1'), names(truth$beta_sigma1)),
        phase18_q8_extract_named(stats::coef(fit, dpar = 'sigma2'), names(truth$beta_sigma2)),
        phase18_q8_extract_named(fit[['sdpars']][['mu']], names(truth$sd_mu)),
        phase18_q8_extract_named(fit[['sdpars']][['sigma']], names(truth$sd_sigma)),
        phase18_q8_extract_named(fit[['corpars']][['re_cov']], names(truth$cor_re_cov)),
        phase18_q8_extract_first(rho12(fit))
      )
      estimate[!is.finite(estimate)] <- NA_real_
      n <- stats::nobs(fit)
      if (!is.numeric(n) || length(n) != 1L || !is.null(dim(n)) ||
          !is.finite(n) || n < 0 || n != trunc(n)) {
        stop('Invalid observation count.', call. = FALSE)
      }
      hessian <- tryCatch({
        status <- fit[['sdr']][['pdHess']]
        is.null(dim(status)) && isTRUE(status)
      }, error = function(e) FALSE)
      se <- unname(phase18_biv_gaussian_q8_endpoint_std_error(fit, parameter))
      se[!is.finite(estimate)] <- NA_real_
      list(estimate = estimate, se = se, converged = isTRUE(convergence == 0),
           pdHess = hessian, nobs = unname(n))
    }, error = function(e) NULL)
    if (!is.null(extracted)) result <- extracted
  }
  error <- result$estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  data.frame(
    surface = 'biv_gaussian_q8_endpoint', cell_id = meta$cell_id,
    replicate = meta$replicate, parameter = parameter, parameter_class = parameter_class,
    truth = truth_value, estimate = result$estimate, std.error = result$se,
    error = error, converged = result$converged, pdHess = result$pdHess,
    nobs = result$nobs, elapsed = meta$elapsed, warning_count = length(meta$warnings),
    warnings = paste(meta$warnings, collapse = ' | '), stringsAsFactors = FALSE
  )
}

phase18_biv_gaussian_q8_endpoint_std_error <- function(fit, parameter) {
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  if (is.null(fit) || inherits(fit, 'try-error') || !inherits(fit, 'drmTMB')) return(out)
  tryCatch({
    coefficients <- summary(fit)[['coefficients']]
    if (is.null(coefficients) || !'std_error' %in% names(coefficients)) return(out)
    rows <- row.names(coefficients)
    se <- coefficients[['std_error']]
    if (is.null(rows) || anyDuplicated(rows) || !is.numeric(se) ||
        !is.null(dim(se)) || length(se) != length(rows)) return(out)
    matched <- match(parameter, rows)
    ok <- !is.na(matched)
    out[ok] <- se[matched[ok]]
    out[!is.finite(out)] <- NA_real_
    out
  }, error = function(e) stats::setNames(rep(NA_real_, length(parameter)), parameter))
}
