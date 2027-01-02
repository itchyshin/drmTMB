# ADEMP validators are local to this script so it can be sourced without the runner.
.p18a_stop <- function(...) stop(..., call. = FALSE)

.p18a_plain <- function(x, types) {
  typeof(x) %in% types && !is.object(x) && is.null(dim(x))
}

.p18a_text <- function(x, name, scalar = FALSE, empty = FALSE) {
  if (!.p18a_plain(x, 'character') || (!empty && !length(x)) ||
      (scalar && length(x) != 1L) || anyNA(x) || any(!nzchar(trimws(x)))) {
    .p18a_stop('`', name, '` must be ', if (scalar) 'one non-empty string.' else 'a non-empty character vector.')
  }
  invisible(x)
}

.p18a_names <- function(x, name) {
  n <- names(x)
  if (is.null(n) || anyNA(n) || any(!nzchar(trimws(n))) || anyDuplicated(n)) {
    .p18a_stop('`', name, '` must have unique non-empty names; duplicate names are not allowed.')
  }
}

.p18a_frame <- function(x, name, required, nonempty = TRUE) {
  if (!is.data.frame(x) || (nonempty && !nrow(x))) {
    .p18a_stop('`', name, '` must be a ', if (nonempty) 'non-empty ' else '', 'data frame.')
  }
  if (ncol(x)) .p18a_names(x, name)
  missing <- setdiff(required, names(x))
  if (length(missing)) .p18a_stop('`', name, '` is missing ', paste(missing, collapse = ', '), '.')
  if (any(vapply(x, NROW, integer(1)) != nrow(x))) .p18a_stop('`', name, '` has invalid column dimensions.')
  invisible(x)
}

.p18a_integer <- function(x, name, scalar = TRUE) {
  if (!.p18a_plain(x, c('integer', 'double')) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x)) || any(x < 1) ||
      any(x > .Machine$integer.max) || any(x != floor(x))) {
    .p18a_stop('`', name, '` must be a positive whole number within the integer range.')
  }
  invisible(x)
}

.p18a_metric <- function(x, name, nonnegative = FALSE, logical_na = FALSE) {
  if (logical_na && .p18a_plain(x, 'logical') && all(is.na(x))) return(invisible(x))
  if (!.p18a_plain(x, c('integer', 'double')) || any(is.nan(x)) || any(is.infinite(x)) ||
      (nonnegative && any(x < 0, na.rm = TRUE))) {
    .p18a_stop('`', name, '` must contain ', if (nonnegative) 'non-negative ' else '', 'finite numeric values or NA.')
  }
  invisible(x)
}

# Pilot intervals may be unbounded. Keep infinities for ordering and diagnostic
# accounting, without allowing them in ordinary replicate metrics.
.p18a_interval_bound <- function(x, name) {
  if (.p18a_plain(x, 'logical') && all(is.na(x))) return(invisible(x))
  if (!.p18a_plain(x, c('integer', 'double')) || any(is.nan(x))) {
    .p18a_stop('`', name, '` must contain numeric values (including infinite bounds) or NA, not NaN.')
  }
  invisible(x)
}

.p18a_axes <- list(dimension = c('q1', 'q2', 'q4'),
                   structured_type = c('phylo', 'spatial', 'animal', 'relmat'),
                   matrix_condition = c('well_conditioned', 'stress'),
                   signal_strength = c('weak', 'moderate'),
                   boundary_proximity = c('interior', 'near_boundary'))
.p18a_fit <- c('ok', 'error', 'nonconverged', 'boundary', 'not_run')
.p18a_interval <- c('finite', 'unavailable', 'nonfinite', 'not_evaluated', 'not_applicable')

.p18a_check_axes <- function(x, name) {
  for (key in intersect(names(.p18a_axes), names(x))) {
    phase18_structured_re_ademp_match_choices(x[[key]], .p18a_axes[[key]], paste0(name, '$', key))
  }
}

