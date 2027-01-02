phase18_write_biv_gaussian_q6_location_recovery_grid_outputs <- function(
  output_dir,
  conditions = phase18_biv_gaussian_q6_location_conditions(
    n_id = c(72L, 144L),
    n_each = 5L
  ),
  n_rep = 50L,
  master_seed = 20260630L,
  overwrite = FALSE,
  wald_level = 0.95,
  cores = 1L,
  backend = "none"
) {
  if (!is.character(output_dir) || !is.null(dim(output_dir)) ||
      length(output_dir) != 1L || is.na(output_dir) ||
      !nzchar(trimws(output_dir))) {
    stop('`output_dir` must be one non-empty path string.', call. = FALSE)
  }
  phase18_validate_biv_gaussian_q6_location_recovery_inputs(
    conditions, n_rep, master_seed, NULL, overwrite, NULL, wald_level,
    cores, backend
  )
  ensure_directory <- function(path, name) {
    if (!dir.exists(path)) {
      link <- Sys.readlink(path)
      if (file.exists(path) || (!is.na(link) && nzchar(link)) ||
          (!dir.create(path, recursive = TRUE, showWarnings = FALSE) &&
           !dir.exists(path))) {
        stop('Cannot create `', name, '` directory: ', path, call. = FALSE)
      }
    }
    if (!dir.exists(path) || file.access(path, 2L) != 0L) {
      stop('`', name, '` must be a writable directory: ', path, call. = FALSE)
    }
  }
  ensure_directory(output_dir, 'output_dir')
  output_dir <- normalizePath(output_dir, mustWork = TRUE)
  result_dir <- file.path(output_dir, 'results')
  table_dir <- file.path(output_dir, 'tables')
  ensure_directory(result_dir, 'result_dir')
  ensure_directory(table_dir, 'table_dir')

  prefix <- 'biv-gaussian-q6-location-recovery'
  fields <- c('aggregate', 'replicates', 'manifest', 'failures',
              'wald_intervals', 'wald_coverage', 'interval_evidence',
              'interval_diagnostics', 'interval_failures')
  paths <- as.list(file.path(
    table_dir, paste0(prefix, '-', gsub('_', '-', fields, fixed = TRUE), '.csv')
  ))
  names(paths) <- c('aggregate_csv', 'replicate_csv', 'manifest_csv',
                    'failures_csv', 'wald_intervals_csv', 'wald_coverage_csv',
                    'interval_evidence_csv', 'interval_diagnostics_csv',
                    'interval_failures_csv')
  phase18_assert_biv_gaussian_q6_location_recovery_grid_overwrite(
    paths, overwrite
  )

  summary <- phase18_summarise_biv_gaussian_q6_location_recovery(
    conditions = conditions,
    n_rep = n_rep,
    master_seed = master_seed,
    result_dir = result_dir,
    overwrite = overwrite,
    wald_level = wald_level,
    cores = cores,
    backend = backend
  )
  if (!is.list(summary) || is.data.frame(summary) ||
      anyDuplicated(names(summary)) || !all(fields %in% names(summary))) {
    stop('The q6 recovery summary is missing required output tables.',
         call. = FALSE)
  }
  for (field in fields) {
    x <- summary[[field]]
    if (!is.data.frame(x) || anyNA(names(x)) ||
        any(!nzchar(trimws(names(x)))) || anyDuplicated(names(x)) ||
        (field %in% c('aggregate', 'replicates', 'manifest', 'wald_intervals') &&
         (!nrow(x) || !ncol(x)))) {
      stop('Invalid or empty q6 recovery output table: ', field, '.',
           call. = FALSE)
    }
  }

  # The smoke runner owns its result cache. This transaction covers only
  # the nine CSV artifacts, staged on their destination filesystem.
  stage <- tempfile('.q6-recovery-', tmpdir = table_dir)
  lock <- file.path(table_dir, paste0('.', prefix, '.lock'))
  targets <- unlist(paths, use.names = FALSE)
  staged <- file.path(stage, basename(targets))
  backups <- file.path(stage, paste0('backup-', seq_along(targets)))
  saved <- installed <- rep(FALSE, length(targets))
  stage_owned <- lock_owned <- committed <- FALSE

  # Register cleanup before acquiring any filesystem resources. Keep the
  # publication lock until rollback is complete, including on interruption.
  on.exit(suspendInterrupts({
    restored <- TRUE
    cleanup_messages <- character()
    if (!committed && lock_owned) {
      for (i in rev(seq_along(targets))) {
        if (installed[i] &&
            !isTRUE(suppressWarnings(unlink(
              targets[i], expand = FALSE
            )) == 0L)) {
          restored <- FALSE
        }
        if (saved[i]) {
          link <- Sys.readlink(targets[i])
          occupied <- file.exists(targets[i]) || (!is.na(link) && nzchar(link))
          if (occupied || !isTRUE(suppressWarnings(file.rename(
            backups[i], targets[i]
          )))) {
            restored <- FALSE
          }
        }
      }
    }
    if (stage_owned) {
      if (restored) {
        if (!isTRUE(suppressWarnings(unlink(
          stage, recursive = TRUE, expand = FALSE
        )) == 0L)) {
          cleanup_messages <- c(cleanup_messages, paste0(
            'Cannot remove q6 recovery staging directory: ', stage
          ))
        }
      } else {
        cleanup_messages <- c(cleanup_messages, paste0(
          'Incomplete q6 recovery rollback; inspect backups in ', stage
        ))
      }
    }
    if (lock_owned && !isTRUE(suppressWarnings(unlink(
      lock, recursive = TRUE, expand = FALSE
    )) == 0L)) {
      cleanup_messages <- c(cleanup_messages, paste0(
        'Cannot remove q6 recovery publication lock: ', lock
      ))
    }
    if (length(cleanup_messages)) {
      warning(paste(cleanup_messages, collapse = '; '), call. = FALSE)
    }
  }), add = TRUE)

  suspendInterrupts({
    if (!dir.create(stage, showWarnings = FALSE)) {
      stop('Cannot create the q6 recovery staging directory.', call. = FALSE)
    }
    stage_owned <- TRUE
  })

  for (i in seq_along(fields)) {
    phase18_write_biv_gaussian_q6_location_recovery_csv(
      summary[[fields[i]]], staged[i]
    )
    if (!file.exists(staged[i]) || dir.exists(staged[i]) ||
        !isTRUE(file.size(staged[i]) > 0)) {
      stop('Failed to stage q6 recovery table: ', fields[i], '.', call. = FALSE)
    }
  }

  # Serialize cooperating publishers without holding a lock during fitting.
  # Never take over an existing lock: a killed process may require manual
  # inspection of its staging directory and lock before another publication.
  suspendInterrupts({
    if (!dir.create(lock, showWarnings = FALSE)) {
      stop('Cannot acquire q6 recovery publication lock: ', lock,
           '. Another writer may be active; inspect before removing a stale lock.',
           call. = FALSE)
    }
    lock_owned <- TRUE
  })
  phase18_assert_biv_gaussian_q6_location_recovery_grid_overwrite(
    paths, overwrite
  )
  for (i in seq_along(targets)) {
    target <- targets[i]
    link <- Sys.readlink(target)
    occupied <- file.exists(target) || (!is.na(link) && nzchar(link))
    if (occupied) {
      if (!overwrite) {
        stop('Bivariate Gaussian q6 location recovery grid output already exists: ',
             target, call. = FALSE)
      }
      # Do not allow an interrupt between moving an original and recording
      # that its backup must be restored on failure.
      suspendInterrupts({
        if (dir.exists(target) ||
            !isTRUE(suppressWarnings(file.rename(target, backups[i])))) {
          stop('Cannot back up q6 recovery output: ', target, call. = FALSE)
        }
        saved[i] <- TRUE
      })
    }
    # Hard-link creation is exclusive: unlike rename on Unix it cannot
    # silently replace a file created between the check and publication.
    suspendInterrupts({
      if (!overwrite) {
        ok <- suppressWarnings(file.link(staged[i], target))
      } else {
        ok <- suppressWarnings(file.rename(staged[i], target))
      }
      if (!isTRUE(ok)) {
        stop('Cannot publish q6 recovery output: ', target, call. = FALSE)
      }
      installed[i] <- TRUE
    })
  }
  artifact_manifest <- phase18_grid_artifact_manifest(
    'biv_gaussian_q6_location_recovery_grid', paths
  )
  out <- list(
    surface = 'biv_gaussian_q6_location_recovery_grid',
    output_dir = output_dir,
    result_dir = result_dir,
    table_dir = table_dir,
    paths = paths,
    artifact_manifest = artifact_manifest,
    summary = summary
  )
  committed <- TRUE
  out
}

