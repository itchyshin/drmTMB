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

phase18_summarise_tweedie_fe_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  data <- truth
  truth <- phase18_w13_truth(data, 'tweedie_fixed_effect')
  out <- phase18_w13_summary(fit, truth, cell_id, replicate, elapsed, warnings)
  out$n <- truth[['n']]
  out$n_used <- out$nobs
  out$target_zero_fraction <- truth[['target_zero_fraction']]
  out$observed_zero_fraction <- if (is.data.frame(data)) mean(data[['y']] == 0) else NA_real_
  out$zero_regime <- truth[['zero_regime']]
  out$power <- truth[['power']]
  prediction <- tryCatch(stats::predict(fit, dpar = 'nu'), error = function(e) NULL)
  power_estimate <- NA_real_
  if (typeof(prediction) %in% c('integer', 'double') && !is.object(prediction) &&
      is.null(dim(prediction)) && length(prediction) && all(is.finite(prediction)) &&
      all(prediction > 1 & prediction < 2) && length(unique(prediction)) == 1L) {
    power_estimate <- as.double(prediction[[1L]])
  }
  out$power_estimate <- power_estimate
  out$rho_xz <- truth[['rho_xz']]
  out$sigma_baseline <- truth[['sigma_baseline']]
  out$dpar <- sub(':.*', '', out$parameter)
  out$term <- sub('^[^:]+:', '', out$parameter)
  out[c('surface', 'cell_id', 'replicate', 'n', 'n_used', 'target_zero_fraction',
    'observed_zero_fraction', 'zero_regime', 'power', 'power_estimate', 'rho_xz',
    'sigma_baseline', 'parameter', 'dpar', 'term', 'truth', 'estimate', 'std.error',
    'error', 'converged', 'pdHess', 'nobs', 'elapsed', 'warning_count', 'warnings')]
}

phase18_tweedie_fe_fixed_effect_se <- function(fit, parameter) {
  phase18_w13_se(fit, parameter)
}