phase18_structured_re_ademp_conditions <- function(
  dimensions = c('q1', 'q2', 'q4'),
  structured_type = c('phylo', 'spatial', 'animal', 'relmat'),
  matrix_condition = c('well_conditioned', 'stress'),
  signal_strength = c('weak', 'moderate'),
  boundary_proximity = c('interior', 'near_boundary')
) {
  values <- list(dimension = dimensions, structured_type = structured_type,
                 matrix_condition = matrix_condition, signal_strength = signal_strength,
                 boundary_proximity = boundary_proximity)
  for (key in names(values)) {
    values[[key]] <- phase18_structured_re_ademp_match_choices(
      values[[key]], .p18a_axes[[key]], if (key == 'dimension') 'dimensions' else key)
  }
  out <- expand.grid(values, stringsAsFactors = FALSE)
  out$endpoint_axes <- unname(c(q1 = 'mu;sigma', q2 = 'mu1;mu2', q4 = 'mu1;mu2;sigma1;sigma2')[out$dimension])
  out$estimator <- 'ML'
  out$native_route <- 'native_tmb'
  out$bridge_route <- 'not_dispatched'
  out$dgp_label <- paste('gaussian', out$dimension, out$structured_type, out$matrix_condition, sep = '_')
  out$estimand_set <- unname(c(q1 = 'fixed_effects;structured_sd',
    q2 = 'fixed_effects;structured_sd;mean_mean_covariance',
    q4 = 'fixed_effects;direct_structured_sd;derived_correlations')[out$dimension])
  out$failed_fit_policy <- 'all_replicates_in_denominator'
  out$interval_policy <- ifelse(out$dimension == 'q4',
    'direct_and_derived_intervals_unavailable_until_calibrated', 'intervals_unavailable_until_calibrated')
  out$coverage_claim <- 'none'
  ord <- do.call(order, lapply(names(.p18a_axes), function(key) match(out[[key]], .p18a_axes[[key]])))
  out <- out[ord, , drop = FALSE]
  row.names(out) <- NULL
  out
}

phase18_structured_re_ademp_registry <- function(
  conditions = NULL,
  n_rep = 500L,
  master_seed = 20260622L,
  ...
) {
  .p18a_integer(n_rep, 'n_rep')
  .p18a_integer(master_seed, 'master_seed')
  if (is.null(conditions)) conditions <- phase18_structured_re_ademp_conditions(...)
  .p18a_frame(conditions, 'conditions', c('dimension', 'structured_type'))
  .p18a_check_axes(conditions, 'conditions')
  for (key in names(conditions)) {
    value <- conditions[[key]]
    if (!.p18a_plain(value, c('integer', 'double', 'character', 'logical')) || anyNA(value) ||
        (is.numeric(value) && any(!is.finite(value))) || (is.character(value) && any(!nzchar(trimws(value))))) {
      .p18a_stop('Invalid `conditions$', key, '` column.')
    }
  }
  if (anyDuplicated(conditions)) .p18a_stop('Duplicate rows in `conditions`.')
  if (as.double(nrow(conditions)) * n_rep > .Machine$integer.max) .p18a_stop('`n_rep` produces too many registry tasks.')
  phase18_cell_registry(surface = 'structured_re_ademp', conditions = conditions,
                        n_rep = n_rep, master_seed = master_seed)
}

phase18_structured_re_ademp_mcse_n <- function(level = 0.95, target_mcse = 0.01) {
  phase18_structured_re_ademp_assert_probability(level, 'level')
  phase18_structured_re_ademp_assert_positive_number(target_mcse, 'target_mcse')
  n_rep <- level * (1 - level) / target_mcse^2
  if (!is.finite(n_rep) || n_rep > .Machine$integer.max) {
    .p18a_stop('`target_mcse` requires an n_rep outside the integer range.')
  }
  as.integer(max(1, ceiling(n_rep - sqrt(.Machine$double.eps))))
}

phase18_structured_re_ademp_mcse_policy <- function(
  level = 0.95,
  target_mcse = 0.01,
  planned_n_rep = NULL
) {
  required_n <- phase18_structured_re_ademp_mcse_n(level, target_mcse)
  if (is.null(planned_n_rep)) planned_n_rep <- max(500L, required_n)
  .p18a_integer(planned_n_rep, 'planned_n_rep')
  data.frame(level = level, target_mcse = target_mcse, required_n_rep = required_n,
             planned_n_rep = as.integer(planned_n_rep),
             planned_mcse = sqrt(level * (1 - level) / planned_n_rep),
             failed_fit_policy = 'all_replicates_in_denominator',
             interval_policy = 'unavailable_intervals_remain_in_denominator',
             claim_boundary = 'no_coverage_claim_until_calibrated_grid_passes',
             stringsAsFactors = FALSE)
}

