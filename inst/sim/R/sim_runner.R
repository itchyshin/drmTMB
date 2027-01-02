# Internal validators deliberately do not coerce simulation inputs.
.p18r_stop <- function(...) stop(..., call. = FALSE)

.p18r_plain <- function(x, types) {
  typeof(x) %in% types && !is.object(x) && is.null(dim(x))
}

.p18r_text <- function(x, name, scalar = TRUE, empty = FALSE) {
  if (!.p18r_plain(x, 'character') || (scalar && length(x) != 1L) ||
      (!empty && !length(x)) || anyNA(x) || any(!nzchar(trimws(x)))) {
    .p18r_stop('`', name, '` must be ', if (scalar) 'one non-empty character string.' else 'a non-empty character vector.')
  }
  invisible(x)
}

.p18r_flag <- function(x, name) {
  if (!.p18r_plain(x, 'logical') || length(x) != 1L || is.na(x)) {
    .p18r_stop('`', name, '` must be one non-missing logical value.')
  }
  invisible(x)
}

.p18r_int <- function(x, name, scalar = TRUE, zero = FALSE) {
  if (!.p18r_plain(x, c('integer', 'double')) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x)) ||
      any(x < if (zero) 0 else 1) || any(x > .Machine$integer.max) || any(x != floor(x))) {
    .p18r_stop('`', name, '` must be ', if (zero) 'a non-negative' else 'a positive', ' whole number within the integer range.')
  }
  invisible(x)
}

.p18r_names <- function(x, name) {
  n <- names(x)
  if (is.null(n) || anyNA(n) || any(!nzchar(trimws(n))) || anyDuplicated(n)) {
    .p18r_stop('`', name, '` must have unique non-empty names; duplicate names are not allowed.')
  }
  invisible(x)
}

.p18r_list <- function(x, name, named = TRUE) {
  if (!.p18r_plain(x, 'list') || !length(x)) {
    .p18r_stop('`', name, '` must be a non-empty ', if (named) 'named ' else '', 'list.')
  }
  if (named || !is.null(names(x))) .p18r_names(x, name)
  invisible(x)
}

.p18r_frame <- function(x, name, required = character(), nonempty = FALSE) {
  if (!is.data.frame(x) || (nonempty && !nrow(x))) {
    .p18r_stop('`', name, '` must be a ', if (nonempty) 'non-empty ' else '', 'data frame.')
  }
  if (ncol(x)) .p18r_names(x, name)
  missing <- setdiff(required, names(x))
  if (length(missing)) .p18r_stop('`', name, '` is missing ', paste(missing, collapse = ', '), '.')
  if (any(vapply(x, NROW, integer(1)) != nrow(x))) .p18r_stop('`', name, '` has invalid column dimensions.')
  invisible(x)
}

.p18r_path <- function(x, name, directory = FALSE) {
  .p18r_text(x, name)
  if (grepl('[[:cntrl:]]', x)) .p18r_stop('`', name, '` must be one non-empty path string.')
  if (directory && file.exists(x) && !dir.exists(x)) .p18r_stop('`', name, '` must be a directory path.')
  invisible(x)
}

.p18r_elapsed <- function(x) {
  if (!.p18r_plain(x, c('integer', 'double')) || length(x) != 1L || !is.finite(x) || x < 0) {
    .p18r_stop('`elapsed` must be one non-negative finite number.')
  }
  x
}

.p18r_summary <- function(x) {
  if (is.null(x)) return(invisible(x))
  .p18r_frame(x, 'summary')
  if ('artifact_grain' %in% names(x)) .p18r_text(x[['artifact_grain']], 'summary$artifact_grain', FALSE, TRUE)
  invisible(x)
}

.p18r_safe_id <- function(cell_id) {
  .p18r_text(cell_id, 'cell_id')
  id <- gsub('[^A-Za-z0-9_.-]+', '_', cell_id)
  if (id %in% c('.', '..')) .p18r_stop('`cell_id` must form a safe result path.')
  id
}

