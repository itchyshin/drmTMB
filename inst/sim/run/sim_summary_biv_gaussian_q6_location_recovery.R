phase18_validate_biv_gaussian_q6_location_recovery_inputs <- function(
  conditions, n_rep, master_seed, result_dir, overwrite, by, wald_level,
  cores, backend
) {
  positive_integer <- function(x, name) {
    if (!is.numeric(x) || !is.null(dim(x)) || length(x) != 1L ||
        !is.finite(x) || x <= 0 || x > .Machine$integer.max ||
        x != floor(x)) {
      stop('`', name, '` must be one finite positive integer.', call. = FALSE)
    }
  }
  positive_integer(n_rep, 'n_rep')
  positive_integer(master_seed, 'master_seed')
  positive_integer(cores, 'cores')
  if (!is.logical(overwrite) || !is.null(dim(overwrite)) ||
      length(overwrite) != 1L || is.na(overwrite)) {
    stop('`overwrite` must be TRUE or FALSE.', call. = FALSE)
  }
  if (!is.numeric(wald_level) || !is.null(dim(wald_level)) ||
      length(wald_level) != 1L || !is.finite(wald_level) ||
      wald_level <= 0 || wald_level >= 1) {
    stop('`wald_level` must be one finite number strictly between 0 and 1.',
         call. = FALSE)
  }
  if (!is.character(backend) || !is.null(dim(backend)) ||
      length(backend) != 1L || is.na(backend) || !nzchar(trimws(backend))) {
    stop('`backend` must be one non-empty string.', call. = FALSE)
  }
  if (!is.null(by) && (!is.character(by) || !is.null(dim(by)) ||
      !length(by) || anyNA(by) || any(!nzchar(trimws(by))) ||
      anyDuplicated(by))) {
    stop('`by` must be NULL or distinct non-empty column names.', call. = FALSE)
  }
  if (!is.null(result_dir)) {
    if (!is.character(result_dir) || !is.null(dim(result_dir)) ||
        length(result_dir) != 1L || is.na(result_dir) ||
        !nzchar(trimws(result_dir))) {
      stop('`result_dir` must be NULL or one non-empty path string.',
           call. = FALSE)
    }
    link <- Sys.readlink(result_dir)
    if (!dir.exists(result_dir) && (file.exists(result_dir) ||
        (!is.na(link) && nzchar(link)))) {
      stop('`result_dir` must be a directory or a new directory path.',
           call. = FALSE)
    }
  }
  if (!is.data.frame(conditions) || !nrow(conditions) || !ncol(conditions) ||
      anyNA(names(conditions)) || any(!nzchar(trimws(names(conditions)))) ||
      anyDuplicated(names(conditions))) {
    stop('`conditions` must be a non-empty data frame with distinct column names.',
         call. = FALSE)
  }
  missing_columns <- setdiff(c('n_id', 'n_each'), names(conditions))
  if (length(missing_columns)) {
    stop('`conditions` is missing required columns: ',
         paste(missing_columns, collapse = ', '), '.', call. = FALSE)
  }
  for (name in c('n_id', 'n_each')) {
    x <- conditions[[name]]
    if (!is.numeric(x) || !is.null(dim(x)) || length(x) != nrow(conditions) ||
        any(!is.finite(x)) || any(x <= 0) || any(x > .Machine$integer.max) ||
        any(x != floor(x))) {
      stop('`conditions$', name, '` must contain finite positive integers.',
           call. = FALSE)
    }
  }
  if ('condition_id' %in% names(conditions)) {
    id <- conditions[['condition_id']]
    if (!is.atomic(id) || !is.null(dim(id)) || length(id) != nrow(conditions) ||
        anyNA(id) || any(!nzchar(trimws(as.character(id)))) ||
        (is.numeric(id) && any(!is.finite(id))) || anyDuplicated(id)) {
      stop('`conditions$condition_id` must contain distinct non-missing IDs.',
           call. = FALSE)
    }
  }
  invisible(NULL)
}