phase18_structured_re_ademp_accounting_template <- function() {
  data.frame(cell_id = character(), replicate = integer(), dimension = character(),
             structured_type = character(), fit_status = character(), interval_status = character(),
             covered = logical(), estimate = double(), truth = double(), elapsed = double(),
             artifact_grain = character(), stringsAsFactors = FALSE)
}

.p18a_registry_index <- function(registry) {
  if (!.p18a_plain(registry, 'list') || !all(c('cells', 'seeds') %in% names(registry))) {
    .p18a_stop('`registry` must contain `cells` and `seeds`.')
  }
  .p18a_names(registry, 'registry')
  cells <- registry[['cells']]
  seeds <- registry[['seeds']]
  .p18a_frame(cells, 'registry$cells', c('cell_id', 'dimension', 'structured_type'))
  .p18a_frame(seeds, 'registry$seeds', c('cell_id', 'replicate'))
  .p18a_text(cells$cell_id, 'registry$cells$cell_id')
  .p18a_text(seeds$cell_id, 'registry$seeds$cell_id')
  if (anyDuplicated(cells$cell_id)) .p18a_stop('`registry$cells$cell_id` must be unique.')
  .p18a_check_axes(cells, 'registry$cells')
  .p18a_integer(seeds$replicate, 'registry$seeds$replicate', FALSE)
  if ('seed' %in% names(seeds)) .p18a_integer(seeds$seed, 'registry$seeds$seed', FALSE)
  if (anyDuplicated(seeds[c('cell_id', 'replicate')])) .p18a_stop('Duplicate cell_id and replicate in `registry$seeds`.')
  index <- match(seeds$cell_id, cells$cell_id)
  if (anyNA(index)) .p18a_stop('`registry$seeds$cell_id` must match `registry$cells$cell_id`.')
  if ('cell_index' %in% names(seeds)) {
    .p18a_integer(seeds$cell_index, 'registry$seeds$cell_index', FALSE)
    if (any(seeds$cell_index != index)) .p18a_stop('`registry$seeds$cell_index` must match cell_id.')
  }
  index
}

phase18_structured_re_ademp_mock_replicates <- function(
  registry,
  fit_status = 'not_run',
  interval_status = 'not_evaluated'
) {
  cell_index <- .p18a_registry_index(registry)
  cells <- registry$cells
  seeds <- registry$seeds
  phase18_structured_re_ademp_validate_statuses(fit_status, .p18a_fit, 'fit_status')
  phase18_structured_re_ademp_validate_statuses(interval_status, .p18a_interval, 'interval_status')
  n <- nrow(seeds)
  data.frame(cell_id = seeds$cell_id, replicate = seeds$replicate,
             dimension = cells$dimension[cell_index], structured_type = cells$structured_type[cell_index],
             fit_status = rep(fit_status, length.out = n), interval_status = rep(interval_status, length.out = n),
             covered = rep(NA, n), estimate = rep(NA_real_, n), truth = rep(NA_real_, n),
             elapsed = rep(NA_real_, n), artifact_grain = 'replicate', stringsAsFactors = FALSE)
}

phase18_structured_re_ademp_pilot_summary <- function(
  registry,
  replicates = NULL,
  by = c('cell_id', 'dimension')
) {
  if (is.null(replicates)) {
    replicates <- phase18_structured_re_ademp_mock_replicates(registry)
  } else if (!missing(registry) && !is.null(registry)) {
    .p18a_registry_index(registry)
  }
  denominators <- phase18_structured_re_ademp_denominators(replicates, by)
  list(replicates = replicates, denominators = denominators,
       claim_boundary = 'pilot adapter only; no coverage claim')
}

.p18a_policy <- function(policy) {
  if (!is.data.frame(policy) || nrow(policy) != 1L) .p18a_stop('`policy` must be a one-row data frame.')
  .p18a_frame(policy, 'policy', c('target_mcse', 'planned_n_rep'))
  phase18_structured_re_ademp_assert_positive_number(policy$target_mcse, 'policy$target_mcse')
  .p18a_integer(policy$planned_n_rep, 'policy$planned_n_rep')
  if ('level' %in% names(policy)) phase18_structured_re_ademp_assert_probability(policy$level, 'policy$level')
  if ('required_n_rep' %in% names(policy)) .p18a_integer(policy$required_n_rep, 'policy$required_n_rep')
  if ('planned_mcse' %in% names(policy)) phase18_structured_re_ademp_assert_positive_number(policy$planned_mcse, 'policy$planned_mcse')
  for (key in intersect(c('failed_fit_policy', 'interval_policy', 'claim_boundary'), names(policy))) {
    .p18a_text(policy[[key]], paste0('policy$', key), TRUE)
  }
  invisible(policy)
}

