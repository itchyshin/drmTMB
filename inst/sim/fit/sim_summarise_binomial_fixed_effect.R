phase18_binomial_summary_numeric <- function(x, size = NULL, finite = TRUE) {
  is.numeric(x) && !is.object(x) && is.null(dim(x)) &&
    (is.null(size) || length(x) == size) && (!finite || all(is.finite(x)))
}

phase18_binomial_summary_count <- function(x) {
  phase18_binomial_summary_numeric(x, 1L) && x >= 1 &&
    x <= .Machine$integer.max && x == floor(x)
}

phase18_binomial_summary_metadata <- function(cell_id, replicate, elapsed, warnings) {
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be one non-empty character string or NA_character_.', call. = FALSE)
  }
  missing_number <- function(x) {
    phase18_binomial_summary_numeric(x, 1L, FALSE) && is.na(x) && !is.nan(x)
  }
  if (!missing_number(replicate) && !phase18_binomial_summary_count(replicate)) {
    stop('`replicate` must be one positive integer or NA_integer_.', call. = FALSE)
  }
  if (!missing_number(elapsed) &&
      (!phase18_binomial_summary_numeric(elapsed, 1L) || elapsed < 0)) {
    stop('`elapsed` must be one non-negative finite number or NA_real_.', call. = FALSE)
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop('`warnings` must be a character vector without missing values.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_binomial_summary_truth <- function(truth) {
  if (is.data.frame(truth)) truth <- attr(truth, 'truth', exact = TRUE)
  if (!is.list(truth) || is.data.frame(truth) || !is.null(dim(truth)) ||
      anyDuplicated(names(truth)) ||
      !identical(truth[['surface']], 'binomial_fixed_effect')) {
    stop('`truth` must be a binomial fixed-effect truth object.', call. = FALSE)
  }
  encoding <- truth[['encoding']]
  if (!is.character(encoding) || !is.null(dim(encoding)) || length(encoding) != 1L ||
      !encoding %in% c('binary', 'cbind')) {
    stop('`truth$encoding` must be binary or cbind.', call. = FALSE)
  }
  beta <- truth[['beta_mu']]
  if (!phase18_binomial_summary_numeric(beta, 2L) ||
      !setequal(names(beta), c('(Intercept)', 'x'))) {
    stop('`truth$beta_mu` must contain finite named (Intercept) and x coefficients.', call. = FALSE)
  }
  if ('n' %in% names(truth) && !phase18_binomial_summary_count(truth[['n']])) {
    stop('`truth$n` must be one positive integer.', call. = FALSE)
  }
  bounds <- c('trial_min', 'trial_max')
  if (any(bounds %in% names(truth))) {
    lo <- truth[['trial_min']]
    hi <- truth[['trial_max']]
    missing_bound <- function(x) {
      phase18_binomial_summary_numeric(x, 1L, FALSE) && is.na(x) && !is.nan(x)
    }
    if (!(encoding == 'binary' && missing_bound(lo) && missing_bound(hi)) &&
        (!phase18_binomial_summary_count(lo) || !phase18_binomial_summary_count(hi) || hi < lo)) {
      stop('`truth$trial_min` and `truth$trial_max` must define a positive integer range.', call. = FALSE)
    }
  }
  truth
}

phase18_summarise_binomial_fe_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  if (missing(truth)) {
    stop('`truth` must be a binomial fixed-effect truth object.', call. = FALSE)
  }
  truth <- phase18_binomial_summary_truth(truth)
  if (missing(fit)) stop('`fit` must be a binomial fixed-effect fit bundle.', call. = FALSE)
  phase18_binomial_summary_metadata(cell_id, replicate, elapsed, warnings)
  target_fit <- phase18_binomial_fe_target_fit(fit)
  glm_fit <- phase18_binomial_fe_glm_fit(fit)
  family <- glm_fit[['family']]
  if (!is.list(family) || !identical(family[['family']], 'binomial') ||
      !identical(family[['link']], 'logit')) {
    stop('`fit$glm` must use the binomial family with a logit link.', call. = FALSE)
  }
  opt <- target_fit[['opt']]
  sdr <- target_fit[['sdr']]
  if (!is.list(opt) || !phase18_binomial_summary_numeric(opt[['convergence']], 1L) ||
      opt[['convergence']] != floor(opt[['convergence']])) {
    stop('`fit` must contain a finite integer opt$convergence code.', call. = FALSE)
  }
  if (!is.null(sdr) && (!is.list(sdr) ||
      (!is.null(sdr[['pdHess']]) && (!is.logical(sdr[['pdHess']]) ||
       !is.null(dim(sdr[['pdHess']])) || length(sdr[['pdHess']]) != 1L)))) {
    stop('`fit` must contain a scalar logical sdr$pdHess flag when available.', call. = FALSE)
  }
  truth_value <- truth[['beta_mu']]
  get_estimate <- function(object, target) {
    value <- tryCatch(
      if (target) stats::coef(object, dpar = 'mu') else stats::coef(object),
      error = function(e) NULL
    )
    if (!phase18_binomial_summary_numeric(value, finite = FALSE) ||
        anyNA(names(value)) || anyDuplicated(names(value)) ||
        !all(names(truth_value) %in% names(value))) {
      stop('`fit` must provide named numeric (Intercept) and x estimates.', call. = FALSE)
    }
    value <- value[names(truth_value)]
    value[!is.finite(value)] <- NA_real_
    value
  }
  estimate <- get_estimate(target_fit, TRUE)
  glm_estimate <- get_estimate(glm_fit, FALSE)
  names(estimate) <- paste0('mu:', names(estimate))
  names(glm_estimate) <- names(estimate)
  names(truth_value) <- names(estimate)
  std_error <- phase18_binomial_fe_fixed_effect_se(target_fit, names(estimate))
  glm_std_error <- phase18_binomial_fe_glm_se(glm_fit, names(estimate))
  metric <- function(object, fun, label) {
    value <- tryCatch(fun(object), error = function(e) NULL)
    if (!is.numeric(value) || !is.null(dim(value)) || length(value) != 1L) {
      stop('`fit` must provide one numeric ', label, ' value.', call. = FALSE)
    }
    if (!is.finite(value)) return(NA_real_)
    as.numeric(value)
  }
  loglik <- metric(target_fit, stats::logLik, 'logLik')
  glm_loglik <- metric(glm_fit, stats::logLik, 'logLik')
  aic <- metric(target_fit, stats::AIC, 'AIC')
  glm_aic <- metric(glm_fit, stats::AIC, 'AIC')
  bic <- metric(target_fit, stats::BIC, 'BIC')
  glm_bic <- metric(glm_fit, stats::BIC, 'BIC')
  nobs <- tryCatch(stats::nobs(target_fit), error = function(e) NULL)
  if (!phase18_binomial_summary_count(nobs)) {
    stop('`fit` must provide a positive integer nobs.', call. = FALSE)
  }
  trials <- tryCatch(stats::weights(glm_fit, type = 'prior'), error = function(e) NULL)
  if (!phase18_binomial_summary_numeric(trials) || !length(trials) ||
      any(trials < 1 | trials != floor(trials) | trials > .Machine$integer.max)) {
    stop('`fit$glm` prior weights must be positive integer trials.', call. = FALSE)
  }
  data.frame(
    surface = 'binomial_fixed_effect', encoding = truth[['encoding']],
    cell_id = cell_id, replicate = replicate, parameter = names(estimate),
    truth = unname(truth_value), estimate = unname(estimate),
    std.error = unname(std_error), error = unname(estimate - truth_value),
    glm_estimate = unname(glm_estimate), glm_std.error = unname(glm_std_error),
    glm_error = unname(glm_estimate - truth_value),
    drmtmb_glm_diff = unname(estimate - glm_estimate),
    drmtmb_glm_se_diff = unname(std_error - glm_std_error),
    logLik = loglik, glm_logLik = glm_loglik, logLik_diff = loglik - glm_loglik,
    AIC = aic, glm_AIC = glm_aic, AIC_diff = aic - glm_aic,
    BIC = bic, glm_BIC = glm_bic, BIC_diff = bic - glm_bic,
    converged = isTRUE(opt[['convergence']] == 0),
    pdHess = isTRUE(sdr[['pdHess']]), nobs = nobs, mean_trials = mean(trials),
    elapsed = elapsed, warning_count = length(warnings),
    warnings = paste(warnings, collapse = ' | '), stringsAsFactors = FALSE
  )
}

