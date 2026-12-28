phase18_skew_fe_fit_check <- function(fit) {
  if (!is.list(fit) || is.data.frame(fit) ||
      !inherits(fit, c('drmTMB', 'drmTMB_julia'))) {
    stop('`fit` must be a drmTMB fit object.', call. = FALSE)
  }
  if ((inherits(fit, 'drmTMB_julia') || !is.null(fit$model$model_type)) &&
      !identical(fit$model$model_type, 'skew_normal')) {
    stop('Use a skew_normal() fit for this simulation.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_skew_fe_check_engine <- function(engine, profile_parameters, bootstrap_nsim) {
  if (!identical(engine, 'tmb') && !identical(engine, 'julia')) {
    stop('`engine` must be "tmb" or "julia".', call. = FALSE)
  }
  if (engine == 'julia' && (length(profile_parameters) || bootstrap_nsim > 0L)) {
    stop('The Julia skew-normal grid supports Wald intervals only. ',
         'Use engine = "tmb" for profile or bootstrap intervals.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_skew_fe_truth_check <- function(truth, metadata = FALSE) {
  if (!is.list(truth) || is.data.frame(truth) || anyDuplicated(names(truth)) ||
      !identical(truth[['surface']], 'skew_normal_fixed_effect')) {
    stop('`truth` must be a skew-normal fixed-effect truth object.', call. = FALSE)
  }
  terms <- c(mu = 'x', sigma = 'z', nu = 'w')
  for (dpar in names(terms)) {
    key <- paste0('beta_', dpar)
    b <- truth[[key]]
    phase18_skew_fe_numeric(b, paste0('truth$', key))
    if (length(b) != 2L || !setequal(names(b), c('(Intercept)', terms[[dpar]]))) {
      stop('`truth$', key, '` must have named (Intercept) and ', terms[[dpar]], ' coefficients.', call. = FALSE)
    }
  }
  if (metadata || 'n' %in% names(truth)) phase18_skew_fe_count(truth[['n']], 'truth$n')
  if (metadata || 'rho_xw' %in% names(truth)) {
    phase18_skew_fe_numeric(truth[['rho_xw']], 'truth$rho_xw', TRUE)
    assert_phase18_correlation(truth[['rho_xw']], 'truth$rho_xw')
  }
  if (metadata || 'sigma_baseline' %in% names(truth)) {
    phase18_skew_fe_numeric(truth[['sigma_baseline']], 'truth$sigma_baseline', TRUE)
    if (truth[['sigma_baseline']] <= 0) stop('`truth$sigma_baseline` must be positive.', call. = FALSE)
  }
  if (metadata || 'nu_baseline' %in% names(truth)) {
    phase18_skew_fe_numeric(truth[['nu_baseline']], 'truth$nu_baseline', TRUE)
  }
  invisible(TRUE)
}

phase18_skew_fe_columns <- function(data, required, name) {
  if (!is.data.frame(data)) stop('`', name, '` must be a data.frame.', call. = FALSE)
  absent <- setdiff(required, names(data))
  if (length(absent)) {
    stop('`', name, '` must contain ', paste(absent, collapse = ', '), '.', call. = FALSE)
  }
  if (!nrow(data)) stop('`', name, '` must have at least one row.', call. = FALSE)
  for (key in required) {
    if (sum(names(data) == key, na.rm = TRUE) != 1L) {
      stop('`', name, '` must contain exactly one ', key, ' column.', call. = FALSE)
    }
    phase18_skew_fe_numeric(data[[key]], paste0(name, '$', key))
    if (length(data[[key]]) != nrow(data)) {
      stop('`', name, '$', key, '` must have one value per row.', call. = FALSE)
    }
  }
  invisible(TRUE)
}

phase18_skew_fe_coef <- function(fit, dpar) {
  b <- tryCatch(stats::coef(fit, dpar = dpar), error = function(e) NULL)
  term <- c(mu = 'x', sigma = 'z', nu = 'w')[[dpar]]
  if (!is.numeric(b) || is.object(b) || !is.null(dim(b)) || anyNA(names(b)) ||
      anyDuplicated(names(b)) || any(!nzchar(names(b))) ||
      !setequal(c('(Intercept)', term), names(b))) {
    stop('`fit` must provide named ', dpar, ' coefficient estimates.', call. = FALSE)
  }
  b[!is.finite(b)] <- NA_real_
  b
}

phase18_summarise_skew_normal_fe_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character(),
  profile_parameters = character(),
  profile_level = 0.70,
  profile_args = list(ystep = 0.50),
  bootstrap_nsim = 0L,
  bootstrap_level = 0.70,
  bootstrap_seed = NULL,
  bootstrap_cores = 1L,
  bootstrap_backend = 'none'
) {
  if (missing(truth)) truth <- NULL
  data <- truth
  if (is.data.frame(truth)) {
    if (!nrow(truth)) stop('`truth` data must have at least one row.', call. = FALSE)
    truth <- attr(truth, 'truth', exact = TRUE)
  }
  phase18_skew_fe_truth_check(truth, metadata = TRUE)
  if (missing(fit)) stop('`fit` must be a drmTMB fit object.', call. = FALSE)
  phase18_skew_fe_fit_check(fit)
  phase18_skew_fe_metadata(cell_id, replicate)
  if (!identical(elapsed, NA_real_) && !identical(elapsed, NA_integer_)) {
    phase18_skew_fe_numeric(elapsed, 'elapsed', TRUE)
    if (elapsed < 0) stop('`elapsed` must be non-negative.', call. = FALSE)
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop('`warnings` must be a character vector without missing values.', call. = FALSE)
  }
  truth_value <- c(truth$beta_mu, truth$beta_sigma, truth$beta_nu)
  names(truth_value) <- c(paste0('mu:', names(truth$beta_mu)),
                          paste0('sigma:', names(truth$beta_sigma)),
                          paste0('nu:', names(truth$beta_nu)))
  if (!is.character(profile_parameters) || !is.null(dim(profile_parameters)) ||
      anyNA(profile_parameters) || anyDuplicated(profile_parameters) ||
      any(!profile_parameters %in% names(truth_value))) {
    stop('`profile_parameters` must contain unique fixed-effect parameter names.', call. = FALSE)
  }
  check_level <- function(x, name) {
    phase18_skew_fe_numeric(x, name, TRUE)
    if (x <= 0 || x >= 1) stop('`', name, '` must be strictly between zero and one.', call. = FALSE)
  }
  check_level(profile_level, 'profile_level')
  check_level(bootstrap_level, 'bootstrap_level')
  if (!is.list(profile_args) || is.data.frame(profile_args) || !is.null(dim(profile_args)) ||
      (length(profile_args) && (is.null(names(profile_args)) || anyNA(names(profile_args)) ||
       any(!nzchar(names(profile_args))) || anyDuplicated(names(profile_args))))) {
    stop('`profile_args` must be a named list with unique argument names.', call. = FALSE)
  }
  if ('ystep' %in% names(profile_args)) {
    phase18_skew_fe_numeric(profile_args[['ystep']], 'profile_args$ystep', TRUE)
    if (profile_args[['ystep']] <= 0) stop('`profile_args$ystep` must be positive.', call. = FALSE)
  }
  phase18_skew_fe_count(bootstrap_nsim, 'bootstrap_nsim', minimum = 0L)
  julia <- inherits(fit, 'drmTMB_julia')
  engine <- if (julia) 'julia' else 'tmb'
  phase18_skew_fe_check_engine(engine, profile_parameters, bootstrap_nsim)
  phase18_skew_fe_count(bootstrap_cores, 'bootstrap_cores')
  if (!is.null(bootstrap_seed)) phase18_skew_fe_count(bootstrap_seed, 'bootstrap_seed', minimum = 0L)
  if (!is.character(bootstrap_backend) || length(bootstrap_backend) != 1L ||
      !is.null(dim(bootstrap_backend)) || is.na(bootstrap_backend) ||
      !bootstrap_backend %in% c('none', 'multicore', 'snow', 'psock', 'fork', 'auto', 'sequential')) {
    stop('`bootstrap_backend` must be a supported bootstrap backend name.', call. = FALSE)
  }
  if (bootstrap_nsim > 0L) {
    phase18_skew_fe_columns(data, c('y', 'x', 'z', 'w'), 'data')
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
  phase18_skew_fe_numeric(convergence, 'fit$opt$convergence', TRUE)
  if (convergence != floor(convergence)) stop('`fit$opt$convergence` must be a whole number.', call. = FALSE)
  pd <- sdr[['pdHess']]
  if (sum(names(sdr) == 'pdHess', na.rm = TRUE) > 1L ||
      (!is.null(pd) && (!is.logical(pd) || length(pd) != 1L || !is.null(dim(pd))))) {
    stop('`fit$sdr$pdHess` must be a logical scalar or NULL.', call. = FALSE)
  }
  n_used <- tryCatch(stats::nobs(fit), error = function(e) NULL)
  phase18_skew_fe_count(n_used, 'fit nobs')
  if (n_used != truth$n) {
    stop('The fitted observation count differs from the simulated sample size.', call. = FALSE)
  }
  estimate <- c(
    phase18_skew_fe_coef(fit, 'mu')[names(truth$beta_mu)],
    phase18_skew_fe_coef(fit, 'sigma')[names(truth$beta_sigma)],
    phase18_skew_fe_coef(fit, 'nu')[names(truth$beta_nu)]
  )
  names(estimate) <- names(truth_value)
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_
  std_error <- phase18_skew_normal_fe_fixed_effect_se(fit, names(estimate))
  ll <- fit[['logLik']]
  if (!is.null(ll) && (!is.numeric(ll) || length(ll) != 1L || !is.null(dim(ll)))) {
    stop('Expected one log likelihood per fit.', call. = FALSE)
  }
  status <- if (is.null(ll)) NA_character_ else drmTMB::convergence_status(fit)
  if (is.null(ll)) ll <- NA_real_
  dpar <- sub(':.*', '', names(estimate))
  term <- sub('^[^:]+:', '', names(estimate))
  out <- data.frame(
    surface = 'skew_normal_fixed_effect', cell_id = cell_id, replicate = replicate,
    n = truth$n, n_used = n_used, rho_xw = truth$rho_xw,
    sigma_baseline = truth$sigma_baseline, nu_baseline = truth$nu_baseline,
    parameter = names(estimate), dpar = dpar, term = term,
    truth = unname(truth_value), estimate = unname(estimate),
    std.error = unname(std_error), error = unname(error),
    engine = engine, logLik = as.numeric(ll),
    # Keep the Phase 18 optimizer flag distinct from the public fit status.
    # Julia has no TMB sdreport, so a missing pdHess is not a failed check.
    converged = isTRUE(convergence == 0), pdHess = if (julia) NA else isTRUE(pd),
    convergence_status = status,
    nobs = n_used,
    elapsed = elapsed, warning_count = length(warnings),
    warnings = paste(warnings, collapse = ' | '), stringsAsFactors = FALSE
  )
  if (length(profile_parameters) > 0L) {
    out <- phase18_profile_interval_columns(
      out, fit = fit, parameters = profile_parameters, conf.level = profile_level,
      interval_scale = 'formula_coefficient', profile_args = profile_args
    )
  }
  refit_fun <- if (bootstrap_nsim > 0L) {
    phase18_skew_normal_fe_bootstrap_refit(data)
  } else {
    function(fit, simulations, index) {
      stop('Bootstrap refitting requires positive `bootstrap_nsim` and simulation data.', call. = FALSE)
    }
  }
  phase18_bootstrap_interval_columns(
    out, fit = fit, statistic_fun = phase18_skew_normal_fe_bootstrap_statistic,
    refit_fun = refit_fun, nsim = bootstrap_nsim, conf.level = bootstrap_level,
    seed = bootstrap_seed, interval_scale = 'formula_coefficient',
    cores = bootstrap_cores, backend = bootstrap_backend
  )
}

phase18_skew_normal_fe_bootstrap_statistic <- function(fit) {
  if (missing(fit)) stop('`fit` must be a drmTMB fit object.', call. = FALSE)
  phase18_skew_fe_fit_check(fit)
  parts <- lapply(c('mu', 'sigma', 'nu'), function(dpar) {
    b <- phase18_skew_fe_coef(fit, dpar)
    if (any(!is.finite(b))) {
      stop('`fit` must provide finite named ', dpar, ' coefficient estimates.', call. = FALSE)
    }
    names(b) <- paste0(dpar, ':', names(b))
    b
  })
  do.call(c, parts)
}

phase18_skew_normal_fe_bootstrap_refit <- function(data) {
  if (missing(data)) stop('`data` must be a data.frame.', call. = FALSE)
  phase18_skew_fe_columns(data, c('y', 'x', 'z', 'w'), 'data')
  force(data)
  function(fit, simulations, index) {
    if (missing(index)) stop('`index` must be a positive whole number.', call. = FALSE)
    phase18_skew_fe_count(index, 'index')
    key <- paste0('sim_', as.integer(index))
    if (missing(simulations) || !is.list(simulations) ||
        sum(names(simulations) == key, na.rm = TRUE) != 1L) {
      stop('`simulations` must contain exactly one ', key, ' response.', call. = FALSE)
    }
    response <- simulations[[key]]
    phase18_skew_fe_numeric(response, paste0('simulations$', key))
    if (length(response) != nrow(data)) {
      stop('`simulations$', key, '` must have one value per data row.', call. = FALSE)
    }
    if (missing(fit)) stop('`fit` must be a drmTMB fit object.', call. = FALSE)
    phase18_skew_fe_fit_check(fit)
    if (inherits(fit, 'drmTMB_julia')) {
      stop('The skew-normal bootstrap refit requires a native TMB fit.', call. = FALSE)
    }
    data$y <- response
    drmTMB(
      bf(y ~ x, sigma ~ z, nu ~ w), family = skew_normal(), data = data, engine = 'tmb',
      control = drm_control(optimizer_preset = 'careful')
    )
  }
}

phase18_skew_normal_fe_fixed_effect_se <- function(fit, parameter) {
  if (missing(fit)) stop('`fit` must be a drmTMB fit object.', call. = FALSE)
  phase18_skew_fe_fit_check(fit)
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
      anyDuplicated(names(coefficients))) return(out)
  if (inherits(fit, 'drmTMB_julia')) {
    if (!isTRUE(fit$uncertainty$se) ||
        !all(c('dpar', 'term', 'std.error') %in% names(coefficients))) return(out)
    keys <- paste(coefficients$dpar, coefficients$term, sep = ':')
    if (anyDuplicated(keys)) return(out)
    se <- coefficients[['std.error']]
  } else {
    keys <- row.names(coefficients)
    se <- coefficients[['std_error']]
  }
  if (!is.numeric(se) || is.object(se) || !is.null(dim(se))) return(out)
  matched <- match(parameter, keys)
  available <- se[matched]
  ok <- is.finite(available) & available >= 0
  out[ok] <- available[ok]
  out
}

phase18_skew_normal_fe_grid_truth <- function(truth, grid) {
  if (missing(truth)) truth <- NULL
  phase18_skew_fe_truth_check(truth)
  if (missing(grid)) stop('`grid` must be a data.frame.', call. = FALSE)
  phase18_skew_fe_columns(grid, c('x', 'z', 'w'), 'grid')
  if (any(c('mu', 'sigma', 'nu') %in% names(grid))) {
    stop('`grid` must not already contain mu, sigma, or nu columns.', call. = FALSE)
  }
  mu <- unname(truth$beta_mu[['(Intercept)']] + truth$beta_mu[['x']] * grid[['x']])
  sigma <- exp(unname(truth$beta_sigma[['(Intercept)']] + truth$beta_sigma[['z']] * grid[['z']]))
  nu <- unname(truth$beta_nu[['(Intercept)']] + truth$beta_nu[['w']] * grid[['w']])
  if (any(!is.finite(mu)) || any(!is.finite(nu)) || any(!is.finite(sigma) | sigma <= 0)) {
    stop('`grid` and `truth` must produce finite mu and nu and finite positive sigma.', call. = FALSE)
  }
  data.frame(grid, mu = mu, sigma = sigma, nu = nu, stringsAsFactors = FALSE)
}