# Integer-coded group labels avoid collisions when character values contain dots.
.p18a_groups <- function(x, by) {
  codes <- lapply(x[by], function(value) {
    f <- factor(value)
    sprintf(paste0('%0', nchar(nlevels(f)), 'd'), as.integer(f))
  })
  key <- do.call(paste, c(unname(codes), list(sep = ':')))
  split(seq_len(nrow(x)), key)
}

phase18_structured_re_ademp_calibration_gate <- function(
  replicates,
  policy = phase18_structured_re_ademp_mcse_policy(),
  by = c('cell_id', 'dimension')
) {
  .p18a_policy(policy)
  gate <- phase18_structured_re_ademp_denominators(replicates, by)
  groups <- .p18a_groups(replicates, by)
  gate$n_fit_not_run <- unname(vapply(groups, function(i) sum(replicates$fit_status[i] == 'not_run'), integer(1)))
  gate$n_interval_not_evaluated <- unname(vapply(groups, function(i) sum(replicates$interval_status[i] == 'not_evaluated'), integer(1)))
  target_mcse <- policy$target_mcse[[1L]]
  planned_n_rep <- policy$planned_n_rep[[1L]]
  gate$planned_n_rep <- planned_n_rep
  gate$target_mcse <- target_mcse
  gate$replicate_count_met <- gate$n_total >= planned_n_rep
  gate$interval_evaluation_complete <- gate$n_interval_not_evaluated == 0L
  gate$mcse_met <- !is.na(gate$coverage_mcse) & gate$coverage_mcse <= target_mcse
  reasons <- Map(function(n_total, n_not_run, n_not_evaluated, coverage_mcse, n_finite) {
    out <- character()
    if (n_total < planned_n_rep) out <- c(out, 'planned_n_rep_not_met')
    if (n_not_run > 0L) out <- c(out, 'fit_rows_not_run')
    if (n_not_evaluated > 0L) out <- c(out, 'interval_rows_not_evaluated')
    if (n_finite == 0L) out <- c(out, 'no_finite_intervals')
    if (is.na(coverage_mcse) || coverage_mcse > target_mcse) out <- c(out, 'coverage_mcse_unavailable_or_above_target')
    if (!length(out)) 'none' else paste(out, collapse = ';')
  }, gate$n_total, gate$n_fit_not_run, gate$n_interval_not_evaluated, gate$coverage_mcse, gate$n_interval_finite)
  gate$blocked_reasons <- unlist(reasons, use.names = FALSE)
  gate$gate_status <- ifelse(gate$blocked_reasons == 'none', 'eligible_for_review', 'blocked')
  gate$claim_boundary <- 'calibration gate only; no coverage claim'
  gate
}

