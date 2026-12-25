phase18_write_count_mu_re_grid_outputs <- function(
  output_dir,
  poisson_conditions = phase18_poisson_mu_re_conditions(
    n_group = c(36L, 48L),
    n_per_group = 9L
  ),
  nbinom2_conditions = phase18_nbinom2_mu_re_conditions(
    n_group = c(44L, 56L),
    n_per_group = 10L
  ),
  n_rep = 5L,
  master_seed = 20260529L,
  overwrite = FALSE,
  cores = 1L,
  backend = "none"
) {
  phase18_count_mu_assert_path(output_dir, "output_dir")
  phase18_count_mu_assert_controls(n_rep, master_seed, overwrite, cores, backend)
  phase18_count_mu_assert_conditions(poisson_conditions, "poisson_conditions")
  phase18_count_mu_assert_conditions(nbinom2_conditions, "nbinom2_conditions")
  phase18_count_mu_check_dir(output_dir, "output_dir")
  phase18_count_mu_check_dir(file.path(output_dir, "results"), "result_dir", managed = TRUE)
  phase18_count_mu_check_dir(file.path(output_dir, "tables"), "table_dir", managed = TRUE)
  phase18_count_mu_make_dir(output_dir, "output_dir")
  output_dir <- normalizePath(output_dir, mustWork = TRUE)
  result_dir <- file.path(output_dir, "results")
  table_dir <- file.path(output_dir, "tables")

  paths <- list(
    aggregate_csv = file.path(table_dir, "count-mu-re-aggregate.csv"),
    replicate_csv = file.path(table_dir, "count-mu-re-replicates.csv"),
    manifest_csv = file.path(table_dir, "count-mu-re-manifest.csv"),
    failures_csv = file.path(table_dir, "count-mu-re-failures.csv"),
    wald_intervals_csv = file.path(
      table_dir,
      "count-mu-re-wald-intervals.csv"
    ),
    wald_coverage_csv = file.path(table_dir, "count-mu-re-wald-coverage.csv"),
    profile_intervals_csv = file.path(
      table_dir,
      "count-mu-re-profile-intervals.csv"
    ),
    profile_coverage_csv = file.path(
      table_dir,
      "count-mu-re-profile-coverage.csv"
    )
  )
  phase18_assert_count_mu_re_grid_overwrite(paths, overwrite)
  phase18_count_mu_make_dir(result_dir, "result_dir", managed = TRUE)
  phase18_count_mu_make_dir(table_dir, "table_dir", managed = TRUE)

  summary <- phase18_summarise_count_mu_re_pilot(
    poisson_conditions = poisson_conditions,
    nbinom2_conditions = nbinom2_conditions,
    n_rep = n_rep,
    master_seed = master_seed,
    result_dir = result_dir,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
  phase18_count_mu_assert_summary(summary, "summary")
  artifact_manifest <- phase18_count_mu_publish_grid(summary, paths, overwrite)

  list(
    surface = "count_mu_random_effect_grid",
    output_dir = output_dir,
    result_dir = result_dir,
    table_dir = table_dir,
    paths = paths,
    artifact_manifest = artifact_manifest,
    summary = summary
  )
}

phase18_assert_count_mu_re_grid_overwrite <- function(paths, overwrite) {
  phase18_count_mu_assert_overwrite(overwrite)
  if (
    !(is.list(paths) || is.character(paths)) || is.data.frame(paths) ||
      !length(paths) || !is.null(dim(paths))
  ) {
    stop("`paths` must be a non-empty list or character vector of file paths.", call. = FALSE)
  }
  path_values <- vapply(seq_along(paths), function(i) {
    path <- paths[[i]]
    phase18_count_mu_assert_path(path, paste0("paths[[", i, "]]"))
    path
  }, character(1L), USE.NAMES = FALSE)
  if (anyDuplicated(path_values)) {
    stop("`paths` must contain distinct file paths.", call. = FALSE)
  }
  links <- phase18_count_mu_is_link(path_values)
  present <- file.exists(path_values)
  existing <- path_values[present | links]
  if (!overwrite && length(existing) > 0L) {
    stop(
      "Count mu random-effect grid output already exists: ",
      paste(existing, collapse = ", "),
      call. = FALSE
    )
  }
  if (any(links)) {
    stop("Refusing to overwrite a symbolic link: ", path_values[which(links)[1L]], call. = FALSE)
  }
  if (any(present)) {
    regular <- file_test("-f", path_values[present])
    if (anyNA(regular) || !all(regular)) {
      stop("Grid output paths must refer to regular files, not directories or special files.", call. = FALSE)
    }
  }
  invisible(paths)
}

phase18_count_mu_write_csv <- function(x, path) {
  # A warning on a short write or close must not publish a truncated artifact.
  withCallingHandlers(
    utils::write.csv(x, path, row.names = FALSE),
    warning = function(w) {
      stop("Could not write grid CSV: ", conditionMessage(w), call. = FALSE)
    }
  )
  if (!file.exists(path) || !isTRUE(file.size(path) > 0)) {
    stop("Grid CSV was not written: ", path, call. = FALSE)
  }
  invisible(path)
}

phase18_count_mu_publish_grid <- function(summary, paths, overwrite) {
  fields <- phase18_count_mu_output_names()
  if (length(paths) != length(fields)) {
    stop("Grid output paths do not match the summary tables.", call. = FALSE)
  }
  phase18_assert_count_mu_re_grid_overwrite(paths, overwrite)
  destinations <- unlist(paths, use.names = FALSE)
  table_dir <- unique(dirname(destinations))
  if (length(table_dir) != 1L || !dir.exists(table_dir)) {
    stop("Grid output files must share an existing table directory.", call. = FALSE)
  }
  phase18_count_mu_check_dir(table_dir, "table_dir", managed = TRUE)
  stage <- tempfile(".count-mu-grid-", tmpdir = table_dir)
  staged <- file.path(stage, paste0(seq_along(fields), ".csv"))
  backups <- file.path(stage, paste0(seq_along(fields), ".bak"))
  saved <- published <- rep(FALSE, length(fields))
  committed <- FALSE
  stage_created <- FALSE
  connection <- NULL
  source_connection <- NULL

  on.exit({
    suspendInterrupts({
      # Close outstanding fallback connections before removing their files.
      if (!is.null(source_connection)) {
        try(suppressWarnings(close(source_connection)), silent = TRUE)
      }
      if (!is.null(connection)) {
        try(suppressWarnings(close(connection)), silent = TRUE)
      }
      recovered <- TRUE
      if (!committed) {
        for (i in rev(seq_along(fields))) {
          if (published[i]) {
            removed <- tryCatch(
              suppressWarnings(unlink(destinations[i], expand = FALSE)),
              error = function(e) 1L
            )
            if (!isTRUE(removed == 0L)) {
              recovered <- FALSE
            }
          }
          if (saved[i]) {
            restored <- tryCatch({
              !file.exists(destinations[i]) &&
                !phase18_count_mu_is_link(destinations[i]) &&
                suppressWarnings(file.rename(backups[i], destinations[i]))
            }, error = function(e) FALSE)
            if (!isTRUE(restored)) {
              recovered <- FALSE
            }
          }
        }
      }
      if (stage_created && recovered) {
        cleaned <- tryCatch(
          suppressWarnings(unlink(stage, recursive = TRUE, expand = FALSE)),
          error = function(e) 1L
        )
        if (
          !isTRUE(cleaned == 0L) || file.exists(stage) ||
            phase18_count_mu_is_link(stage)
        ) {
          warning("Could not remove grid staging directory: ", stage, call. = FALSE)
        }
      } else if (stage_created) {
        warning("Grid rollback incomplete; recovery files retained in ", stage, call. = FALSE)
      }
    })
  }, add = TRUE)

  suspendInterrupts({
    if (!dir.create(stage, mode = "0700", showWarnings = FALSE)) {
      stop("Could not create a grid staging directory.", call. = FALSE)
    }
    stage_created <- TRUE
  })

  # Serialize every table before touching any existing output.
  for (i in seq_along(fields)) {
    phase18_count_mu_write_csv(summary[[fields[i]]], staged[i])
  }
  phase18_count_mu_check_dir(table_dir, "table_dir", managed = TRUE)
  phase18_assert_count_mu_re_grid_overwrite(paths, overwrite)
  for (i in seq_along(fields)) {
    destination <- destinations[i]
    phase18_assert_count_mu_re_grid_overwrite(destination, overwrite)
    if (overwrite && file.exists(destination)) {
      # Record each successful mutation before allowing an interrupt.
      suspendInterrupts({
        if (!suppressWarnings(file.rename(destination, backups[i]))) {
          stop("Could not back up grid output: ", destination, call. = FALSE)
        }
        saved[i] <- TRUE
      })
    }
    # Hard-link publication is exclusive: an intervening creator cannot be
    # overwritten. Fall back to an exclusive connection on other filesystems.
    suspendInterrupts({
      if (suppressWarnings(file.link(staged[i], destination))) {
        published[i] <- TRUE
      }
    })
    if (!published[i]) {
      phase18_assert_count_mu_re_grid_overwrite(destination, FALSE)
      suspendInterrupts({
        connection <- tryCatch(
          suppressWarnings(file(destination, open = "wbx")),
          error = function(e) NULL
        )
        if (is.null(connection)) {
          stop("Could not publish grid output: ", destination, call. = FALSE)
        }
        published[i] <- TRUE
      })
      # Keep both close operations inside the warning handler. The outer
      # exit handler closes any connection left open by an error or interrupt.
      withCallingHandlers({
        suspendInterrupts({
          source_connection <- file(staged[i], open = "rb")
        })
        repeat {
          bytes <- readBin(source_connection, "raw", n = 65536L)
          if (!length(bytes)) break
          writeBin(bytes, connection)
        }
        suspendInterrupts({
          close(source_connection)
          source_connection <- NULL
          close(connection)
          connection <- NULL
        })
      }, warning = function(w) {
        stop("Could not publish grid CSV: ", conditionMessage(w), call. = FALSE)
      })
    }
    if (!isTRUE(file.size(destination) == file.size(staged[i]))) {
      stop("Incomplete grid output: ", destination, call. = FALSE)
    }
  }
  manifest <- phase18_grid_artifact_manifest("count_mu_random_effect_grid", paths)
  if (
    !is.data.frame(manifest) || nrow(manifest) != length(paths) ||
      !"exists" %in% names(manifest) || !is.logical(manifest[["exists"]]) ||
      !is.null(dim(manifest[["exists"]])) || !isTRUE(all(manifest[["exists"]]))
  ) {
    stop("Grid artifact manifest does not confirm all output files.", call. = FALSE)
  }
  committed <- TRUE
  manifest
}
