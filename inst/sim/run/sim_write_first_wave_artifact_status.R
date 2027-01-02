phase18_write_first_wave_artifact_status <- function(
  output_dir,
  grid_outputs,
  overwrite = FALSE
) {
  if (!phase18_artifact_status_string(output_dir)) {
    stop("`output_dir` must be one non-empty path string.", call. = FALSE)
  }
  phase18_artifact_status_flag(overwrite)
  phase18_validate_first_wave_manifests(grid_outputs)

  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  }
  if (!dir.exists(output_dir)) {
    stop("Cannot create `output_dir`: ", output_dir, call. = FALSE)
  }
  output_dir <- normalizePath(output_dir, mustWork = TRUE)
  paths <- phase18_first_wave_artifact_status_paths(output_dir)
  phase18_assert_first_wave_artifact_status_overwrite(paths, overwrite)

  manifest <- phase18_bind_grid_artifact_manifests(grid_outputs)
  phase18_validate_first_wave_manifest(manifest, "combined artifact manifest")
  status <- phase18_summarise_grid_artifact_manifests(manifest)
  if (!is.data.frame(status)) {
    stop("The artifact status summary must be a data.frame.", call. = FALSE)
  }

  phase18_write_first_wave_status_csv(manifest, paths$artifact_manifest_csv)
  phase18_write_first_wave_status_csv(status, paths$artifact_status_csv)

  list(
    surface = "phase18_first_wave_artifact_status",
    output_dir = output_dir,
    paths = paths,
    artifact_manifest = phase18_grid_artifact_manifest(
      "phase18_first_wave_artifact_status",
      paths
    ),
    manifest = manifest,
    status = status
  )
}

phase18_artifact_status_string <- function(x) {
  is.character(x) && is.null(dim(x)) && length(x) == 1L &&
    !is.na(x) && nzchar(trimws(x))
}

phase18_artifact_status_flag <- function(overwrite) {
  if (!is.logical(overwrite) || !is.null(dim(overwrite)) ||
      length(overwrite) != 1L || is.na(overwrite)) {
    stop("`overwrite` must be TRUE or FALSE.", call. = FALSE)
  }
  invisible(overwrite)
}

phase18_validate_first_wave_manifests <- function(grid_outputs) {
  if (!is.list(grid_outputs) || is.data.frame(grid_outputs) ||
      !is.null(dim(grid_outputs)) || length(grid_outputs) == 0L) {
    stop(
      "`grid_outputs` must be a non-empty list of grid outputs or manifests.",
      call. = FALSE
    )
  }
  for (i in seq_along(grid_outputs)) {
    entry <- grid_outputs[[i]]
    manifest <- if (is.data.frame(entry)) {
      entry
    } else if (is.list(entry) && is.null(dim(entry)) &&
               sum(names(entry) %in% "artifact_manifest") == 1L) {
      entry[["artifact_manifest"]]
    } else {
      NULL
    }
    label <- paste0("`grid_outputs[[", i, "]]` artifact manifest")
    phase18_validate_first_wave_manifest(manifest, label)
  }
  invisible(grid_outputs)
}

phase18_validate_first_wave_manifest <- function(manifest, label) {
  if (!is.data.frame(manifest)) {
    stop(label, " must be a data.frame or be supplied in `artifact_manifest`.",
         call. = FALSE)
  }
  required <- c("surface", "artifact", "path", "exists", "n_row")
  columns <- names(manifest)
  missing <- setdiff(required, columns)
  if (length(missing)) {
    stop(label, " is missing required columns: ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  if (anyNA(columns) || any(!nzchar(trimws(columns))) || anyDuplicated(columns)) {
    stop(label, " must have unique, non-empty column names.", call. = FALSE)
  }
  if (nrow(manifest) == 0L) {
    stop(label, " must contain at least one artifact.", call. = FALSE)
  }
  for (column in c("surface", "artifact", "path")) {
    value <- manifest[[column]]
    if (!is.character(value) || !is.null(dim(value)) || anyNA(value) ||
        any(!nzchar(trimws(value)))) {
      stop(label, " column `", column,
           "` must contain non-empty, non-missing character strings.",
           call. = FALSE)
    }
  }
  exists <- manifest[["exists"]]
  if (!is.logical(exists) || !is.null(dim(exists)) || anyNA(exists)) {
    stop(label, " column `exists` must contain TRUE or FALSE.", call. = FALSE)
  }
  count <- manifest[["n_row"]]
  # read.csv() infers logical when every row count is missing.
  missing_counts <- is.logical(count) && all(is.na(count))
  if ((!is.numeric(count) && !missing_counts) || !is.null(dim(count)) ||
      any(is.nan(count)) ||
      any(!is.na(count) & (!is.finite(count) | count < 0 | count != floor(count)))) {
    stop(label, " column `n_row` must contain non-negative whole numbers or NA.",
         call. = FALSE)
  }
  if (any(vapply(manifest, function(x) is.list(x) || !is.null(dim(x)), logical(1)))) {
    stop(label, " must contain only flat CSV-compatible columns.", call. = FALSE)
  }
  invisible(manifest)
}

phase18_first_wave_artifact_status_paths <- function(output_dir) {
  list(
    artifact_manifest_csv = file.path(
      output_dir, "phase18-first-wave-artifact-manifest.csv"
    ),
    artifact_status_csv = file.path(
      output_dir, "phase18-first-wave-artifact-status.csv"
    )
  )
}

phase18_assert_first_wave_artifact_status_overwrite <- function(paths, overwrite) {
  phase18_artifact_status_flag(overwrite)
  if ((!is.list(paths) && !is.character(paths)) || is.data.frame(paths) ||
      !is.null(dim(paths)) || !length(paths) ||
      !all(vapply(paths, phase18_artifact_status_string, logical(1)))) {
    stop("Artifact status `paths` must contain non-empty path strings.",
         call. = FALSE)
  }
  path_values <- unlist(paths, use.names = FALSE)
  if (anyDuplicated(path_values)) {
    stop("Artifact status output paths must be unique.", call. = FALSE)
  }
  existing <- path_values[file.exists(path_values)]
  if (!overwrite && length(existing) > 0L) {
    stop(
      "Phase 18 first-wave artifact status output already exists: ",
      paste(existing, collapse = ", "),
      call. = FALSE
    )
  }
  blocked <- existing[dir.exists(existing) | file.access(existing, 2L) != 0L]
  if (length(blocked)) {
    stop("Artifact status target is not a writable file: ",
         paste(blocked, collapse = ", "), call. = FALSE)
  }
  parents <- unique(dirname(path_values))
  blocked <- parents[(file.exists(parents) & !dir.exists(parents)) |
                       (dir.exists(parents) & file.access(parents, 2L) != 0L)]
  if (length(blocked)) {
    stop("Artifact status output directory is not writable: ",
         paste(blocked, collapse = ", "), call. = FALSE)
  }
  invisible(paths)
}

phase18_write_first_wave_status_csv <- function(x, path) {
  fail <- function(e) {
    stop("Cannot write artifact status CSV `", path, "`: ", conditionMessage(e),
         call. = FALSE)
  }
  tryCatch(utils::write.csv(x, path, row.names = FALSE),
           warning = fail, error = fail)
  invisible(path)
}