phase18_run_replicate <- function(
  cell,
  seed_row,
  dgp_fun,
  fit_fun,
  summarise_fun,
  result_dir = NULL,
  overwrite = FALSE
) {
  phase18_assert_one_row_data_frame(cell, 'cell')
  phase18_assert_one_row_data_frame(seed_row, 'seed_row')
  phase18_assert_function(dgp_fun, 'dgp_fun')
  phase18_assert_function(fit_fun, 'fit_fun')
  phase18_assert_function(summarise_fun, 'summarise_fun')
  .p18r_flag(overwrite, 'overwrite')
  cell_id <- phase18_extract_id(cell, 'cell')
  seed_cell_id <- phase18_extract_id(seed_row, 'seed_row')
  if (!identical(cell_id, seed_cell_id)) .p18r_stop('`cell` and `seed_row` must refer to the same `cell_id`.')
  .p18r_frame(seed_row, 'seed_row', c('replicate', 'seed'))
  .p18r_int(seed_row[['replicate']], 'replicate')
  .p18r_int(seed_row[['seed']], 'seed')
  if ('cell_index' %in% names(seed_row)) .p18r_int(seed_row[['cell_index']], 'cell_index')
  replicate <- seed_row[['replicate']][[1L]]
  seed <- seed_row[['seed']][[1L]]
  result_path <- NULL
  if (!is.null(result_dir)) {
    result_path <- phase18_result_path(result_dir, cell_id, replicate)
    if (dir.exists(result_path)) .p18r_stop('`result_path` must not be a directory.')
    if (file.exists(result_path) && !overwrite) {
      result <- phase18_read_result_file(result_path)
      if (!identical(unname(result$cell_id), unname(cell_id)) ||
          !identical(as.double(result$replicate), as.double(replicate)) ||
          !identical(as.double(result$seed), as.double(seed))) {
        .p18r_stop('Cached result does not match cell_id, replicate and seed.')
      }
      result$source_path <- NULL
      result$skipped <- TRUE
      return(result)
    }
  }
  warnings <- character()
  summary <- NULL
  status <- 'ok'
  error <- NULL
  started <- proc.time()[['elapsed']]
  elapsed <- function() .p18r_elapsed(proc.time()[['elapsed']] - started)
  own <- c('drmTMB_convergence_warning', 'drmTMB_clamp_active_warning',
           'drmTMB_scale_spread_warning', 'drmTMB_nonfinite_objective_warning')
  withCallingHandlers(
    tryCatch({
      data <- dgp_fun(cell = cell, seed = seed, cell_id = cell_id, replicate = replicate)
      fit <- fit_fun(data = data, cell = cell)
      value <- summarise_fun(fit = fit, truth = data, cell_id = cell_id,
                             replicate = replicate, elapsed = elapsed(), warnings = warnings)
      .p18r_summary(value)
      summary <- value
    }, error = function(e) {
      status <<- 'error'
      error <<- conditionMessage(e)
    }),
    warning = function(w) {
      if (!inherits(w, own)) warnings <<- c(warnings, conditionMessage(w))
      tryInvokeRestart('muffleWarning')
    }
  )
  result <- list(cell_id = cell_id, replicate = replicate, seed = seed,
                 status = status, summary = summary, warnings = warnings,
                 error = error, elapsed = elapsed(), skipped = FALSE,
                 session = utils::sessionInfo())
  if (!is.null(result_path)) {
    .p18r_mkdir(dirname(result_path), 'result_dir')
    saveRDS(result, result_path)
  }
  result
}

