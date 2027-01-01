phase18_ordinal_summary_numeric <- function(x, size = NULL, finite = TRUE) {
  is.numeric(x) && !is.object(x) && is.null(dim(x)) &&
    (is.null(size) || length(x) == size) && (!finite || all(is.finite(x)))
}

phase18_ordinal_summary_count <- function(x, minimum = 1L) {
  phase18_ordinal_summary_numeric(x, 1L) && x >= minimum &&
    x <= .Machine$integer.max && x == floor(x)
}

phase18_ordinal_summary_metadata <- function(cell_id, replicate, elapsed, warnings) {
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be one non-empty character string or NA_character_.', call. = FALSE)
  }
  missing_number <- function(x) {
    phase18_ordinal_summary_numeric(x, 1L, FALSE) && is.na(x) && !is.nan(x)
  }
  if (!missing_number(replicate) && !phase18_ordinal_summary_count(replicate)) {
    stop('`replicate` must be one positive integer or NA_integer_.', call. = FALSE)
  }
  if (!missing_number(elapsed) &&
      (!phase18_ordinal_summary_numeric(elapsed, 1L) || elapsed < 0)) {
    stop('`elapsed` must be one non-negative finite number or NA_real_.', call. = FALSE)
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop('`warnings` must be a character vector without missing values.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_ordinal_summary_truth <- function(truth) {
  if (is.data.frame(truth)) truth <- attr(truth, 'truth', exact = TRUE)
  if (!is.list(truth) || is.data.frame(truth) || !is.null(dim(truth)) ||
      anyDuplicated(names(truth)) || !identical(truth[['surface']], 'ordinal_fixed_effect')) {
    stop('`truth` must be an ordinal fixed-effect truth object.', call. = FALSE)
  }
  if (!identical(truth[['family']], 'cumulative_logit')) {
    stop('`truth$family` must be cumulative_logit.', call. = FALSE)
  }
  k <- truth[['n_category']]
  if (!phase18_ordinal_summary_count(k, 3L)) {
    stop('`truth$n_category` must be one integer of at least 3.', call. = FALSE)
  }
  pattern <- truth[['cutpoint_pattern']]
  if (!is.character(pattern) || !is.null(dim(pattern)) || length(pattern) != 1L ||
      !pattern %in% c('balanced', 'close')) {
    stop('`truth$cutpoint_pattern` must be balanced or close.', call. = FALSE)
  }
  beta <- truth[['beta_mu']]
  if (!phase18_ordinal_summary_numeric(beta, 1L) || !identical(names(beta), 'x')) {
    stop('`truth$beta_mu` must be one finite numeric slope named x.', call. = FALSE)
  }
  cuts <- truth[['cutpoints']]
  labels <- names(cuts)
  if (!phase18_ordinal_summary_numeric(cuts, k - 1L) || any(diff(cuts) <= 0) ||
      is.null(labels) || anyNA(labels) || any(!nzchar(trimws(labels))) || anyDuplicated(labels)) {
    stop('`truth$cutpoints` must contain n_category - 1 uniquely named, finite, strictly increasing cutpoints.', call. = FALSE)
  }
  if ('levels' %in% names(truth)) {
    levels <- truth[['levels']]
    if (!is.character(levels) || !is.null(dim(levels)) || length(levels) != k ||
        anyNA(levels) || any(!nzchar(trimws(levels))) || anyDuplicated(levels) ||
        !identical(labels, paste(levels[-k], levels[-1L], sep = '|'))) {
      stop('`truth$levels` must be unique labels consistent with the cutpoints.', call. = FALSE)
    }
  }
  if ('n' %in% names(truth) && !phase18_ordinal_summary_count(truth[['n']])) {
    stop('`truth$n` must be one positive integer.', call. = FALSE)
  }
  truth
}

phase18_summarise_ordinal_fe_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  if (missing(truth)) {
    stop('`truth` must be an ordinal fixed-effect truth object.', call. = FALSE)
  }
  truth <- phase18_ordinal_summary_truth(truth)
  phase18_ordinal_summary_metadata(cell_id, replicate, elapsed, warnings)
  if (missing(fit) || !is.list(fit) || is.data.frame(fit) || !is.null(dim(fit)) ||
      !inherits(fit, 'drmTMB')) {
    stop('`fit` must be an ordinal drmTMB fit.', call. = FALSE)
  }
  ordinal <- fit[['ordinal']]
  if (!is.list(ordinal) || is.data.frame(ordinal)) {
    stop('`fit$ordinal` must contain named cutpoints.', call. = FALSE)
  }
  cuts <- ordinal[['cutpoints']]
  cutpoint_truth <- truth[['cutpoints']]
  if (!phase18_ordinal_summary_numeric(cuts, length(cutpoint_truth)) ||
      !identical(names(cuts), names(cutpoint_truth)) || any(diff(cuts) <= 0)) {
    stop('`fit$ordinal$cutpoints` must be finite, strictly increasing and named consistently with truth.', call. = FALSE)
  }
  opt <- fit[['opt']]
  sdr <- fit[['sdr']]
  if (!is.list(opt) || !phase18_ordinal_summary_numeric(opt[['convergence']], 1L) ||
      opt[['convergence']] != floor(opt[['convergence']])) {
    stop('`fit` must contain a finite integer opt$convergence code.', call. = FALSE)
  }
  if (!is.null(sdr) && (!is.list(sdr) ||
      (!is.null(sdr[['pdHess']]) && (!is.logical(sdr[['pdHess']]) ||
       !is.null(dim(sdr[['pdHess']])) || length(sdr[['pdHess']]) != 1L)))) {
    stop('`fit` must contain a scalar logical sdr$pdHess flag when available.', call. = FALSE)
  }
  mu_truth <- truth[['beta_mu']]
  coefficients <- tryCatch(stats::coef(fit, dpar = 'mu'), error = function(e) NULL)
  if (!phase18_ordinal_summary_numeric(coefficients, finite = FALSE) ||
      anyNA(names(coefficients)) || anyDuplicated(names(coefficients)) ||
      !'x' %in% names(coefficients)) {
    stop('`fit` must provide a named numeric x estimate.', call. = FALSE)
  }
  mu_estimate <- coefficients[names(mu_truth)]
  mu_estimate[!is.finite(mu_estimate)] <- NA_real_
  names(mu_estimate) <- paste0('mu:', names(mu_estimate))
  names(mu_truth) <- names(mu_estimate)
  mu_se <- phase18_ordinal_fe_fixed_effect_se(fit, names(mu_estimate))
  cutpoint_estimate <- cuts[names(cutpoint_truth)]
  names(cutpoint_estimate) <- paste0('cutpoint:', names(cutpoint_estimate))
  names(cutpoint_truth) <- names(cutpoint_estimate)
  estimate <- c(mu_estimate, cutpoint_estimate)
  truth_value <- c(mu_truth, cutpoint_truth)
  std_error <- c(mu_se, rep(NA_real_, length(cutpoint_estimate)))
  parameter_class <- c(rep('fixef', length(mu_estimate)), rep('cutpoint', length(cutpoint_estimate)))
  nobs <- tryCatch(stats::nobs(fit), error = function(e) NULL)
  if (!phase18_ordinal_summary_count(nobs)) {
    stop('`fit` must provide a positive integer nobs.', call. = FALSE)
  }
  data.frame(
    surface = 'ordinal_fixed_effect', family = truth[['family']],
    n_category = truth[['n_category']], cutpoint_pattern = truth[['cutpoint_pattern']],
    cell_id = cell_id, replicate = replicate, parameter = names(estimate),
    parameter_class = parameter_class, truth = unname(truth_value),
    estimate = unname(estimate), std.error = unname(std_error),
    error = unname(estimate - truth_value),
    converged = isTRUE(opt[['convergence']] == 0), pdHess = isTRUE(sdr[['pdHess']]),
    nobs = nobs, elapsed = elapsed, warning_count = length(warnings),
    warnings = paste(warnings, collapse = ' | '), min_cutpoint_gap = min(diff(cuts)),
    cutpoints_ordered = isTRUE(all(diff(cuts) > 0)), stringsAsFactors = FALSE
  )
}