phase18_structured_re_ademp_denominators <- function(
  replicates,
  by = c('cell_id', 'dimension')
) {
  .p18a_frame(replicates, 'replicates', c('cell_id', 'replicate', 'fit_status', 'interval_status'))
  .p18a_text(by, 'by')
  if (anyDuplicated(by)) .p18a_stop('`by` must contain unique column names.')
  missing_by <- setdiff(by, names(replicates))
  if (length(missing_by)) .p18a_stop('`by` contains unknown columns: ', paste(missing_by, collapse = ', '))
  reserved <- c('n_total', 'n_fit_ok', 'n_failed_fit', 'n_interval_finite', 'n_interval_unavailable',
                'coverage_denominator', 'coverage_numerator', 'coverage_rate', 'coverage_mcse',
                'failed_fit_policy', 'interval_policy', 'artifact_grain', 'n_fit_not_run',
                'n_interval_not_evaluated', 'planned_n_rep', 'target_mcse', 'replicate_count_met',
                'interval_evaluation_complete', 'mcse_met', 'blocked_reasons', 'gate_status', 'claim_boundary')
  if (any(by %in% reserved)) .p18a_stop('`by` conflicts with aggregate output columns.')
  for (key in by) {
    value <- replicates[[key]]
    if (!.p18a_plain(value, c('character', 'integer', 'double', 'logical')) || anyNA(value) ||
        (is.numeric(value) && any(!is.finite(value))) || (is.character(value) && any(!nzchar(trimws(value))))) {
      .p18a_stop('Invalid `by` grouping column: ', key)
    }
  }
  .p18a_text(replicates$cell_id, 'replicates$cell_id')
  .p18a_integer(replicates$replicate, 'replicates$replicate', FALSE)
  .p18a_check_axes(replicates, 'replicates')
  if (anyDuplicated(replicates[unique(c('cell_id', 'replicate', by))])) {
    .p18a_stop('Duplicate cell_id and replicate rows in `replicates`.')
  }
  phase18_structured_re_ademp_validate_statuses(replicates$fit_status, .p18a_fit, 'fit_status')
  phase18_structured_re_ademp_validate_statuses(replicates$interval_status, .p18a_interval, 'interval_status')
  if (!'covered' %in% names(replicates)) replicates$covered <- NA
  if (!.p18a_plain(replicates$covered, 'logical')) .p18a_stop('`covered` must be logical when present.')
  for (key in intersect(c('estimate', 'truth', 'elapsed'), names(replicates))) {
    .p18a_metric(replicates[[key]], key, key == 'elapsed', TRUE)
  }
  if ('artifact_grain' %in% names(replicates)) {
    .p18a_text(replicates$artifact_grain, 'artifact_grain')
    if (any(replicates$artifact_grain != 'replicate')) .p18a_stop('`artifact_grain` must be replicate.')
  }
  groups <- .p18a_groups(replicates, by)
  rows <- lapply(groups, function(i) {
    x <- replicates[i, , drop = FALSE]
    n_total <- nrow(x)
    coverage_numerator <- if (all(is.na(x$covered))) NA_integer_ else sum(!is.na(x$covered) & x$covered)
    coverage_rate <- if (is.na(coverage_numerator)) NA_real_ else coverage_numerator / n_total
    coverage_mcse <- if (is.na(coverage_rate)) NA_real_ else sqrt(coverage_rate * (1 - coverage_rate) / n_total)
    data.frame(x[1L, by, drop = FALSE], n_total = n_total,
               n_fit_ok = sum(x$fit_status == 'ok'), n_failed_fit = sum(x$fit_status != 'ok'),
               n_interval_finite = sum(x$interval_status == 'finite'),
               n_interval_unavailable = sum(x$interval_status != 'finite'),
               coverage_denominator = n_total, coverage_numerator = coverage_numerator,
               coverage_rate = coverage_rate, coverage_mcse = coverage_mcse,
               failed_fit_policy = 'all_replicates_in_denominator',
               interval_policy = 'unavailable_intervals_remain_in_denominator',
               artifact_grain = 'aggregate', stringsAsFactors = FALSE, check.names = FALSE)
  })
  out <- do.call(rbind, unname(rows))
  row.names(out) <- NULL
  out
}