phase18_run_replicates <- function(
  cells,
  seeds,
  dgp_fun,
  fit_fun,
  summarise_fun = NULL,
  summarise_fun_factory = NULL,
  result_dir = NULL,
  overwrite = FALSE,
  cores = 1L,
  backend = 'none'
) {
  .p18r_frame(cells, 'cells', 'cell_id', TRUE)
  .p18r_frame(seeds, 'seeds', nonempty = TRUE)
  missing_seed <- setdiff(c('cell_id', 'cell_index', 'replicate', 'seed'), names(seeds))
  if (length(missing_seed)) .p18r_stop('`seeds` must contain ', paste(missing_seed, collapse = ', '), '.')
  .p18r_flag(overwrite, 'overwrite')
  if (!is.null(result_dir)) .p18r_path(result_dir, 'result_dir', TRUE)
  .p18r_text(cells[['cell_id']], 'cells$cell_id', FALSE)
  .p18r_text(seeds[['cell_id']], 'seeds$cell_id', FALSE)
  if (anyDuplicated(cells$cell_id)) .p18r_stop('`cells$cell_id` must be unique.')
  for (key in c('cell_index', 'replicate', 'seed')) .p18r_int(seeds[[key]], paste0('seeds$', key), FALSE)
  if (any(seeds$cell_index > nrow(cells))) .p18r_stop('`seeds$cell_index` must refer to a row in `cells`.')
  if (any(cells$cell_id[seeds$cell_index] != seeds$cell_id)) {
    .p18r_stop('`cell` and `seed_row` must refer to the same `cell_id`.')
  }
  if (anyDuplicated(seeds[c('cell_id', 'replicate')])) .p18r_stop('Duplicate cell_id and replicate tasks in `seeds`.')
  if (!is.null(result_dir)) {
    ids <- unique(seeds$cell_id)
    safe <- vapply(ids, .p18r_safe_id, character(1), USE.NAMES = FALSE)
    if (anyDuplicated(safe)) .p18r_stop('Duplicate result paths after sanitizing `cell_id`.')
  }
  phase18_assert_function(dgp_fun, 'dgp_fun')
  phase18_assert_function(fit_fun, 'fit_fun')
  if (is.null(summarise_fun_factory)) {
    phase18_assert_function(summarise_fun, 'summarise_fun')
  } else {
    phase18_assert_function(summarise_fun_factory, 'summarise_fun_factory')
  }
  plan <- phase18_runner_parallel_plan(nrow(seeds), cores, backend)
  worker <- function(i) {
    seed_row <- seeds[i, , drop = FALSE]
    cell <- cells[seed_row$cell_index[[1L]], , drop = FALSE]
    fun <- phase18_runner_summarise_fun(summarise_fun, summarise_fun_factory, cell, seed_row)
    phase18_run_replicate(cell, seed_row, dgp_fun, fit_fun, fun, result_dir, overwrite)
  }
  results <- phase18_runner_lapply(seq_len(nrow(seeds)), worker, plan)
  names(results) <- paste(seeds$cell_id, sprintf('rep%04d', seeds$replicate), sep = ':')
  attr(results, 'phase18_parallel') <- plan
  results
}

phase18_runner_summarise_fun <- function(summarise_fun, summarise_fun_factory, cell, seed_row) {
  if (is.null(summarise_fun_factory)) {
    phase18_assert_function(summarise_fun, 'summarise_fun')
    return(summarise_fun)
  }
  phase18_assert_function(summarise_fun_factory, 'summarise_fun_factory')
  out <- summarise_fun_factory(cell = cell, seed_row = seed_row)
  phase18_assert_function(out, 'summarise_fun_factory()')
  out
}

phase18_result_path <- function(result_dir, cell_id, replicate) {
  .p18r_path(result_dir, 'result_dir', TRUE)
  safe_cell_id <- .p18r_safe_id(cell_id)
  .p18r_int(replicate, 'replicate')
  file.path(result_dir, safe_cell_id, sprintf('replicate_%04d.rds', replicate))
}

phase18_read_result_dir <- function(result_dir, pattern = '[.]rds$') {
  .p18r_path(result_dir, 'result_dir')
  if (!dir.exists(result_dir)) .p18r_stop('`result_dir` must be an existing directory.')
  .p18r_text(pattern, 'pattern')
  paths <- tryCatch(sort(list.files(result_dir, pattern = pattern, recursive = TRUE, full.names = TRUE)),
                    error = function(e) .p18r_stop('Invalid `pattern`: ', conditionMessage(e)))
  if (!length(paths)) .p18r_stop('`result_dir` does not contain any result files.')
  results <- lapply(paths, phase18_read_result_file)
  names(results) <- paths
  results
}

