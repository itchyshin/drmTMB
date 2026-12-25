phase18_w13_names <- function(x, name, required = FALSE) {
  nm <- names(x)
  if ((required && is.null(nm)) || (!is.null(nm) &&
      (anyNA(nm) || any(!nzchar(trimws(nm))) || anyDuplicated(nm)))) {
    stop('`', name, '` must have unique, non-empty names.', call. = FALSE)
  }
  invisible(x)
}

phase18_w13_num <- function(x, name, size = 1L, finite = TRUE) {
  if (!typeof(x) %in% c('integer', 'double') || is.object(x) ||
      !is.null(dim(x)) || !length(x) || (!is.null(size) && length(x) != size) ||
      (finite && any(!is.finite(x)))) {
    stop('`', name, '` must be ', if (is.null(size)) 'a non-empty' else if (size == 1L) 'one' else paste('a length-', size, sep = ''),
         if (finite) ' finite' else '', ' numeric vector without a class or dimensions.', call. = FALSE)
  }
  phase18_w13_names(x, name)
  invisible(x)
}

phase18_w13_int <- function(x, name, many = FALSE, minimum = 1L) {
  phase18_w13_num(x, name, if (many) NULL else 1L)
  if (any(x != floor(x) | x < minimum | x > .Machine$integer.max)) {
    stop('`', name, '` must contain ', if (minimum == 1L) 'positive' else 'non-negative', ' whole numbers in integer range.', call. = FALSE)
  }
  invisible(x)
}

phase18_w13_text <- function(x, name, many = FALSE, empty = FALSE) {
  if (!is.character(x) || is.object(x) || !is.null(dim(x)) ||
      (!many && length(x) != 1L) || (!empty && !length(x)) || anyNA(x) ||
      any(!nzchar(trimws(x)))) {
    stop('`', name, '` must contain non-empty character strings.', call. = FALSE)
  }
  phase18_w13_names(x, name)
  invisible(x)
}

phase18_w13_flag <- function(x, name, allow_na = FALSE) {
  if (!is.logical(x) || is.object(x) || !is.null(dim(x)) || length(x) != 1L ||
      (!allow_na && is.na(x))) stop('`', name, '` must be one logical value.', call. = FALSE)
  invisible(x)
}

phase18_w13_missing <- function(x) {
  !is.object(x) && is.null(dim(x)) && length(x) == 1L &&
    typeof(x) %in% c('integer', 'double', 'logical', 'character') && is.na(x) && !is.nan(x)
}

phase18_w13_metadata <- function(cell_id, replicate, seed = NULL, elapsed = NA_real_, warnings = character()) {
  if (!(phase18_w13_missing(cell_id) && typeof(cell_id) %in% c('logical', 'character'))) phase18_w13_text(cell_id, 'cell_id')
  if (!(phase18_w13_missing(replicate) && typeof(replicate) %in% c('logical', 'integer', 'double'))) phase18_w13_int(replicate, 'replicate')
  if (!is.null(seed)) phase18_w13_int(seed, 'seed', minimum = 1L)
  if (!(phase18_w13_missing(elapsed) && typeof(elapsed) %in% c('logical', 'integer', 'double'))) {
    phase18_w13_num(elapsed, 'elapsed')
    if (elapsed < 0) stop('`elapsed` must be non-negative.', call. = FALSE)
  }
  phase18_w13_text(warnings, 'warnings', TRUE, TRUE)
  invisible(NULL)
}

phase18_w13_rho <- function(x, name, many = FALSE) {
  phase18_w13_num(x, name, if (many) NULL else 1L)
  if (any(abs(x) > 1)) stop('`', name, '` must be a correlation in [-1, 1].', call. = FALSE)
  if (exists('assert_phase18_correlation', mode = 'function', inherits = TRUE)) {
    for (v in x) assert_phase18_correlation(v, name)
  }
  invisible(x)
}

phase18_w13_beta <- function(x, terms, name) {
  phase18_w13_num(x, name, length(terms))
  phase18_w13_names(x, name, TRUE)
  if (!setequal(names(x), terms)) stop('`', name, '` must be named ', paste(terms, collapse = ', '), '.', call. = FALSE)
  x[terms]
}