phase18_write_biv_gaussian_q6_location_recovery_csv <- function(x, path) {
  # A short write or a failed connection close must abort the transaction.
  withCallingHandlers(
    utils::write.csv(x, path, row.names = FALSE),
    warning = function(w) stop(conditionMessage(w), call. = FALSE)
  )
  invisible(path)
}

phase18_assert_biv_gaussian_q6_location_recovery_grid_overwrite <- function(
  paths,
  overwrite
) {
  if (!is.logical(overwrite) || !is.null(dim(overwrite)) ||
      length(overwrite) != 1L || is.na(overwrite)) {
    stop('`overwrite` must be TRUE or FALSE.', call. = FALSE)
  }
  valid_path <- function(x) {
    is.character(x) && is.null(dim(x)) && length(x) == 1L &&
      !is.na(x) && nzchar(trimws(x))
  }
  if ((!is.list(paths) && !is.character(paths)) || is.data.frame(paths) ||
      !is.null(dim(paths)) || !length(paths) ||
      !all(vapply(paths, valid_path, logical(1)))) {
    stop('`paths` must contain non-empty scalar path strings.', call. = FALSE)
  }
  path_values <- unlist(paths, use.names = FALSE)
  if (anyDuplicated(path_values)) {
    stop('`paths` must contain distinct output paths.', call. = FALSE)
  }
  links <- Sys.readlink(path_values)
  occupied <- file.exists(path_values) | (!is.na(links) & nzchar(links))
  if (!overwrite && any(occupied)) {
    stop('Bivariate Gaussian q6 location recovery grid output already exists: ',
         paste(path_values[occupied], collapse = ', '), call. = FALSE)
  }
  if (any(dir.exists(path_values))) {
    stop('A q6 recovery output file path is a directory.', call. = FALSE)
  }
  invisible(paths)
}