phase18_read_result_file <- function(path) {
  .p18r_path(path, 'path')
  if (!file.exists(path) || dir.exists(path)) .p18r_stop('`', path, '` could not be read as an RDS result: invalid file path.')
  result <- tryCatch(readRDS(path), error = function(e) {
    .p18r_stop('`', path, '` could not be read as an RDS result: ', conditionMessage(e))
  })
  tryCatch(phase18_manifest_row(result), error = function(e) {
    .p18r_stop('`', path, '` is not a valid Phase 18 replicate result: ', conditionMessage(e))
  })
  result$source_path <- path
  result
}

.p18r_results <- function(results) {
  if (!.p18r_plain(results, 'list') || !length(results)) .p18r_stop('`results` must be a non-empty list of replicate results.')
  if (!is.null(names(results))) .p18r_names(results, 'results')
  invisible(results)
}

phase18_result_summaries <- function(results, artifact_grain = 'replicate') {
  .p18r_results(results)
  .p18r_text(artifact_grain, 'artifact_grain')
  summaries <- lapply(results, function(result) {
    .p18r_list(result, 'result')
    if (!'summary' %in% names(result) && !'status' %in% names(result)) .p18r_stop('Each result must contain a summary or status.')
    if ('status' %in% names(result)) .p18r_status(result[['status']])
    x <- result[['summary']]
    .p18r_summary(x)
    x
  })
  summaries <- Filter(function(x) !is.null(x) && nrow(x) > 0L, summaries)
  if (!length(summaries)) return(data.frame())
  if (!all(vapply(summaries, function(x) setequal(names(x), names(summaries[[1L]])), logical(1)))) {
    .p18r_stop('Replicate summary schemas must have the same columns.')
  }
  out <- do.call(rbind, unname(summaries))
  row.names(out) <- NULL
  if (!'artifact_grain' %in% names(out)) out$artifact_grain <- artifact_grain
  out
}

phase18_assert_one_row_data_frame <- function(x, name) {
  if (!is.data.frame(x) || nrow(x) != 1L) .p18r_stop('`', name, '` must be a one-row data frame.')
  .p18r_frame(x, name)
}

phase18_assert_function <- function(x, name) {
  if (!is.function(x)) .p18r_stop('`', name, '` must be a function.')
  invisible(x)
}

phase18_extract_id <- function(x, name) {
  phase18_assert_one_row_data_frame(x, name)
  if (!'cell_id' %in% names(x)) .p18r_stop('`', name, '` must contain a `cell_id` column.')
  .p18r_text(x[['cell_id']], paste0(name, '$cell_id'))
  x[['cell_id']][[1L]]
}

phase18_result_manifest <- function(results) {
  .p18r_results(results)
  rows <- lapply(results, phase18_manifest_row)
  out <- do.call(rbind, unname(rows))
  row.names(out) <- NULL
  out
}

.p18r_status <- function(x) {
  .p18r_text(x, 'status')
  if (!x %in% c('ok', 'error')) .p18r_stop('`status` must be either ok or error.')
}