phase18_structured_re_q4_interval_diagnostic_plan <- function(
  level = 0.95,
  target_mcse = 0.01,
  planned_n_rep = NULL
) {
  policy <- phase18_structured_re_ademp_mcse_policy(level, target_mcse, planned_n_rep)
  planned_n_rep <- policy$planned_n_rep[[1L]]
  mcse_label <- paste0('coverage_mcse<=', format(policy$target_mcse[[1L]]))
  denominator_fields <- paste(c('coverage_denominator', 'n_total', 'n_fit_ok', 'n_failed_fit',
    'n_interval_finite', 'n_interval_unavailable', 'coverage_mcse'), collapse = ';')
  direct_axes <- c('mu1', 'mu2', 'sigma1', 'sigma2')
  direct_rows <- data.frame(
    diagnostic_id = paste0('q4_interval_diagnostic_sd_', direct_axes),
    slice_id = 'SR150', target = 'gaussian_q4_phylo', target_kind = 'direct_sd',
    axis_pair = direct_axes, direct_sd_target = paste0('sd_', direct_axes),
    derived_correlation_target = 'not_applicable', interval_methods = 'wald;profile;bootstrap',
    required_fit_evidence = paste0('converged_pdhess_true_replicates>=', planned_n_rep),
    required_interval_evidence = paste0('finite_direct_sd_intervals_by_method;', mcse_label),
    denominator_fields = denominator_fields,
    current_blocker = 'pilot_has_zero_converged_q4_rows_and_zero_finite_intervals',
    status = 'planned', evidence_url = 'docs/dev-log/after-task/2026-06-23-q4-interval-diagnostic-plan.md',
    claim_boundary = paste('Q4 interval diagnostic plan only;',
      'no q4 interval reliability, interval coverage, q4 REML,', 'AI-REML, or broad bridge support is promoted.'),
    next_gate = 'Run deterministic q4 interval diagnostics before calibrated coverage wording.',
    stringsAsFactors = FALSE)
  pairs <- c('mu1_mu2', 'mu1_sigma1', 'mu1_sigma2', 'mu2_sigma1', 'mu2_sigma2', 'sigma1_sigma2')
  derived_rows <- data.frame(
    diagnostic_id = paste0('q4_interval_diagnostic_cor_', pairs),
    slice_id = 'SR150', target = 'gaussian_q4_phylo', target_kind = 'derived_correlation',
    axis_pair = pairs, direct_sd_target = 'not_direct', derived_correlation_target = paste0('cor_', pairs),
    interval_methods = 'wald;profile;bootstrap',
    required_fit_evidence = paste0('corpairs_point_reconstruction_and_converged_replicates>=', planned_n_rep),
    required_interval_evidence = paste0('finite_derived_correlation_intervals_by_method;', mcse_label),
    denominator_fields = denominator_fields,
    current_blocker = 'derived_correlation_interval_reconstruction_not_available',
    status = 'planned', evidence_url = 'docs/dev-log/after-task/2026-06-23-q4-interval-diagnostic-plan.md',
    claim_boundary = paste('Q4 derived-correlation interval diagnostic plan only;',
      'no q4 interval reliability, interval coverage, q4 REML,', 'AI-REML, or broad bridge support is promoted.'),
    next_gate = 'Bank q4 corpairs reconstruction and finite interval diagnostics before calibrated coverage wording.',
    stringsAsFactors = FALSE)
  out <- rbind(direct_rows, derived_rows)
  row.names(out) <- NULL
  out
}