phase18_binomial_fe_target_fit <- function(fit) {
  if (!missing(fit) && is.list(fit) && !is.data.frame(fit) && is.null(dim(fit))) {
    if (inherits(fit, 'drmTMB')) return(fit)
    target <- fit[['target']]
    if (is.list(target) && !is.data.frame(target) && is.null(dim(target)) &&
        inherits(target, 'drmTMB')) return(target)
  }
  stop('`fit` must be a drmTMB fit or a binomial fixed-effect fit bundle.', call. = FALSE)
}

phase18_binomial_fe_glm_fit <- function(fit) {
  if (!missing(fit) && is.list(fit) && !is.data.frame(fit) && is.null(dim(fit))) {
    comparator <- fit[['glm']]
    if (is.list(comparator) && !is.data.frame(comparator) && is.null(dim(comparator)) &&
        inherits(comparator, 'glm')) return(comparator)
  }
  stop('`fit` must be a binomial fixed-effect fit bundle with a `glm` comparator.', call. = FALSE)
}

phase18_binomial_fe_extract_se <- function(fit, parameter, comparator) {
  if (!is.character(parameter) || !is.null(dim(parameter)) || !length(parameter) ||
      anyNA(parameter) || any(!nzchar(trimws(parameter)))) {
    stop('`parameter` must be a non-empty character vector of parameter names.', call. = FALSE)
  }
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  coefficients <- tryCatch(summary(fit)[['coefficients']], error = function(e) NULL)
  if ((!is.data.frame(coefficients) && !is.matrix(coefficients)) ||
      is.null(rownames(coefficients)) || anyDuplicated(rownames(coefficients))) return(out)
  column <- if (comparator) 'Std. Error' else 'std_error'
  if (sum(colnames(coefficients) %in% column) != 1L) return(out)
  se <- coefficients[, column, drop = TRUE]
  if (!phase18_binomial_summary_numeric(se, nrow(coefficients), FALSE)) return(out)
  key <- if (comparator) sub('^mu:', '', parameter) else parameter
  value <- se[match(key, rownames(coefficients))]
  ok <- is.finite(value) & value >= 0
  out[ok] <- value[ok]
  out
}