phase18_manifest_row <- function(result) {
  required <- c('cell_id', 'replicate', 'seed', 'status', 'warnings', 'elapsed')
  if (!.p18r_plain(result, 'list')) .p18r_stop('Each result must be a named list.')
  missing <- setdiff(required, names(result))
  if (length(missing)) .p18r_stop('Each result must contain ', paste(missing, collapse = ', '), '.')
  .p18r_names(result, 'result')
  .p18r_text(result[['cell_id']], 'cell_id')
  .p18r_int(result[['replicate']], 'replicate')
  .p18r_int(result[['seed']], 'seed')
  .p18r_status(result[['status']])
  .p18r_elapsed(result[['elapsed']])
  w <- result[['warnings']]
  if (!.p18r_plain(w, 'character') || anyNA(w)) .p18r_stop('`warnings` must be a character vector without missing values.')
  if ('skipped' %in% names(result)) .p18r_flag(result[['skipped']], 'skipped')
  error <- result[['error']]
  if (!is.null(error) && (!.p18r_plain(error, 'character') || length(error) != 1L || is.na(error))) {
    .p18r_stop('`error` must be NULL or one character string.')
  }
  .p18r_summary(result[['summary']])
  data.frame(cell_id = result$cell_id, replicate = result$replicate, seed = result$seed,
             status = result$status, skipped = isTRUE(result[['skipped']]),
             warning_count = length(w), error = if (is.null(error)) NA_character_ else error,
             elapsed = result$elapsed, stringsAsFactors = FALSE)
}

phase18_result_failures <- function(results) {
  phase18_result_manifest(results)
  rows <- list()
  for (result in results) {
    if (result$status != 'ok') {
      error <- result[['error']]
      rows[[length(rows) + 1L]] <- phase18_failure_row(result, 'error', if (is.null(error)) NA_character_ else error)
    }
    for (warning in unique(result$warnings)) {
      rows[[length(rows) + 1L]] <- phase18_failure_row(result, 'warning', warning)
    }
  }
  if (!length(rows)) {
    return(data.frame(cell_id = character(), replicate = integer(), seed = integer(),
                      status = character(), severity = character(), message = character(),
                      skipped = logical(), stringsAsFactors = FALSE))
  }
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}

phase18_failure_row <- function(result, severity, message) {
  phase18_manifest_row(result)
  .p18r_text(severity, 'severity')
  if (!severity %in% c('warning', 'error')) .p18r_stop('Invalid `severity`.')
  if (!.p18r_plain(message, 'character') || length(message) != 1L || (is.na(message) && severity != 'error')) {
    .p18r_stop('`message` must be one character string.')
  }
  data.frame(cell_id = result$cell_id, replicate = result$replicate, seed = result$seed,
             status = result$status, severity = severity, message = message,
             skipped = isTRUE(result[['skipped']]), stringsAsFactors = FALSE)
}

phase18_runner_parallel_plan <- function(n_task, cores = 1L, backend = 'none') {
  .p18r_int(n_task, 'n_task')
  .p18r_int(cores, 'cores')
  .p18r_text(backend, 'backend')
  if (!backend %in% c('none', 'multicore')) .p18r_stop('`backend` must be either "none" or "multicore".')
  if (backend == 'multicore' && .Platform$OS.type == 'windows') {
    .p18r_stop('`backend = "multicore"` is not available on Windows.')
  }
  requested_cores <- as.integer(cores)
  actual_cores <- if (backend == 'none') 1L else min(10L, as.integer(n_task), requested_cores)
  list(backend = unname(backend), requested_cores = requested_cores, cores = actual_cores)
}

phase18_runner_lapply <- function(indices, worker, plan) {
  phase18_assert_function(worker, 'worker')
  .p18r_list(plan, 'plan')
  .p18r_int(plan[['cores']], 'plan$cores')
  .p18r_text(plan[['backend']], 'plan$backend')
  if ('requested_cores' %in% names(plan)) .p18r_int(plan[['requested_cores']], 'plan$requested_cores')
  if (!.p18r_plain(indices, c('integer', 'double'))) .p18r_stop('`indices` must be a vector of positive whole numbers.')
  if (length(indices)) .p18r_int(indices, 'indices', FALSE)
  checked <- phase18_runner_parallel_plan(max(1L, length(indices)), plan$cores, plan$backend)
  if (checked$cores == 1L) return(lapply(indices, worker))
  parallel::mclapply(indices, worker, mc.cores = checked$cores)
}