phase18_w13_positive <- function(x, name, lower = 0) {
  phase18_w13_num(x, name, NULL)
  if (any(x <= lower)) stop('`', name, '` must be finite and greater than ', lower, '.', call. = FALSE)
  invisible(x)
}

phase18_w13_fraction <- function(x, name = 'target_zero_fraction') {
  if (phase18_w13_missing(x) && typeof(x) %in% c('logical', 'integer', 'double')) return(invisible(x))
  phase18_w13_num(x, name)
  if (x < 0 || x > 1) stop('`', name, '` must be in [0, 1].', call. = FALSE)
  invisible(x)
}

phase18_w13_regime <- function(x) {
  if (phase18_w13_missing(x) && typeof(x) %in% c('logical', 'character')) return(invisible(x))
  phase18_w13_text(x, 'zero_regime')
  if (!x %in% c('low', 'high')) stop('`zero_regime` must be low or high.', call. = FALSE)
  invisible(x)
}

phase18_w13_list <- function(x, name) {
  if (typeof(x) != 'list' || is.data.frame(x) || !is.null(dim(x))) stop('`', name, '` must be a list, not a data frame.', call. = FALSE)
  phase18_w13_names(x, name)
  invisible(x)
}

phase18_w13_truth <- function(data, surface) {
  truth <- if (is.data.frame(data)) attr(data, 'truth', exact = TRUE) else data
  label <- switch(surface, positive_continuous_fixed_effect = 'positive-continuous fixed-effect', tweedie_fixed_effect = 'Tweedie fixed-effect', student_shape = 'Student-t shape')
  if (typeof(truth) != 'list' || is.data.frame(truth) || !is.null(dim(truth)) || !identical(truth[['surface']], surface)) {
    stop('`truth` must be a ', label, ' truth object.', call. = FALSE)
  }
  phase18_w13_names(truth, 'truth', TRUE)
  phase18_w13_beta(truth[['beta_mu']], c('(Intercept)', 'x'), 'truth$beta_mu')
  phase18_w13_beta(truth[['beta_sigma']], c('(Intercept)', 'z'), 'truth$beta_sigma')
  if (surface == 'student_shape') phase18_w13_beta(truth[['beta_nu']], c('(Intercept)', 'w'), 'truth$beta_nu')
  if (surface == 'positive_continuous_fixed_effect') {
    phase18_w13_text(truth[['family']], 'truth$family')
    if (!truth[['family']] %in% c('lognormal', 'gamma')) stop('Invalid `truth$family`.', call. = FALSE)
  }
  if (surface == 'tweedie_fixed_effect') {
    phase18_w13_beta(truth[['beta_nu']], '(Intercept)', 'truth$beta_nu')
    phase18_w13_num(truth[['power']], 'truth$power')
    if (truth[['power']] <= 1 || truth[['power']] >= 2) stop('`truth$power` must be in (1, 2).', call. = FALSE)
    phase18_w13_fraction(truth[['target_zero_fraction']])
    phase18_w13_regime(truth[['zero_regime']])
    phase18_w13_num(truth[['sigma_baseline']], 'truth$sigma_baseline')
    phase18_w13_positive(truth[['sigma_baseline']], 'truth$sigma_baseline')
  }
  rho <- if (surface == 'student_shape') 'rho_xw' else 'rho_xz'
  if (surface == 'tweedie_fixed_effect' || rho %in% names(truth)) phase18_w13_rho(truth[[rho]], paste0('truth$', rho))
  if (surface == 'tweedie_fixed_effect' || 'n' %in% names(truth)) phase18_w13_int(truth[['n']], 'truth$n')
  if (is.data.frame(data)) {
    phase18_w13_names(data, 'truth data', TRUE)
    if (!nrow(data) || ('n' %in% names(truth) && nrow(data) != truth[['n']])) stop('`truth` data must have the expected number of rows.', call. = FALSE)
    if ('y' %in% names(data) || surface == 'tweedie_fixed_effect') {
      phase18_w13_num(data[['y']], 'truth$y', nrow(data))
      if (surface == 'tweedie_fixed_effect' && any(data[['y']] < 0)) stop('`truth$y` must be non-negative.', call. = FALSE)
      if (surface == 'positive_continuous_fixed_effect' && any(data[['y']] <= 0)) stop('`truth$y` must be positive.', call. = FALSE)
    }
  }
  truth
}

