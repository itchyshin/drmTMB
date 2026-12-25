phase18_nbinom2_sigma_re_plain <- function(x, types = c('integer', 'double')) {
  typeof(x) %in% types && !is.object(x) && is.null(dim(x))
}

phase18_nbinom2_sigma_re_names <- function(x) {
  phase18_nbinom2_sigma_re_plain(x, 'character') && length(x) > 0L && !anyNA(x) && all(nzchar(trimws(x))) && !anyDuplicated(x)
}

phase18_summarise_nbinom2_sigma_re_fit <- function(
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
  plain <- phase18_nbinom2_sigma_re_plain
  valid_names <- phase18_nbinom2_sigma_re_names
  record <- function(x) is.list(x) && !is.data.frame(x) && is.null(dim(x)) && !anyDuplicated(names(x))
  whole <- function(x) plain(x) && length(x) == 1L && is.finite(x) && x >= 1 && x <= .Machine$integer.max && x == floor(x)
  vector <- function(x, keys, label, actual = FALSE, sd = FALSE) {
    if (!plain(x) || !valid_names(names(x)) || !all(keys %in% names(x)) || (!actual && length(x) != length(keys))) stop('Invalid named numeric vector for ', label, '.', call. = FALSE)
    if (!actual && any(!is.finite(x))) stop('Non-finite truth for ', label, '.', call. = FALSE)
    if (sd && any(is.finite(x) & x < 0) || (sd && !actual && any(x <= 0))) stop('Invalid SD for ', label, '.', call. = FALSE)
    if (actual) {
      x <- x[keys]
      x[!is.finite(x)] <- NA_real_
    }
    x
  }
  if (is.data.frame(truth)) truth <- attr(truth, 'truth', exact = TRUE)
  if (!record(truth) || !identical(truth[['surface']], 'nbinom2_sigma_random_effect')) stop('`truth` must be an NB2 sigma random-effect truth object.', call. = FALSE)
  for (key in c('n_group', 'n_per_group')) if (!whole(truth[[key]])) stop('Invalid truth ', key, '.', call. = FALSE)
  for (key in c('mean_count', 'sigma_baseline')) {
    x <- truth[[key]]
    if (!plain(x) || length(x) != 1L || !is.finite(x) || x <= 0) stop('Invalid truth ', key, '.', call. = FALSE)
  }
  mu <- vector(truth[['beta_mu']], c('(Intercept)', 'x'), 'truth beta_mu')
  sigma <- vector(truth[['beta_sigma']], c('(Intercept)', 'z'), 'truth beta_sigma')
  sd <- vector(truth[['sd']], '(1 | id)', 'truth sd', sd = TRUE)
  if (!plain(cell_id, 'character') || length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(trimws(cell_id)))) stop('Invalid `cell_id`.', call. = FALSE)
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_) && !whole(replicate)) stop('Invalid `replicate`.', call. = FALSE)
  if (!plain(elapsed) || length(elapsed) != 1L || is.nan(elapsed) || (!is.na(elapsed) && (!is.finite(elapsed) || elapsed < 0))) stop('Invalid `elapsed`.', call. = FALSE)
  if (!plain(warnings, 'character') || anyNA(warnings)) stop('Invalid `warnings`.', call. = FALSE)
  if (!plain(profile_level) || length(profile_level) != 1L || !is.finite(profile_level) || profile_level <= 0 || profile_level >= 1) stop('`profile_level` must be one number between 0 and 1.', call. = FALSE)
  if (!record(profile_args) || is.object(profile_args) || (length(profile_args) && !valid_names(names(profile_args))) || any(names(profile_args) %in% c('object', 'parm', 'method', 'level'))) stop('Invalid `profile_args`.', call. = FALSE)
  if ('ystep' %in% names(profile_args)) {
    step <- profile_args[['ystep']]
    if (!plain(step) || length(step) != 1L || !is.finite(step) || step <= 0) stop('Invalid profile_args ystep.', call. = FALSE)
  }
  profile_map <- phase18_nbinom2_sigma_re_profile_parameter_map(profile_parameters)
  if (!record(fit) || !record(fit[['opt']]) || !record(fit[['sdpars']])) stop('Invalid `fit`, `opt` or `sdpars`.', call. = FALSE)
  code <- fit[['opt']][['convergence']]
  if (!plain(code) || length(code) != 1L || !is.finite(code) || code != floor(code)) stop('Invalid fit convergence.', call. = FALSE)
  sdr <- fit[['sdr']]
  if (!is.null(sdr) && !record(sdr)) stop('Invalid fit sdr.', call. = FALSE)
  pd <- sdr[['pdHess']]
  if (!is.null(pd) && (!plain(pd, 'logical') || length(pd) != 1L)) stop('Invalid fit sdr pdHess.', call. = FALSE)
  n <- stats::nobs(fit)
  if (!whole(n)) stop('Invalid fit nobs.', call. = FALSE)
  estimate <- c(vector(stats::coef(fit, dpar = 'mu'), names(mu), 'mu coefficients', TRUE), vector(stats::coef(fit, dpar = 'sigma'), names(sigma), 'sigma coefficients', TRUE), vector(fit[['sdpars']][['sigma']], names(sd), 'sdpars sigma', TRUE, TRUE))
  value <- c(mu, sigma, sd)
  parameter <- c(paste0('mu:', names(mu)), paste0('sigma:', names(sigma)), paste0('sd:sigma:', names(sd)))
  error <- as.double(estimate) - as.double(value)
  error[!is.finite(error)] <- NA_real_
  out <- data.frame(surface = 'nbinom2_sigma_random_effect', cell_id = cell_id, replicate = replicate, parameter = parameter, parameter_class = rep(c('fixed_mu', 'fixed_sigma', 'random_sd'), c(2L, 2L, 1L)), truth = unname(value), estimate = unname(estimate), std.error = unname(phase18_nbinom2_sigma_re_std_error(fit, parameter)), error = error, converged = isTRUE(code == 0), pdHess = isTRUE(pd), nobs = n, n_group = truth[['n_group']], n_per_group = truth[['n_per_group']], mean_count = truth[['mean_count']], sigma_baseline = truth[['sigma_baseline']], elapsed = elapsed, warning_count = length(warnings), warnings = paste(warnings, collapse = ' | '), stringsAsFactors = FALSE)
  out <- phase18_profile_interval_columns(out, fit = fit, parameters = profile_map, conf.level = profile_level, interval_scale = 'public_sd', profile_args = profile_args)
  phase18_nbinom2_sigma_re_attach_status(out, fit)
}

