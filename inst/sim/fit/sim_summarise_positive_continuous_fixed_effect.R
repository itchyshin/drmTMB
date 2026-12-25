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

phase18_summarise_positive_continuous_fe_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  truth <- phase18_w13_truth(truth, 'positive_continuous_fixed_effect')
  out <- phase18_w13_summary(fit, truth, cell_id, replicate, elapsed, warnings)
  out$family <- truth[['family']]
  out[c('surface', 'family', 'cell_id', 'replicate', 'parameter', 'truth', 'estimate',
    'std.error', 'error', 'converged', 'pdHess', 'nobs', 'elapsed', 'warning_count', 'warnings')]
}

phase18_positive_continuous_fe_fixed_effect_se <- function(fit, parameter) {
  phase18_w13_se(fit, parameter)
}