phase18_w13_coef <- function(fit, dpar, terms = NULL) {
  x <- stats::coef(fit, dpar = dpar)
  label <- paste0('coef(fit, dpar = ', dpar, ')')
  phase18_w13_num(x, label, NULL, FALSE)
  phase18_w13_names(x, label, TRUE)
  if (!is.null(terms)) {
    if (!all(terms %in% names(x))) stop('Missing required coefficient in `', label, '`.', call. = FALSE)
    x <- x[terms]
  }
  x[!is.finite(x)] <- NA_real_
  names(x) <- paste0(dpar, ':', names(x))
  x
}

phase18_w13_se <- function(fit, parameter) {
  phase18_w13_text(parameter, 'parameter', TRUE)
  if (anyDuplicated(parameter)) stop('`parameter` must be unique.', call. = FALSE)
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  tab <- tryCatch(summary(fit)[['coefficients']], error = function(e) NULL)
  if (!is.data.frame(tab) && !is.list(tab)) return(out)
  if (anyDuplicated(names(tab)) || !'std_error' %in% names(tab)) return(out)
  rn <- row.names(tab)
  se <- tab[['std_error']]
  if (is.null(rn) || anyNA(rn) || anyDuplicated(rn) || any(!nzchar(rn)) ||
      !typeof(se) %in% c('integer', 'double') || is.object(se) || !is.null(dim(se)) || length(se) != length(rn)) return(out)
  value <- se[match(parameter, rn)]
  ok <- is.finite(value) & value >= 0
  out[ok] <- value[ok]
  out
}

phase18_w13_summary <- function(fit, truth, cell_id, replicate, elapsed, warnings) {
  phase18_w13_metadata(cell_id, replicate, elapsed = elapsed, warnings = warnings)
  phase18_w13_list(fit, 'fit')
  opt <- fit[['opt']]
  phase18_w13_list(opt, 'fit$opt')
  convergence <- opt[['convergence']]
  phase18_w13_num(convergence, 'fit$opt$convergence')
  if (convergence != trunc(convergence)) stop('`fit$opt$convergence` must be a whole number.', call. = FALSE)
  sdr <- fit[['sdr']]
  pd <- NULL
  if (!is.null(sdr)) {
    phase18_w13_list(sdr, 'fit$sdr')
    pd <- sdr[['pdHess']]
    if (!is.null(pd)) phase18_w13_flag(pd, 'fit$sdr$pdHess', TRUE)
  }
  n <- stats::nobs(fit)
  phase18_w13_int(n, 'nobs(fit)')
  parts <- if (truth[['surface']] == 'positive_continuous_fixed_effect') c('mu', 'sigma') else c('mu', 'sigma', 'nu')
  values <- estimates <- list()
  for (p in parts) {
    v <- truth[[paste0('beta_', p)]]
    estimates[[p]] <- phase18_w13_coef(fit, p, names(v))
    names(v) <- paste0(p, ':', names(v))
    values[[p]] <- v
  }
  value <- do.call(c, unname(values))
  estimate <- do.call(c, unname(estimates))
  error <- as.double(estimate) - as.double(value)
  error[!is.finite(error)] <- NA_real_
  data.frame(surface = truth[['surface']], cell_id = cell_id, replicate = replicate,
    parameter = names(value), truth = unname(value), estimate = unname(estimate),
    std.error = unname(phase18_w13_se(fit, names(value))), error = error,
    converged = isTRUE(convergence == 0), pdHess = isTRUE(pd), nobs = n,
    elapsed = elapsed, warning_count = length(warnings), warnings = paste(warnings, collapse = ' | '),
    stringsAsFactors = FALSE, row.names = NULL)
}
