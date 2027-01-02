phase18_animal_relmat_q4_fit_values <- function(x, index) {
  out <- rep(NA_real_, length(index))
  if (!is.numeric(x) || !is.null(dim(x))) return(out)
  values <- unname(x[index])
  ok <- is.finite(values)
  out[ok] <- values[ok]
  out
}

phase18_animal_relmat_q4_profile_check <- function(structured_surface, parameters) {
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

phase18_summarise_animal_relmat_q4_fit <- function(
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
  if (!is.list(truth) || !identical(truth[['surface']], 'animal_relmat_q4') ||
      anyDuplicated(names(truth))) {
    stop('`truth` must be an animal/relmat q4 truth object.', call. = FALSE)
  }
  structured_surface <- truth[['structured_surface']]
  phase18_animal_relmat_q4_profile_check(structured_surface, profile_parameters)
  mode <- truth[['matrix_argument']]
  if (!is.character(mode) || !is.null(dim(mode)) || length(mode) != 1L ||
      !mode %in% c('precision', 'covariance', 'pedigree') ||
      (mode == 'pedigree' && structured_surface != 'animal')) {
    stop('`truth$matrix_argument` is invalid for this structured surface.', call. = FALSE)
  }
  valid <- function(x, size) {
    is.numeric(x) && is.null(dim(x)) && length(x) == size && all(is.finite(x))
  }
  for (nm in c('beta_mu1', 'beta_mu2', 'beta_sigma1', 'beta_sigma2')) {
    x <- truth[[nm]]
    if (!valid(x, 2L) || is.null(names(x)) || anyNA(names(x)) ||
        any(!nzchar(trimws(names(x)))) || anyDuplicated(names(x))) {
      stop('`truth$', nm, '` must be a finite named numeric pair.', call. = FALSE)
    }
  }
  endpoints <- c('mu1', 'mu2', 'sigma1', 'sigma2')
  sd_truth <- truth[['sd_struct']]
  if (!valid(sd_truth, 4L) || any(sd_truth <= 0) || !all(endpoints %in% names(sd_truth))) {
    stop('`truth$sd_struct` must contain four positive named standard deviations.', call. = FALSE)
  }
  sd_truth <- sd_truth[endpoints]
  if (!valid(truth[['rho12']], 1L) || abs(truth[['rho12']]) >= 1) {
    stop('`truth$rho12` must lie strictly between -1 and 1.', call. = FALSE)
  }
  cor_truth <- phase18_animal_relmat_q4_cor_vector(truth[['cor_struct']])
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
  take <- phase18_animal_relmat_q4_fit_values
  sd_estimate <- safe(fit[['sdpars']][['mu']])
  cor_estimate <- safe(fit[['corpars']][[structured_surface]])
  truth_value <- c(
    truth[['beta_mu1']], truth[['beta_mu2']], truth[['beta_sigma1']], truth[['beta_sigma2']],
    structured_sd_mu1 = sd_truth[['mu1']], structured_sd_mu2 = sd_truth[['mu2']],
    structured_sd_sigma1 = sd_truth[['sigma1']], structured_sd_sigma2 = sd_truth[['sigma2']],
    cor_truth, rho12 = truth[['rho12']]
  )
  names(truth_value) <- c(
    paste0('mu1:', names(truth[['beta_mu1']])), paste0('mu2:', names(truth[['beta_mu2']])),
    paste0('sigma1:', names(truth[['beta_sigma1']])), paste0('sigma2:', names(truth[['beta_sigma2']])),
    paste0(structured_surface, ':sd_', names(sd_truth)),
    paste0(structured_surface, ':cor_', names(cor_truth)), 'rho12'
  )
  estimate <- c(
    take(safe(stats::coef(fit, dpar = 'mu1')), names(truth[['beta_mu1']])),
    take(safe(stats::coef(fit, dpar = 'mu2')), names(truth[['beta_mu2']])),
    take(safe(stats::coef(fit, dpar = 'sigma1')), names(truth[['beta_sigma1']])),
    take(safe(stats::coef(fit, dpar = 'sigma2')), names(truth[['beta_sigma2']])),
    take(sd_estimate, 1:4), take(cor_estimate, 1:6), take(safe(rho12(fit)), 1L)
  )
  names(estimate) <- names(truth_value)
  std_error <- phase18_animal_relmat_q4_fixed_effect_se(if (usable) fit else NULL, names(estimate))
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  convergence <- safe(fit[['opt']][['convergence']])
  pd <- safe(fit[['sdr']][['pdHess']])
  n <- safe(suppressWarnings(stats::nobs(fit)))
  if (!is.numeric(n) || length(n) != 1L || !is.null(dim(n)) || !is.finite(n) || n < 0) n <- NA_integer_
  out <- data.frame(
    surface = 'animal_relmat_q4', structured_surface = structured_surface,
    matrix_argument = mode, cell_id = cell_id, replicate = replicate,
    parameter = names(estimate), truth = unname(truth_value),
    estimate = unname(estimate), std.error = unname(std_error), error = unname(error),
    converged = is.numeric(convergence) && isTRUE(convergence == 0),
    pdHess = isTRUE(pd), nobs = n, elapsed = elapsed,
    warning_count = length(warnings), warnings = paste(warnings, collapse = ' | '),
    stringsAsFactors = FALSE
  )
  profile_map <- phase18_animal_relmat_q4_profile_parameter_map(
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
  phase18_animal_relmat_q4_mark_derived_profiles(out, structured_surface, profile_parameters)
}

phase18_animal_relmat_q4_fixed_effect_se <- function(fit, parameter) {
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

phase18_animal_relmat_q4_profile_parameter_map <- function(
  fit,
  structured_surface,
  parameters = character()
) {
  phase18_animal_relmat_q4_profile_check(structured_surface, parameters)
  endpoint <- c('mu1', 'mu2', 'sigma1', 'sigma2')
  sd_names <- tryCatch(names(fit[['sdpars']][['mu']]), error = function(e) NULL)
  map <- stats::setNames(character(), character())
  for (i in seq_len(min(4L, length(sd_names)))) {
    if (!is.na(sd_names[[i]]) && nzchar(trimws(sd_names[[i]]))) {
      map[paste0(structured_surface, ':sd_', endpoint[[i]])] <- paste0('sd:mu:', sd_names[[i]])
    }
  }
  map['rho12'] <- 'rho12'
  map[intersect(parameters, names(map))]
}

phase18_animal_relmat_q4_mark_derived_profiles <- function(
  summary,
  structured_surface,
  requested
) {
  phase18_animal_relmat_q4_profile_check(structured_surface, requested)
  if (!is.data.frame(summary) || !is.character(summary[['parameter']]) ||
      anyNA(summary[['parameter']])) {
    stop('`summary` must be a data frame with a character parameter column.', call. = FALSE)
  }
  if (length(requested) == 0L) return(summary)
  cor_parameters <- paste0(
    structured_surface, ':cor_',
    names(phase18_animal_relmat_q4_cor_vector(phase18_animal_relmat_q4_cor_matrix()))
  )
  rows <- summary[['parameter']] %in% intersect(requested, cor_parameters)
  if (!any(rows)) return(summary)
  for (nm in c('profile.status', 'profile.message')) {
    if (is.null(summary[[nm]])) summary[[nm]] <- rep(NA_character_, nrow(summary))
  }
  summary[['profile.status']][rows] <- 'derived_interval_unavailable'
  summary[['profile.message']][rows] <- paste(
    'q4 structured correlations are derived from an unstructured',
    'correlation parameterization; direct profile intervals are unavailable'
  )
  summary
}

phase18_animal_relmat_q4_cor_vector <- function(cor_struct) {
  cor_struct <- phase18_animal_relmat_q4_validate_cor(cor_struct)
  stats::setNames(
    c(cor_struct['mu1', 'mu2'], cor_struct['mu1', 'sigma1'],
      cor_struct['mu1', 'sigma2'], cor_struct['mu2', 'sigma1'],
      cor_struct['mu2', 'sigma2'], cor_struct['sigma1', 'sigma2']),
    c('mu1_mu2', 'mu1_sigma1', 'mu1_sigma2', 'mu2_sigma1', 'mu2_sigma2', 'sigma1_sigma2')
  )
}
