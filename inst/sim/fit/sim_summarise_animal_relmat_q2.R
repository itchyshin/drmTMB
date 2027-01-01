phase18_animal_relmat_q2_fit_values <- function(x, index) {
  out <- rep(NA_real_, length(index))
  if (!is.numeric(x) || !is.null(dim(x))) return(out)
  values <- unname(x[index])
  ok <- is.finite(values)
  out[ok] <- values[ok]
  out
}

phase18_animal_relmat_q2_profile_check <- function(structured_surface, parameters) {
  if (!is.character(structured_surface) || !is.null(dim(structured_surface)) ||
      length(structured_surface) != 1L || !structured_surface %in% c('animal', 'relmat')) {
    stop('`structured_surface` must be animal or relmat.', call. = FALSE)
  }
  if (!is.character(parameters) || !is.null(dim(parameters)) || anyNA(parameters) ||
      any(!nzchar(trimws(parameters)))) {
    stop('`parameters` must be a character vector of non-empty names.', call. = FALSE)
  }
  invisible(NULL)
}

phase18_summarise_animal_relmat_q2_fit <- function(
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
  if (is.data.frame(truth)) truth <- attr(truth, 'truth', exact = TRUE)
  if (!is.list(truth) || !identical(truth[['surface']], 'animal_relmat_q2') ||
      anyDuplicated(names(truth))) {
    stop('`truth` must be an animal/relmat q2 truth object.', call. = FALSE)
  }
  structured_surface <- truth[['structured_surface']]
  phase18_animal_relmat_q2_profile_check(structured_surface, profile_parameters)
  mode <- truth[['matrix_argument']]
  if (!is.character(mode) || !is.null(dim(mode)) || length(mode) != 1L ||
      !mode %in% c('precision', 'covariance', 'pedigree') ||
      (mode == 'pedigree' && structured_surface != 'animal')) {
    stop('`truth$matrix_argument` is invalid for this structured surface.', call. = FALSE)
  }
  valid <- function(x, size) {
    is.numeric(x) && is.null(dim(x)) && length(x) == size && all(is.finite(x))
  }
  for (nm in c('beta_mu1', 'beta_mu2', 'sigma', 'sd_struct')) {
    x <- truth[[nm]]
    if (!valid(x, 2L) || is.null(names(x)) || anyNA(names(x)) ||
        any(!nzchar(trimws(names(x)))) || anyDuplicated(names(x))) {
      stop('`truth$', nm, '` must be a finite named numeric pair.', call. = FALSE)
    }
  }
  if (!all(c('sigma1', 'sigma2') %in% names(truth[['sigma']])) ||
      !all(c('mu1', 'mu2') %in% names(truth[['sd_struct']])) ||
      any(truth[['sigma']] <= 0) || any(truth[['sd_struct']] <= 0)) {
    stop('`truth` requires positive named sigma and sd_struct values.', call. = FALSE)
  }
  for (nm in c('rho_struct', 'rho12')) {
    if (!valid(truth[[nm]], 1L) || abs(truth[[nm]]) >= 1) {
      stop('`truth$', nm, '` must lie strictly between -1 and 1.', call. = FALSE)
    }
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
  if (is.null(warnings)) warnings <- character()
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop('`warnings` must be a character vector without missing values.', call. = FALSE)
  }
  if (!valid(profile_level, 1L) || profile_level <= 0 || profile_level >= 1) {
    stop('`profile_level` must be strictly between 0 and 1.', call. = FALSE)
  }
  if (!is.list(profile_args) || !is.null(dim(profile_args)) ||
      (length(profile_args) && (is.null(names(profile_args)) || anyNA(names(profile_args)) ||
      any(!nzchar(trimws(names(profile_args)))) || anyDuplicated(names(profile_args))))) {
    stop('`profile_args` must be a named list.', call. = FALSE)
  }
  if ('ystep' %in% names(profile_args) &&
      (!valid(profile_args[['ystep']], 1L) || profile_args[['ystep']] <= 0)) {
    stop('`profile_args$ystep` must be a positive finite scalar.', call. = FALSE)
  }
  usable <- is.list(fit) && !is.data.frame(fit) &&
    !inherits(fit, c('try-error', 'error', 'condition')) &&
    !isTRUE(fit[['failed']]) && !identical(fit[['status']], 'failed')
  safe <- function(expr) {
    if (!usable) return(NULL)
    tryCatch(expr, error = function(e) NULL)
  }
  take <- phase18_animal_relmat_q2_fit_values
  sigma_estimate <- safe(stats::sigma(fit))
  sd_estimate <- safe(fit[['sdpars']][['mu']])
  cor_estimate <- safe(fit[['corpars']][[structured_surface]])
  truth_value <- c(
    truth[['beta_mu1']], truth[['beta_mu2']],
    sigma1 = truth[['sigma']][['sigma1']], sigma2 = truth[['sigma']][['sigma2']],
    structured_sd1 = truth[['sd_struct']][['mu1']],
    structured_sd2 = truth[['sd_struct']][['mu2']],
    structured_cor = truth[['rho_struct']], rho12 = truth[['rho12']]
  )
  names(truth_value) <- c(
    paste0('mu1:', names(truth[['beta_mu1']])),
    paste0('mu2:', names(truth[['beta_mu2']])), 'sigma1', 'sigma2',
    paste0(structured_surface, ':sd1'), paste0(structured_surface, ':sd2'),
    paste0(structured_surface, ':cor'), 'rho12'
  )
  estimate <- c(
    take(safe(stats::coef(fit, dpar = 'mu1')), names(truth[['beta_mu1']])),
    take(safe(stats::coef(fit, dpar = 'mu2')), names(truth[['beta_mu2']])),
    take(safe(sigma_estimate[['sigma1']]), 1L),
    take(safe(sigma_estimate[['sigma2']]), 1L),
    take(sd_estimate, 1:2), take(cor_estimate, 1L), take(safe(rho12(fit)), 1L)
  )
  names(estimate) <- names(truth_value)
  std_error <- phase18_animal_relmat_q2_fixed_effect_se(if (usable) fit else NULL, names(estimate))
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  convergence <- safe(fit[['opt']][['convergence']])
  pd <- safe(fit[['sdr']][['pdHess']])
  n <- safe(suppressWarnings(stats::nobs(fit)))
  if (!is.numeric(n) || length(n) != 1L || !is.null(dim(n)) || !is.finite(n) || n < 0) n <- NA_integer_
  out <- data.frame(
    surface = 'animal_relmat_q2', structured_surface = structured_surface,
    matrix_argument = mode, cell_id = cell_id, replicate = replicate,
    parameter = names(estimate), truth = unname(truth_value),
    estimate = unname(estimate), std.error = unname(std_error), error = unname(error),
    converged = is.numeric(convergence) && isTRUE(convergence == 0),
    pdHess = isTRUE(pd), nobs = n, elapsed = elapsed,
    warning_count = length(warnings), warnings = paste(warnings, collapse = ' | '),
    stringsAsFactors = FALSE
  )
  profile_map <- phase18_animal_relmat_q2_profile_parameter_map(
    if (usable) fit else NULL, structured_surface, profile_parameters)
  if (!usable || !any(is.finite(estimate))) profile_map <- profile_map[0L]
  intervals <- function(parameters) {
    phase18_profile_interval_columns(
      out, fit = fit, parameters = parameters, conf.level = profile_level,
      interval_scale = 'response', profile_args = profile_args
    )
  }
  missing_intervals <- function() {
    result <- out
    result[['profile.lower']] <- rep(NA_real_, nrow(result))
    result[['profile.upper']] <- rep(NA_real_, nrow(result))
    result[['profile.status']] <- rep('not_requested', nrow(result))
    result[['profile.message']] <- rep(NA_character_, nrow(result))
    requested <- result[['parameter']] %in% profile_parameters
    result[['profile.status']][requested] <- 'unavailable'
    result[['profile.message']][requested] <- 'Profile interval unavailable for this fit.'
    result
  }
  # The standard helper validates the fit even for an empty parameter map.
  # Try it first so that mock implementations can still supply intervals.
  out <- tryCatch(
    intervals(profile_map),
    error = function(e) {
      if (usable && inherits(fit, 'drmTMB') && length(profile_map)) {
        return(tryCatch(intervals(profile_map[0L]),
                        error = function(e) missing_intervals()))
      }
      missing_intervals()
    }
  )
  for (nm in names(out)) {
    if (is.numeric(out[[nm]])) {
      bad <- is.infinite(out[[nm]]) | is.nan(out[[nm]])
      if (any(bad)) out[[nm]][bad] <- NA_real_
    }
  }
  out
}

phase18_animal_relmat_q2_fixed_effect_se <- function(fit, parameter) {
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

phase18_animal_relmat_q2_profile_parameter_map <- function(
  fit,
  structured_surface,
  parameters = character()
) {
  phase18_animal_relmat_q2_profile_check(structured_surface, parameters)
  sd_names <- tryCatch(names(fit[['sdpars']][['mu']]), error = function(e) NULL)
  cor_names <- tryCatch(names(fit[['corpars']][[structured_surface]]), error = function(e) NULL)
  map <- stats::setNames(character(), character())
  for (i in seq_len(min(2L, length(sd_names)))) {
    if (!is.na(sd_names[[i]]) && nzchar(trimws(sd_names[[i]]))) {
      map[paste0(structured_surface, ':sd', i)] <- paste0('sd:mu:', sd_names[[i]])
    }
  }
  if (length(cor_names) && !is.na(cor_names[[1L]]) && nzchar(trimws(cor_names[[1L]]))) {
    map[paste0(structured_surface, ':cor')] <- paste0('cor:', structured_surface, ':', cor_names[[1L]])
  }
  map['rho12'] <- 'rho12'
  map[intersect(parameters, names(map))]
}
