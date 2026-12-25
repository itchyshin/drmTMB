phase18_nbinom2_mu_re_plain <- function(x, types = c('integer', 'double')) {
  typeof(x) %in% types && !is.object(x) && is.null(dim(x))
}

phase18_nbinom2_mu_re_names <- function(x) {
  phase18_nbinom2_mu_re_plain(x, 'character') && length(x) > 0L && !anyNA(x) && all(nzchar(trimws(x))) && !anyDuplicated(x)
}

phase18_summarise_nbinom2_mu_re_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character(),
  profile_random_sd = TRUE,
  profile_level = 0.70
) {
  plain <- phase18_nbinom2_mu_re_plain
  valid_names <- phase18_nbinom2_mu_re_names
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
  if (!record(truth) || !identical(truth[['surface']], 'nbinom2_mu_random_effect')) stop('`truth` must be an NB2 mu random-effect truth object.', call. = FALSE)
  for (key in c('n_group', 'n_per_group')) if (!whole(truth[[key]])) stop('Invalid truth ', key, '.', call. = FALSE)
  mu <- vector(truth[['beta_mu']], c('(Intercept)', 'x'), 'truth beta_mu')
  sigma <- vector(truth[['beta_sigma']], c('(Intercept)', 'z'), 'truth beta_sigma')
  sd <- vector(truth[['sd']], c('(1 | id)', '(0 + x | id)'), 'truth sd', sd = TRUE)
  if (!plain(cell_id, 'character') || length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(trimws(cell_id)))) stop('Invalid `cell_id`.', call. = FALSE)
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_) && !whole(replicate)) stop('Invalid `replicate`.', call. = FALSE)
  if (!plain(elapsed) || length(elapsed) != 1L || is.nan(elapsed) || (!is.na(elapsed) && (!is.finite(elapsed) || elapsed < 0))) stop('Invalid `elapsed`.', call. = FALSE)
  if (!plain(warnings, 'character') || anyNA(warnings)) stop('Invalid `warnings`.', call. = FALSE)
  if (!record(fit) || !record(fit[['opt']]) || !record(fit[['sdpars']])) stop('Invalid `fit`, `opt` or `sdpars`.', call. = FALSE)
  code <- fit[['opt']][['convergence']]
  if (!plain(code) || length(code) != 1L || !is.finite(code) || code != floor(code)) stop('Invalid fit convergence.', call. = FALSE)
  sdr <- fit[['sdr']]
  if (!is.null(sdr) && !record(sdr)) stop('Invalid fit sdr.', call. = FALSE)
  pd <- sdr[['pdHess']]
  if (!is.null(pd) && (!plain(pd, 'logical') || length(pd) != 1L)) stop('Invalid fit sdr pdHess.', call. = FALSE)
  n <- stats::nobs(fit)
  if (!whole(n)) stop('Invalid fit nobs.', call. = FALSE)
  estimate <- c(vector(stats::coef(fit, dpar = 'mu'), names(mu), 'mu coefficients', TRUE), vector(stats::coef(fit, dpar = 'sigma'), names(sigma), 'sigma coefficients', TRUE), vector(fit[['sdpars']][['mu']], names(sd), 'sdpars mu', TRUE, TRUE))
  value <- c(mu, sigma, sd)
  parameter <- c(paste0('mu:', names(mu)), paste0('sigma:', names(sigma)), paste0('sd:mu:', names(sd)))
  error <- as.double(estimate) - as.double(value)
  error[!is.finite(error)] <- NA_real_
  out <- data.frame(surface = 'nbinom2_mu_random_effect', cell_id = cell_id, replicate = replicate, parameter = parameter, parameter_class = rep(c('fixed_mu', 'fixed_sigma', 'random_sd'), each = 2L), truth = unname(value), estimate = unname(estimate), std.error = unname(phase18_nbinom2_mu_re_std_error(fit, parameter)), error = error, converged = isTRUE(code == 0), pdHess = isTRUE(pd), nobs = n, elapsed = elapsed, warning_count = length(warnings), warnings = paste(warnings, collapse = ' | '), stringsAsFactors = FALSE)
  phase18_nbinom2_mu_re_attach_profiles(out, fit, profile_random_sd, profile_level)
}

phase18_nbinom2_mu_re_attach_profiles <- function(summary, fit, profile_random_sd, profile_level) {
  plain <- phase18_nbinom2_mu_re_plain
  if (!plain(profile_random_sd, 'logical') || length(profile_random_sd) != 1L || is.na(profile_random_sd)) stop('`profile_random_sd` must be TRUE or FALSE.', call. = FALSE)
  if (!plain(profile_level) || length(profile_level) != 1L || !is.finite(profile_level) || profile_level <= 0 || profile_level >= 1) stop('`profile_level` must be one number between 0 and 1.', call. = FALSE)
  if (!is.data.frame(summary) || anyDuplicated(names(summary)) || !phase18_nbinom2_mu_re_names(summary[['parameter']]) || !plain(summary[['parameter_class']], 'character') || anyNA(summary[['parameter_class']])) stop('Invalid summary parameters.', call. = FALSE)
  summary$profile.conf.low <- NA_real_
  summary$profile.conf.high <- NA_real_
  summary$profile.conf.level <- profile_level
  summary$profile.method <- NA_character_
  summary$profile.status <- 'not_requested'
  summary$profile.message <- ''
  if (!profile_random_sd) return(summary)
  for (row in which(summary$parameter_class == 'random_sd')) {
    ci <- tryCatch({
      ans <- stats::confint(fit, parm = summary$parameter[[row]], method = 'profile', level = profile_level, trace = FALSE, ystep = 0.50)
      if (!is.list(ans) || anyDuplicated(names(ans)) || !all(c('lower', 'upper', 'conf.status', 'profile.message') %in% names(ans))) stop('Malformed profile interval.')
      for (key in c('lower', 'upper')) {
        if (!plain(ans[[key]]) || !length(ans[[key]])) stop('Malformed profile bounds.')
        if (!is.finite(ans[[key]][[1L]])) ans[[key]][[1L]] <- NA_real_
      }
      for (key in c('conf.status', 'profile.message')) if (!plain(ans[[key]], 'character') || !length(ans[[key]])) stop('Malformed profile status.')
      ans
    }, error = function(e) e)
    summary$profile.method[[row]] <- 'profile'
    if (inherits(ci, 'error')) {
      summary$profile.status[[row]] <- 'failed'
      summary$profile.message[[row]] <- conditionMessage(ci)
    } else {
      summary$profile.conf.low[[row]] <- ci$lower[[1L]]
      summary$profile.conf.high[[row]] <- ci$upper[[1L]]
      summary$profile.status[[row]] <- ci$conf.status[[1L]]
      summary$profile.message[[row]] <- ci$profile.message[[1L]]
    }
  }
  summary
}

phase18_nbinom2_mu_re_std_error <- function(fit, parameter) {
  if (!phase18_nbinom2_mu_re_names(parameter)) stop('Invalid `parameter` names.', call. = FALSE)
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  tab <- tryCatch(summary(fit)[['coefficients']], error = function(e) NULL)
  if (!is.list(tab) || anyDuplicated(names(tab)) || !phase18_nbinom2_mu_re_names(row.names(tab))) return(out)
  se <- tab[['std_error']]
  if (!phase18_nbinom2_mu_re_plain(se) || length(se) != length(row.names(tab))) return(out)
  se <- se[match(parameter, row.names(tab))]
  ok <- is.finite(se) & se >= 0
  out[ok] <- se[ok]
  out
}