phase18_nbinom2_sigma_re_profile_parameter_map <- function(parameters = character()) {
  if (!phase18_nbinom2_sigma_re_plain(parameters, 'character') || (length(parameters) && !phase18_nbinom2_sigma_re_names(parameters))) stop('`parameters` must be a character vector of unique non-empty names.', call. = FALSE)
  if (!length(parameters)) return(character())
  target <- 'sd:sigma:(1 | id)'
  targets <- target[any(parameters %in% c(target, 'log_sd_sigma'))]
  stats::setNames(targets, targets)
}

phase18_nbinom2_sigma_re_attach_status <- function(summary, fit) {
  plain <- phase18_nbinom2_sigma_re_plain
  if (!is.data.frame(summary) || anyDuplicated(names(summary)) || !phase18_nbinom2_sigma_re_names(summary[['parameter']]) || !plain(summary[['parameter_class']], 'character') || anyNA(summary[['parameter_class']])) stop('Invalid summary parameters.', call. = FALSE)
  targets <- tryCatch(profile_targets(fit), error = function(e) NULL)
  diagnostics <- tryCatch(check_drm(fit), error = function(e) NULL)
  summary$profile_target_status <- 'unavailable'
  summary$profile_target_parameter <- NA_character_
  summary$diagnostic_status <- NA_character_
  summary$diagnostic_message <- NA_character_
  if (is.data.frame(targets) && !anyDuplicated(names(targets)) && plain(targets[['parm']], 'character') && plain(targets[['profile_ready']], 'logical') && plain(targets[['tmb_parameter']], 'character')) {
    matched <- match(summary$parameter, targets$parm)
    ok <- !is.na(matched) & !is.na(targets$profile_ready[matched])
    summary$profile_target_status[ok] <- ifelse(targets$profile_ready[matched[ok]], 'ready', 'not_ready')
    summary$profile_target_parameter[ok] <- targets$tmb_parameter[matched[ok]]
  }
  if (is.data.frame(diagnostics) && !anyDuplicated(names(diagnostics)) && all(vapply(c('check', 'status', 'message'), function(key) plain(diagnostics[[key]], 'character'), logical(1)))) {
    rows <- diagnostics$check %in% 'sigma_random_effect_replication'
    random <- summary$parameter_class == 'random_sd'
    summary$diagnostic_status[random] <- paste(diagnostics$status[rows], collapse = ' | ')
    summary$diagnostic_message[random] <- paste(diagnostics$message[rows], collapse = ' | ')
  }
  summary
}

phase18_nbinom2_sigma_re_std_error <- function(fit, parameter) {
  if (!phase18_nbinom2_sigma_re_names(parameter)) stop('Invalid `parameter` names.', call. = FALSE)
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  tab <- tryCatch(summary(fit)[['coefficients']], error = function(e) NULL)
  if (!is.list(tab) || anyDuplicated(names(tab)) || !phase18_nbinom2_sigma_re_names(row.names(tab))) return(out)
  se <- tab[['std_error']]
  if (!phase18_nbinom2_sigma_re_plain(se) || length(se) != length(row.names(tab))) return(out)
  se <- se[match(parameter, row.names(tab))]
  ok <- is.finite(se) & se >= 0
  out[ok] <- se[ok]
  out
}