phase18_ordinal_fe_fixed_effect_se <- function(fit, parameter) {
  if (missing(fit) || !is.list(fit) || is.data.frame(fit) || !is.null(dim(fit)) ||
      !inherits(fit, 'drmTMB')) {
    stop('`fit` must be a drmTMB fit.', call. = FALSE)
  }
  if (missing(parameter) || !is.character(parameter) || !is.null(dim(parameter)) ||
      !length(parameter) || anyNA(parameter) || any(!nzchar(trimws(parameter)))) {
    stop('`parameter` must be a non-empty character vector of parameter names.', call. = FALSE)
  }
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  coefficients <- tryCatch(summary(fit)[['coefficients']], error = function(e) NULL)
  if ((!is.data.frame(coefficients) && !is.matrix(coefficients)) ||
      is.null(rownames(coefficients)) || anyDuplicated(rownames(coefficients)) ||
      sum(colnames(coefficients) %in% 'std_error') != 1L) return(out)
  se <- coefficients[, 'std_error', drop = TRUE]
  if (!phase18_ordinal_summary_numeric(se, nrow(coefficients), FALSE)) return(out)
  value <- se[match(parameter, rownames(coefficients))]
  ok <- is.finite(value) & value >= 0
  out[ok] <- value[ok]
  out
}