phase18_assert_no_nested_parallel <- function(outer_plan, inner_plan) {
  for (name in c('outer_plan', 'inner_plan')) {
    plan <- if (name == 'outer_plan') outer_plan else inner_plan
    if (is.null(plan)) next
    .p18r_list(plan, name)
    .p18r_int(plan[['cores']], paste0(name, '$cores'))
  }
  if (!is.null(outer_plan) && !is.null(inner_plan) && outer_plan$cores > 1L && inner_plan$cores > 1L) {
    .p18r_stop('Parallelize either the replicate layer or the bootstrap layer, not both.')
  }
  invisible(TRUE)
}

phase18_assert_simple_grid_output_dir <- function(output_dir) {
  if (!.p18r_plain(output_dir, 'character') || length(output_dir) != 1L || is.na(output_dir) || !nzchar(trimws(output_dir))) {
    .p18r_stop('`output_dir` must be one non-empty path string.')
  }
  .p18r_path(output_dir, 'output_dir', TRUE)
}

.p18r_mkdir <- function(path, name) {
  if (!dir.exists(path)) dir.create(path, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(path)) .p18r_stop('Could not create `', name, '` directory: ', path)
  invisible(path)
}

phase18_prepare_simple_grid_dirs <- function(output_dir) {
  phase18_assert_simple_grid_output_dir(output_dir)
  .p18r_mkdir(output_dir, 'output_dir')
  output_dir <- normalizePath(output_dir, mustWork = TRUE)
  result_dir <- file.path(output_dir, 'results')
  table_dir <- file.path(output_dir, 'tables')
  .p18r_mkdir(result_dir, 'result_dir')
  .p18r_mkdir(table_dir, 'table_dir')
  list(output_dir = output_dir, result_dir = result_dir, table_dir = table_dir)
}

phase18_simple_grid_paths <- function(table_dir, prefix) {
  .p18r_path(table_dir, 'table_dir', TRUE)
  .p18r_path(prefix, 'prefix')
  if (grepl('[/\\\\]', prefix) || prefix %in% c('.', '..')) .p18r_stop('`prefix` must be a safe file name prefix.')
  list(aggregate_csv = file.path(table_dir, paste0(prefix, '-aggregate.csv')),
       replicate_csv = file.path(table_dir, paste0(prefix, '-replicates.csv')),
       manifest_csv = file.path(table_dir, paste0(prefix, '-manifest.csv')),
       failures_csv = file.path(table_dir, paste0(prefix, '-failures.csv')))
}

.p18r_paths <- function(paths) {
  .p18r_list(paths, 'paths')
  for (key in names(paths)) {
    path <- paths[[key]]
    .p18r_path(path, paste0('artifact path ', key))
    if (dir.exists(path)) .p18r_stop('Each artifact path must be a file, not a directory.')
  }
  values <- unlist(paths, use.names = FALSE)
  if (anyDuplicated(values)) .p18r_stop('`paths` must contain unique artifact paths.')
  values
}

phase18_assert_simple_grid_overwrite <- function(paths, overwrite, label) {
  .p18r_flag(overwrite, 'overwrite')
  .p18r_text(label, 'label')
  values <- .p18r_paths(paths)
  existing <- values[file.exists(values)]
  if (!overwrite && length(existing)) .p18r_stop(label, ' output already exists: ', paste(existing, collapse = ', '))
  invisible(paths)
}

phase18_write_simple_grid_tables <- function(summary, paths) {
  .p18r_list(summary, 'summary')
  .p18r_paths(paths)
  fields <- c(aggregate = 'aggregate_csv', replicates = 'replicate_csv', manifest = 'manifest_csv', failures = 'failures_csv')
  for (key in names(fields)) {
    .p18r_frame(summary[[key]], paste0('summary$', key))
    path <- paths[[fields[[key]]]]
    .p18r_path(path, paste0('paths$', fields[[key]]))
    if (!dir.exists(dirname(path))) .p18r_stop('Missing directory for `paths$', fields[[key]], '`.')
  }
  for (key in names(fields)) utils::write.csv(summary[[key]], paths[[fields[[key]]]], row.names = FALSE)
  invisible(paths)
}