phase18_validate_biv_gaussian_q6_location_recovery_run <- function(run) {
  if (!is.list(run) || is.data.frame(run) ||
      !all(c('summary', 'results') %in% names(run)) ||
      anyDuplicated(names(run))) {
    stop('The q6 recovery run must contain `summary` and `results`.',
         call. = FALSE)
  }
  x <- run[['summary']]
  if (!is.data.frame(x)) {
    stop('The q6 recovery run `summary` must be a data frame.', call. = FALSE)
  }
  if (!nrow(x)) {
    stop('The bivariate Gaussian q6 location recovery run produced no summaries.',
         call. = FALSE)
  }
  if (anyNA(names(x)) || any(!nzchar(trimws(names(x)))) ||
      anyDuplicated(names(x))) {
    stop('The q6 recovery summary must have distinct non-empty column names.',
         call. = FALSE)
  }
  missing_columns <- setdiff(c('parameter', 'truth', 'estimate'), names(x))
  if (length(missing_columns)) {
    stop('The q6 recovery summary is missing required columns: ',
         paste(missing_columns, collapse = ', '), '.', call. = FALSE)
  }
  parameter <- x[['parameter']]
  if ((!is.character(parameter) && !is.factor(parameter)) ||
      !is.null(dim(parameter)) || anyNA(parameter) ||
      any(!nzchar(trimws(as.character(parameter))))) {
    stop('The q6 recovery summary `parameter` must contain non-empty names.',
         call. = FALSE)
  }
  # Failed fits and derived endpoints may legitimately have missing estimates
  # or standard errors. Never discard those rows or turn missing SEs into zero.
  for (name in intersect(c('truth', 'estimate', 'std_error', 'std.error', 'se'),
                         names(x))) {
    value <- x[[name]]
    if (!is.null(dim(value)) || length(value) != nrow(x) ||
        (!is.numeric(value) && !(is.logical(value) && all(is.na(value)))) ||
        any(is.infinite(value)) ||
        (name == 'truth' && anyNA(value)) ||
        (name %in% c('std_error', 'std.error', 'se') &&
         any(value < 0, na.rm = TRUE))) {
      stop('Invalid numeric values in q6 recovery summary `', name, '`.',
           call. = FALSE)
    }
  }
  results <- run[['results']]
  if (!is.list(results) || !length(results) ||
      (is.data.frame(results) && (!nrow(results) || anyNA(names(results)) ||
       any(!nzchar(trimws(names(results)))) || anyDuplicated(names(results))))) {
    stop('The q6 recovery run `results` must be a non-empty result collection.',
         call. = FALSE)
  }
  invisible(NULL)
}

phase18_summarise_biv_gaussian_q6_location_recovery <- function(
  conditions = phase18_biv_gaussian_q6_location_conditions(
    n_id = 72L,
    n_each = 5L
  ),
  n_rep = 50L,
  master_seed = 20260630L,
  result_dir = NULL,
  overwrite = FALSE,
  by = NULL,
  wald_level = 0.95,
  cores = 1L,
  backend = "none"
) {
  phase18_validate_biv_gaussian_q6_location_recovery_inputs(
    conditions, n_rep, master_seed, result_dir, overwrite, by, wald_level,
    cores, backend
  )
  run <- phase18_run_biv_gaussian_q6_location_smoke(
    conditions = conditions,
    n_rep = n_rep,
    master_seed = master_seed,
    result_dir = result_dir,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
  phase18_validate_biv_gaussian_q6_location_recovery_run(run)
  if (is.null(by)) {
    by <- phase18_default_summary_groups(run$summary)
  }
  if (!is.character(by) || !is.null(dim(by)) || anyNA(by) ||
      any(!nzchar(trimws(by))) || anyDuplicated(by) ||
      !all(by %in% names(run$summary))) {
    stop('`by` must name distinct columns in the q6 recovery summary.',
         call. = FALSE)
  }

  aggregate <- phase18_aggregate_parameters(run$summary, by = by)
  mcse <- phase18_aggregate_error_mcse(run$summary, by = by)
  keys <- c(by, 'n_replicate')
  if (!is.data.frame(aggregate) || !nrow(aggregate) ||
      !is.data.frame(mcse) || !all(keys %in% names(aggregate)) ||
      !all(keys %in% names(mcse)) || anyDuplicated(names(aggregate)) ||
      anyDuplicated(names(mcse)) || anyDuplicated(mcse[keys])) {
    stop('Invalid or empty q6 recovery aggregate or MCSE table.', call. = FALSE)
  }
  aggregate <- merge(
    aggregate,
    mcse,
    by = keys,
    all.x = TRUE,
    sort = FALSE
  )
  manifest <- phase18_result_manifest(run$results)
  failures <- phase18_result_failures(run$results)

  # Only endpoints with standard errors can contribute Wald coverage. The
  # six location SDs and fifteen derived correlations remain interval-unavailable.
  wald_intervals <- phase18_add_wald_intervals(
    run$summary,
    conf.level = wald_level,
    interval_scale = "formula_coefficient"
  )
  wald_coverage <- phase18_summarise_interval_coverage(
    wald_intervals,
    by = by
  )
  profile_intervals <- phase18_optional_intervals_from_columns(
    run$summary,
    prefix = "profile",
    parameters = character()
  )
  bootstrap_intervals <- data.frame()
  interval_evidence <- phase18_interval_evidence_table(
    wald_intervals,
    profile_intervals,
    bootstrap_intervals
  )
  interval_failures <- phase18_interval_failures(interval_evidence)
  interval_diagnostics <- phase18_optional_interval_diagnostics(
    interval_evidence,
    by = unique(c(by, "interval_method"))
  )

  list(
    surface = "biv_gaussian_q6_location_recovery",
    run = run,
    aggregate = aggregate,
    replicates = run$summary,
    manifest = manifest,
    failures = failures,
    wald_intervals = wald_intervals,
    wald_coverage = wald_coverage,
    interval_evidence = interval_evidence,
    interval_diagnostics = interval_diagnostics,
    interval_failures = interval_failures
  )
}
