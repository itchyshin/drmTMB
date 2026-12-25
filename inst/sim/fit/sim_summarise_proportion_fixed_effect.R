phase18_prop_fe_fit_check <- function(fit) {
  if (!is.list(fit) || is.data.frame(fit) || !inherits(fit, 'drmTMB')) {
    stop('`fit` must be a drmTMB fit object.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_summarise_proportion_fe_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  if (missing(truth)) truth <- NULL
  if (is.data.frame(truth)) {
    if (!nrow(truth)) stop('`truth` data must have at least one row.', call. = FALSE)
    truth <- attr(truth, 'truth', exact = TRUE)
  }
  if (!is.list(truth) || is.data.frame(truth) || anyDuplicated(names(truth)) ||
      !identical(truth[['surface']], 'proportion_fixed_effect')) {
    stop('`truth` must be a proportion fixed-effect truth object.', call. = FALSE)
  }
  family <- phase18_proportion_fe_family(truth[['family']])
  for (dpar in c('mu', 'sigma')) {
    key <- paste0('beta_', dpar)
    term <- if (dpar == 'mu') 'x' else 'z'
    b <- truth[[key]]
    phase18_prop_fe_numeric(b, paste0('truth$', key))
    if (length(b) != 2L || !setequal(names(b), c('(Intercept)', term))) {
      stop('`truth$', key, '` must have named (Intercept) and ', term, ' coefficients.', call. = FALSE)
    }
  }
  if ('n' %in% names(truth)) phase18_prop_fe_count(truth[['n']], 'truth$n')
  if ('rho_xz' %in% names(truth)) {
    phase18_prop_fe_numeric(truth[['rho_xz']], 'truth$rho_xz', TRUE)
    assert_phase18_correlation(truth[['rho_xz']], 'truth$rho_xz')
  }
  if (family == 'beta_binomial' && any(c('trial_min', 'trial_max') %in% names(truth))) {
    phase18_assert_trial_range(truth[['trial_min']], truth[['trial_max']])
  }
  if (missing(fit)) stop('`fit` must be a drmTMB fit object.', call. = FALSE)
  phase18_prop_fe_fit_check(fit)
  phase18_prop_fe_metadata(cell_id, replicate)
  if (!identical(elapsed, NA_real_) && !identical(elapsed, NA_integer_)) {
    phase18_prop_fe_numeric(elapsed, 'elapsed', TRUE)
    if (elapsed < 0) stop('`elapsed` must be non-negative.', call. = FALSE)
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop('`warnings` must be a character vector without missing values.', call. = FALSE)
  }
  sdr <- fit[['sdr']]
  if (sum(names(fit) == 'opt', na.rm = TRUE) != 1L ||
      sum(names(fit) == 'sdr', na.rm = TRUE) > 1L ||
      !is.list(fit[['opt']]) ||
      (!is.null(sdr) && (!is.list(sdr) || is.data.frame(sdr)))) {
    stop('`fit` must contain valid opt and sdr metadata.', call. = FALSE)
  }
  opt <- fit[['opt']]
  convergence <- if (sum(names(opt) == 'convergence', na.rm = TRUE) == 1L) {
    opt[['convergence']]
  } else {
    NULL
  }
  phase18_prop_fe_numeric(convergence, 'fit$opt$convergence', TRUE)
  if (convergence != floor(convergence)) stop('`fit$opt$convergence` must be a whole number.', call. = FALSE)
  pd <- sdr[['pdHess']]
  if (sum(names(sdr) == 'pdHess', na.rm = TRUE) > 1L ||
      (!is.null(pd) && (!is.logical(pd) || length(pd) != 1L || !is.null(dim(pd))))) {
    stop('`fit$sdr$pdHess` must be a logical scalar or NULL.', call. = FALSE)
  }
  n_used <- tryCatch(stats::nobs(fit), error = function(e) NULL)
  phase18_prop_fe_count(n_used, 'fit nobs')
  truth_value <- c(truth$beta_mu, truth$beta_sigma)
  names(truth_value) <- c(paste0('mu:', names(truth$beta_mu)), paste0('sigma:', names(truth$beta_sigma)))
  get_coef <- function(dpar) {
    b <- tryCatch(stats::coef(fit, dpar = dpar), error = function(e) NULL)
    required <- names(truth[[paste0('beta_', dpar)]])
    if (!is.numeric(b) || is.object(b) || !is.null(dim(b)) || anyNA(names(b)) ||
        anyDuplicated(names(b)) || any(!nzchar(names(b))) || !all(required %in% names(b))) {
      stop('`fit` must provide named ', dpar, ' coefficient estimates.', call. = FALSE)
    }
    vals <- b[required]
    vals[!is.finite(vals)] <- NA_real_
    vals
  }
  estimate <- c(get_coef('mu'), get_coef('sigma'))
  names(estimate) <- names(truth_value)
  std_error <- phase18_proportion_fe_fixed_effect_se(fit, names(estimate))
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  data.frame(
    surface = 'proportion_fixed_effect', family = family, cell_id = cell_id,
    replicate = replicate, parameter = names(estimate), truth = unname(truth_value),
    estimate = unname(estimate), std.error = unname(std_error),
    error = unname(error), converged = isTRUE(convergence == 0),
    pdHess = isTRUE(pd), nobs = n_used, elapsed = elapsed,
    warning_count = length(warnings), warnings = paste(warnings, collapse = ' | '),
    stringsAsFactors = FALSE
  )
}

phase18_proportion_fe_fixed_effect_se <- function(fit, parameter) {
  if (missing(fit)) stop('`fit` must be a drmTMB fit object.', call. = FALSE)
  phase18_prop_fe_fit_check(fit)
  if (missing(parameter) || !is.character(parameter) || !is.null(dim(parameter)) ||
      !length(parameter) || anyNA(parameter) || any(!nzchar(trimws(parameter)))) {
    stop('`parameter` must be a non-empty character vector of parameter names.', call. = FALSE)
  }
  out <- setNames(rep(NA_real_, length(parameter)), parameter)
  coefficients <- tryCatch({
    fit_summary <- summary(fit)
    if (sum(names(fit_summary) == 'coefficients', na.rm = TRUE) == 1L) {
      fit_summary[['coefficients']]
    } else {
      NULL
    }
  }, error = function(e) NULL)
  if (!is.data.frame(coefficients) || !nrow(coefficients) ||
      sum(names(coefficients) == 'std_error', na.rm = TRUE) != 1L) return(out)
  se <- coefficients[['std_error']]
  if (!is.numeric(se) || is.object(se) || !is.null(dim(se))) return(out)
  matched <- match(parameter, row.names(coefficients))
  available <- se[matched]
  ok <- is.finite(available) & available >= 0
  out[ok] <- available[ok]
  out
}