phase18_structured_re_q4_interval_diagnostic_status <- function(
  pilot_rows,
  source_artifact = 'docs/dev-log/simulation-artifacts/2026-06-22-structured-coverage-unblock-pilots/tables/structured-coverage-pilot-rows.csv'
) {
  required <- c('cell', 'target', 'fit_ok', 'converged', 'pdHess', 'lower', 'upper', 'conf_status')
  .p18a_frame(pilot_rows, 'pilot_rows', required, FALSE)
  .p18a_text(source_artifact, 'source_artifact', TRUE)
  if (grepl('[[:cntrl:]]', source_artifact)) .p18a_stop('`source_artifact` must be one non-empty string.')
  for (key in c('cell', 'target')) .p18a_text(pilot_rows[[key]], paste0('pilot_rows$', key), empty = TRUE)
  for (key in c('fit_ok', 'converged', 'pdHess')) {
    value <- pilot_rows[[key]]
    if (!.p18a_plain(value, 'logical')) .p18a_stop('`pilot_rows$', key, '` must be logical.')
  }
  for (key in c('lower', 'upper')) {
    .p18a_interval_bound(pilot_rows[[key]], paste0('pilot_rows$', key))
  }
  if (any(pilot_rows$lower > pilot_rows$upper, na.rm = TRUE)) .p18a_stop('`pilot_rows$lower` must not exceed upper.')
  conf <- pilot_rows$conf_status
  if (!(.p18a_plain(conf, 'character') || (.p18a_plain(conf, 'logical') && all(is.na(conf)))) ||
      any(!is.na(conf) & !nzchar(trimws(as.character(conf))))) {
    .p18a_stop('`pilot_rows$conf_status` must contain character statuses or NA.')
  }
  plan <- phase18_structured_re_q4_interval_diagnostic_plan()
  direct_rows <- plan[plan$target_kind == 'direct_sd', , drop = FALSE]
  derived_rows <- plan[plan$target_kind == 'derived_correlation', , drop = FALSE]
  direct_status <- lapply(seq_len(nrow(direct_rows)), function(i) {
    row <- direct_rows[i, , drop = FALSE]
    target_label <- paste0('sd:mu:', row$axis_pair[[1L]], ':phylo(1 | p | species)')
    observed <- pilot_rows[pilot_rows$cell == 'q4_phylo_all_four' & pilot_rows$target == target_label, , drop = FALSE]
    finite <- is.finite(observed$lower) & is.finite(observed$upper)
    conf_status <- unique(stats::na.omit(as.character(observed$conf_status)))
    interval_status <- if (any(finite)) {
      'finite_wald_observed'
    } else if (length(conf_status)) {
      paste(conf_status, collapse = ';')
    } else 'not_evaluated'
    failure_class <- if (!nrow(observed)) {
      'no_q4_pilot_target_rows'
    } else if (any(finite)) {
      'finite_interval_observed_diagnostic_only'
    } else 'nonconverged_or_pdhess_false;no_finite_wald_intervals'
    data.frame(diagnostic_id = paste0('q4_interval_status_sd_', row$axis_pair),
      slice_id = 'SR150', target = 'gaussian_q4_phylo', target_kind = row$target_kind,
      axis_pair = row$axis_pair, direct_sd_target = row$direct_sd_target,
      derived_correlation_target = row$derived_correlation_target, source_artifact = source_artifact,
      observed_target_rows = nrow(observed), n_fit_ok = sum(observed$fit_ok, na.rm = TRUE),
      n_converged = sum(observed$converged, na.rm = TRUE), n_pdhess = sum(observed$pdHess, na.rm = TRUE),
      n_finite_intervals = sum(finite), interval_status = interval_status, failure_class = failure_class,
      interval_claim_status = 'blocked', status = 'covered',
      evidence_url = 'docs/dev-log/after-task/2026-06-23-q4-interval-diagnostic-status.md',
      claim_boundary = paste('Q4 interval diagnostic status only;',
        'no q4 interval reliability, interval coverage, q4 REML,', 'AI-REML, or broad bridge support is promoted.'),
      next_gate = 'Diagnose q4 convergence and pdHess failures before rerunning finite interval diagnostics.',
      stringsAsFactors = FALSE)
  })
  derived_status <- lapply(seq_len(nrow(derived_rows)), function(i) {
    row <- derived_rows[i, , drop = FALSE]
    data.frame(diagnostic_id = paste0('q4_interval_status_cor_', row$axis_pair),
      slice_id = 'SR150', target = 'gaussian_q4_phylo', target_kind = row$target_kind,
      axis_pair = row$axis_pair, direct_sd_target = row$direct_sd_target,
      derived_correlation_target = row$derived_correlation_target, source_artifact = source_artifact,
      observed_target_rows = 0L, n_fit_ok = 0L, n_converged = 0L, n_pdhess = 0L,
      n_finite_intervals = 0L, interval_status = 'derived_interval_not_reconstructed',
      failure_class = 'derived_correlation_interval_reconstruction_not_available',
      interval_claim_status = 'blocked', status = 'covered',
      evidence_url = 'docs/dev-log/after-task/2026-06-23-q4-interval-diagnostic-status.md',
      claim_boundary = paste('Q4 derived-correlation interval diagnostic status only;',
        'no q4 interval reliability, interval coverage, q4 REML,', 'AI-REML, or broad bridge support is promoted.'),
      next_gate = 'Implement derived-correlation interval reconstruction before calibrated coverage wording.',
      stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, c(direct_status, derived_status))
  row.names(out) <- NULL
  out
}

phase18_structured_re_ademp_match_choices <- function(x, choices, name) {
  .p18a_text(name, 'name', TRUE)
  .p18a_text(choices, 'choices')
  if (anyDuplicated(choices)) .p18a_stop('`choices` must be unique.')
  .p18a_text(x, name)
  bad <- setdiff(x, choices)
  if (length(bad)) .p18a_stop('`', name, '` contains unsupported values: ', paste(bad, collapse = ', '), '.')
  unique(x)
}

phase18_structured_re_ademp_validate_statuses <- function(values, choices, name) {
  phase18_structured_re_ademp_match_choices(values, choices, name)
  invisible(values)
}

phase18_structured_re_ademp_assert_probability <- function(x, name) {
  if (!.p18a_plain(x, c('integer', 'double')) || length(x) != 1L || !is.finite(x) || x <= 0 || x >= 1) {
    .p18a_stop('`', name, '` must be one number between 0 and 1.')
  }
  invisible(x)
}

phase18_structured_re_ademp_assert_positive_number <- function(x, name) {
  if (!.p18a_plain(x, c('integer', 'double')) || length(x) != 1L || !is.finite(x) || x <= 0) {
    .p18a_stop('`', name, '` must be one positive finite number.')
  }
  invisible(x)
}