phase18_grid_artifact_manifest <- function(surface, paths) {
  .p18r_text(surface, 'surface')
  if (!.p18r_plain(paths, 'list') || !length(paths) || is.null(names(paths))) {
    .p18r_stop('`paths` must be a named list of artifact paths.')
  }
  .p18r_paths(paths)
  rows <- lapply(names(paths), function(artifact) {
    path <- paths[[artifact]]
    exists <- file.exists(path)
    n_row <- NA_integer_
    if (exists && grepl('[.]csv$', path)) {
      n_row <- tryCatch(nrow(utils::read.csv(path)), error = function(e) 0L)
    }
    data.frame(surface = surface, artifact = artifact, path = path, exists = exists,
               n_row = n_row, stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}

.p18r_artifacts <- function(x, name, path = FALSE) {
  required <- c('surface', 'artifact', if (path) 'path', 'exists', 'n_row')
  .p18r_frame(x, name, required)
  for (key in intersect(c('surface', 'artifact', 'path', 'artifact_grain'), names(x))) {
    .p18r_text(x[[key]], paste0(name, '$', key), FALSE, TRUE)
  }
  if (!.p18r_plain(x$exists, 'logical') || anyNA(x$exists)) .p18r_stop('`', name, '$exists` must be logical without missing values.')
  n <- x$n_row
  if (!.p18r_plain(n, c('integer', 'double')) || any(is.nan(n)) || any(is.infinite(n))) {
    .p18r_stop('`', name, '$n_row` must contain non-negative whole numbers or NA.')
  }
  if (any(!is.na(n))) .p18r_int(n[!is.na(n)], paste0(name, '$n_row'), FALSE, TRUE)
  invisible(x)
}

phase18_bind_grid_artifact_manifests <- function(...) {
  pieces <- list(...)
  if (length(pieces) == 1L && .p18r_plain(pieces[[1L]], 'list') && !'artifact_manifest' %in% names(pieces[[1L]])) {
    pieces <- pieces[[1L]]
  }
  pieces <- lapply(pieces, phase18_extract_grid_artifact_manifest)
  pieces <- Filter(function(x) nrow(x) > 0L, pieces)
  if (!length(pieces)) return(data.frame())
  pieces <- lapply(pieces, function(x) {
    .p18r_artifacts(x, 'artifact_manifest', TRUE)
    x$artifact_grain <- 'grid_artifact_manifest'
    x
  })
  if (!all(vapply(pieces, function(x) setequal(names(x), names(pieces[[1L]])), logical(1)))) {
    .p18r_stop('Incompatible `artifact_manifest` schemas.')
  }
  out <- do.call(rbind, unname(pieces))
  row.names(out) <- NULL
  out
}

phase18_extract_grid_artifact_manifest <- function(x) {
  if (is.data.frame(x)) {
    out <- x
  } else if (.p18r_plain(x, 'list') && is.data.frame(x[['artifact_manifest']])) {
    .p18r_names(x, 'artifact_manifest writer result')
    out <- x[['artifact_manifest']]
  } else {
    .p18r_stop('Each input must be an artifact manifest data frame or a grid-writer result.')
  }
  if (ncol(out) || nrow(out)) .p18r_artifacts(out, 'artifact_manifest', TRUE)
  out
}

phase18_summarise_grid_artifact_manifests <- function(manifest) {
  .p18r_artifacts(manifest, 'manifest')
  if (!nrow(manifest)) return(data.frame())
  pieces <- split(manifest, manifest$surface)
  rows <- lapply(pieces, function(x) {
    data.frame(surface = x$surface[[1L]], n_artifact = nrow(x),
               n_present = sum(x$exists), n_missing = sum(!x$exists),
               n_empty_csv = sum(x$exists & !is.na(x$n_row) & x$n_row == 0L),
               n_total_csv_rows = sum(x$n_row, na.rm = TRUE), stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  out$artifact_grain <- 'grid_artifact_status'
  row.names(out) <- NULL
  out
}
