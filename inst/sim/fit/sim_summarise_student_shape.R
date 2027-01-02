if (!exists('phase18_w13_num', mode = 'function', inherits = TRUE)) {
  (function(target_env) {
    guard <- 'phase18_wave13b_guards.R'
    local_path <- character()
    for (frame in rev(sys.frames())) {
      for (key in c('ofile', 'file')) {
        p <- tryCatch(frame[[key]], error = function(e) NULL)
        if (is.character(p) && length(p) == 1L && !is.na(p) && nzchar(p)) {
          local_path <- c(local_path, file.path(dirname(p), '..', 'R', guard))
        }
      }
    }
    paths <- c(local_path, file.path('inst', 'sim', 'R', guard),
      file.path('..', '..', 'inst', 'sim', 'R', guard),
      system.file('sim', 'R', guard, package = 'drmTMB'))
    found <- paths[file.exists(paths)]
    if (!length(found)) stop('Cannot locate ', guard, ' in the simulation source tree or installed drmTMB package.', call. = FALSE)
    sys.source(found[[1L]], envir = target_env)
  })(environment())
}

phase18_summarise_student_shape_fit <- function(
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
  data <- truth
  truth <- phase18_w13_truth(data, 'student_shape')
  phase18_w13_text(profile_parameters, 'profile_parameters', TRUE, TRUE)
  if (anyDuplicated(profile_parameters)) stop('`profile_parameters` must be unique.', call. = FALSE)
  phase18_w13_num(profile_level, 'profile_level')
  phase18_w13_num(bootstrap_level, 'bootstrap_level')
  if (profile_level <= 0 || profile_level >= 1) stop('`profile_level` must be in (0, 1).', call. = FALSE)
  if (bootstrap_level <= 0 || bootstrap_level >= 1) stop('`bootstrap_level` must be in (0, 1).', call. = FALSE)
  phase18_w13_list(profile_args, 'profile_args')
  if (is.object(profile_args)) stop('`profile_args` must be a plain list.', call. = FALSE)
  if (length(profile_args)) phase18_w13_names(profile_args, 'profile_args', TRUE)
  if ('ystep' %in% names(profile_args)) {
    phase18_w13_num(profile_args[['ystep']], 'profile_args$ystep')
    phase18_w13_positive(profile_args[['ystep']], 'profile_args$ystep')
  }
  phase18_w13_int(bootstrap_nsim, 'bootstrap_nsim', minimum = 0L)
  if (!is.null(bootstrap_seed)) phase18_w13_int(bootstrap_seed, 'bootstrap_seed', minimum = 0L)
  phase18_w13_int(bootstrap_cores, 'bootstrap_cores')
  phase18_w13_text(bootstrap_backend, 'bootstrap_backend')
  if (!bootstrap_backend %in% c('none', 'multicore', 'snow', 'psock', 'serial', 'parallel', 'fork', 'auto')) stop('Invalid `bootstrap_backend`.', call. = FALSE)
  if (bootstrap_nsim > 0L) phase18_student_shape_validate_data(data)
  out <- phase18_w13_summary(fit, truth, cell_id, replicate, elapsed, warnings)
  if (length(profile_parameters)) {
    if (!all(profile_parameters %in% out$parameter)) stop('Unknown `profile_parameters`.', call. = FALSE)
    out <- phase18_profile_interval_columns(out, fit = fit, parameters = profile_parameters,
      conf.level = profile_level, interval_scale = 'formula_coefficient', profile_args = profile_args)
  }
  out <- phase18_bootstrap_interval_columns(out, fit = fit,
    statistic_fun = phase18_student_shape_bootstrap_statistic,
    refit_fun = phase18_student_shape_bootstrap_refit(data), nsim = bootstrap_nsim,
    conf.level = bootstrap_level, seed = bootstrap_seed, interval_scale = 'formula_coefficient',
    cores = bootstrap_cores, backend = bootstrap_backend)
  phase18_student_shape_attach_status(out, fit)
}

phase18_student_shape_bootstrap_statistic <- function(fit) {
  phase18_w13_list(fit, 'fit')
  c(phase18_w13_coef(fit, 'mu', c('(Intercept)', 'x')),
    phase18_w13_coef(fit, 'sigma', c('(Intercept)', 'z')),
    phase18_w13_coef(fit, 'nu', c('(Intercept)', 'w')))
}

phase18_student_shape_validate_data <- function(data) {
  if (!is.data.frame(data) || !nrow(data)) stop('`data` must be a non-empty data frame.', call. = FALSE)
  phase18_w13_names(data, 'data', TRUE)
  for (nm in c('x', 'z', 'w')) phase18_w13_num(data[[nm]], paste0('data$', nm), nrow(data))
  invisible(data)
}

phase18_student_shape_bootstrap_refit <- function(data) {
  force(data)
  if (is.data.frame(data)) phase18_student_shape_validate_data(data)
  function(fit, simulations, index) {
    phase18_student_shape_validate_data(data)
    phase18_w13_int(index, 'index')
    if (typeof(simulations) != 'list') stop('`simulations` must be a list or data frame.', call. = FALSE)
    phase18_w13_names(simulations, 'simulations', TRUE)
    y <- simulations[[paste0('sim_', index)]]
    phase18_w13_num(y, 'simulated response', nrow(data))
    data$y <- y
    drmTMB(bf(y ~ x, sigma ~ z, nu ~ w), family = student(), data = data)
  }
}

phase18_student_shape_fixed_effect_se <- function(fit, parameter) {
  phase18_w13_se(fit, parameter)
}