phase18_binomial_fe_fixed_effect_se <- function(fit, parameter) {
  if (missing(fit) || !is.list(fit) || !inherits(fit, 'drmTMB') || is.data.frame(fit)) {
    stop('`fit` must be a drmTMB fit.', call. = FALSE)
  }
  if (missing(parameter)) stop('`parameter` is required.', call. = FALSE)
  phase18_binomial_fe_extract_se(fit, parameter, FALSE)
}

phase18_binomial_fe_glm_se <- function(fit, parameter) {
  if (missing(fit) || !is.list(fit) || !inherits(fit, 'glm') || is.data.frame(fit)) {
    stop('`fit` must be a glm fit.', call. = FALSE)
  }
  if (missing(parameter)) stop('`parameter` is required.', call. = FALSE)
  phase18_binomial_fe_extract_se(fit, parameter, TRUE)
}

phase18_binomial_fe_comparator_parity <- function(summary, by = NULL) {
  metrics <- c('drmtmb_glm_diff', 'drmtmb_glm_se_diff', 'logLik_diff', 'AIC_diff', 'BIC_diff')
  required <- c('parameter', metrics)
  if (missing(summary) || !is.data.frame(summary)) {
    stop('`summary` must be a data.frame.', call. = FALSE)
  }
  absent <- setdiff(required, names(summary))
  if (length(absent)) {
    stop('`summary` is missing required columns: ', paste(absent, collapse = ', '), '.', call. = FALSE)
  }
  if (is.null(by)) {
    by <- intersect(c('surface', 'encoding', 'cell_id', 'parameter'), names(summary))
  }
  if (!is.character(by) || !is.null(dim(by)) || !length(by) || anyNA(by) ||
      any(!nzchar(trimws(by))) || anyDuplicated(by)) {
    stop('`by` must be a non-empty character vector of unique group columns.', call. = FALSE)
  }
  absent <- setdiff(by, names(summary))
  if (length(absent)) {
    stop('`by` contains missing group columns: ', paste(absent, collapse = ', '), '.', call. = FALSE)
  }
  for (key in required) {
    if (sum(names(summary) %in% key) != 1L) {
      stop('`summary` has an ambiguous required column: ', key, '.', call. = FALSE)
    }
  }
  parameter <- summary[['parameter']]
  if ((!is.character(parameter) && !is.factor(parameter)) || !is.null(dim(parameter)) ||
      anyNA(parameter) || any(!nzchar(trimws(as.character(parameter))))) {
    stop('`summary$parameter` must contain non-missing parameter names.', call. = FALSE)
  }
  for (key in metrics) {
    column <- summary[[key]]
    if (!phase18_binomial_summary_numeric(column, nrow(summary), FALSE) &&
        !(is.logical(column) && is.null(dim(column)) && all(is.na(column)))) {
      stop('`summary$', key, '` must be a numeric vector.', call. = FALSE)
    }
  }
  # Match by name once: registry extras may repeat cell_id or other metadata.
  groups <- summary[match(by, names(summary))]
  names(groups) <- by
  for (key in by) {
    column <- groups[[key]]
    if (!is.atomic(column) || !is.null(dim(column)) || length(column) != nrow(summary)) {
      stop('`by` group column ', key, ' must be an atomic vector.', call. = FALSE)
    }
  }
  finite_stat <- function(x, fun) {
    x <- abs(as.numeric(x[is.finite(x)]))
    if (!length(x)) NA_real_ else fun(x)
  }
  make_row <- function(index) {
    size <- as.integer(length(index) > 0L)
    first <- if (size) index[1L] else integer()
    stat <- function(key, fun = max) {
      if (!size) return(numeric())
      finite_stat(summary[[key]][index], fun)
    }
    data.frame(
      groups[first, , drop = FALSE],
      n_replicate = rep.int(length(index), size),
      artifact_grain = rep.int('aggregate', size),
      comparator = rep.int('stats::glm', size),
      max_abs_coef_diff = stat('drmtmb_glm_diff'),
      mean_abs_coef_diff = stat('drmtmb_glm_diff', mean),
      max_abs_se_diff = stat('drmtmb_glm_se_diff'),
      max_abs_logLik_diff = stat('logLik_diff'),
      max_abs_AIC_diff = stat('AIC_diff'),
      max_abs_BIC_diff = stat('BIC_diff'),
      stringsAsFactors = FALSE, check.names = FALSE
    )
  }
  if (!nrow(summary)) return(make_row(integer()))
  # Integer factor codes avoid collisions between labels containing separators.
  keys <- lapply(groups, function(x) as.integer(addNA(as.factor(x), ifany = TRUE)))
  split_key <- interaction(keys, drop = TRUE, lex.order = TRUE)
  rows <- lapply(split(seq_len(nrow(summary)), split_key), make_row)
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}