phase18_student_shape_attach_status <- function(summary, fit) {
  if (!is.data.frame(summary) || !nrow(summary)) stop('`summary` must be a non-empty data frame.', call. = FALSE)
  phase18_w13_names(summary, 'summary', TRUE)
  diagnostics <- tryCatch(check_drm(fit), error = function(e) NULL)
  summary$fit_diagnostic_status <- 'unavailable'
  summary$fit_diagnostic_message <- NA_character_
  summary$student_nu_status <- 'unavailable'
  summary$student_nu_value <- NA_character_
  summary$student_nu_message <- NA_character_
  if (!phase18_student_shape_valid_diagnostics(diagnostics)) return(summary)
  nu <- phase18_student_shape_diagnostic_row(diagnostics, 'student_nu')
  fit_rows <- diagnostics[diagnostics[['check']] %in% c('hessian_positive_definite',
    'standard_errors_finite', 'positive_scale', 'student_nu'), , drop = FALSE]
  summary$student_nu_status <- nu$status
  summary$student_nu_value <- nu$value
  summary$student_nu_message <- nu$message
  summary$fit_diagnostic_status <- phase18_student_shape_diagnostic_rollup(fit_rows[['status']])
  summary$fit_diagnostic_message <- phase18_student_shape_diagnostic_message(fit_rows)
  summary
}

phase18_student_shape_valid_diagnostics <- function(diagnostics) {
  required <- c('check', 'status', 'message')
  if (!is.data.frame(diagnostics) || anyDuplicated(names(diagnostics)) ||
      !all(required %in% names(diagnostics))) return(FALSE)
  for (nm in required) {
    x <- diagnostics[[nm]]
    if (!(is.character(x) || is.factor(x)) || !is.null(dim(x)) || length(x) != nrow(diagnostics)) return(FALSE)
  }
  if (anyNA(diagnostics[['check']]) || any(!nzchar(as.character(diagnostics[['check']])))) return(FALSE)
  if ('value' %in% names(diagnostics)) {
    x <- diagnostics[['value']]
    if (!is.atomic(x) || !is.null(dim(x)) || length(x) != nrow(diagnostics)) return(FALSE)
  }
  TRUE
}

phase18_student_shape_diagnostic_row <- function(diagnostics, check) {
  phase18_w13_text(check, 'check')
  if (!phase18_student_shape_valid_diagnostics(diagnostics)) stop('Malformed `diagnostics`.', call. = FALSE)
  row <- diagnostics[diagnostics[['check']] == check, , drop = FALSE]
  if (!nrow(row)) return(list(status = 'missing', value = NA_character_, message = paste(check, 'row missing')))
  value <- if ('value' %in% names(row)) as.character(row[['value']][[1L]]) else NA_character_
  list(status = as.character(row[['status']][[1L]]), value = value, message = as.character(row[['message']][[1L]]))
}

phase18_student_shape_diagnostic_rollup <- function(status) {
  if (!(is.character(status) || is.factor(status)) || !is.null(dim(status))) stop('`status` must be a character vector.', call. = FALSE)
  status <- as.character(status)
  if (!length(status) || all(is.na(status))) return('unavailable')
  for (level in c('error', 'warning', 'note')) if (level %in% status) return(level)
  if (all(status == 'ok', na.rm = TRUE)) 'ok' else 'unavailable'
}

phase18_student_shape_diagnostic_message <- function(diagnostics) {
  if (!phase18_student_shape_valid_diagnostics(diagnostics)) stop('Malformed `diagnostics`.', call. = FALSE)
  if (!nrow(diagnostics)) return('Selected fit-level diagnostics are unavailable.')
  flagged <- diagnostics[diagnostics[['status']] %in% c('error', 'warning', 'note'), , drop = FALSE]
  if (!nrow(flagged)) {
    if (phase18_student_shape_diagnostic_rollup(diagnostics[['status']]) != 'ok') return('Selected fit-level diagnostics are unavailable.')
    return('Selected fit-level diagnostics are ok.')
  }
  paste(paste(flagged[['check']], flagged[['message']], sep = ': '), collapse = ' | ')
}

phase18_student_shape_grid_truth <- function(truth, grid) {
  truth <- phase18_w13_truth(truth, 'student_shape')
  if (!is.data.frame(grid) || !nrow(grid)) stop('`grid` must be a non-empty data frame.', call. = FALSE)
  phase18_w13_names(grid, 'grid', TRUE)
  required <- c('x', 'z', 'w')
  missing <- setdiff(required, names(grid))
  if (length(missing)) stop('`grid` must contain ', paste(missing, collapse = ', '), '.', call. = FALSE)
  if (any(c('mu', 'sigma', 'eta_nu', 'nu') %in% names(grid))) stop('`grid` contains reserved output names.', call. = FALSE)
  for (nm in required) phase18_w13_num(grid[[nm]], paste0('grid$', nm), nrow(grid))
  mu <- unname(truth$beta_mu[['(Intercept)']] + truth$beta_mu[['x']] * grid$x)
  sigma <- exp(unname(truth$beta_sigma[['(Intercept)']] + truth$beta_sigma[['z']] * grid$z))
  eta_nu <- unname(truth$beta_nu[['(Intercept)']] + truth$beta_nu[['w']] * grid$w)
  nu <- 2 + exp(eta_nu)
  phase18_w13_num(mu, 'mu', nrow(grid))
  phase18_w13_positive(sigma, 'sigma')
  phase18_w13_positive(nu, 'nu', 2)
  data.frame(grid, mu = mu, sigma = sigma, eta_nu = eta_nu, nu = nu, stringsAsFactors = FALSE)
}
