phase18_render_first_wave_summary_report <- function(
  output_dir,
  grid_outputs,
  artifacts = phase18_first_wave_table_artifacts(),
  overwrite = FALSE,
  render = TRUE,
  require_complete = FALSE,
  notes = ""
) {
  phase18_first_wave_assert_output_dir(output_dir)
  phase18_first_wave_assert_flag(overwrite, "overwrite")
  phase18_first_wave_assert_flag(render, "render")
  phase18_first_wave_assert_report_options(require_complete, notes)
  phase18_assert_first_wave_artifacts(artifacts)
  phase18_assert_first_wave_grid_outputs(grid_outputs)
  phase18_validate_first_wave_manifests(grid_outputs)

  output_dir <- phase18_first_wave_prepare_directory(output_dir)
  status_dir <- file.path(output_dir, "status")
  table_dir <- file.path(output_dir, "tables")
  report_dir <- file.path(output_dir, "report")
  report_path <- file.path(report_dir, "phase18-first-wave-summary.html")
  if (render && file.exists(report_path) && !overwrite) {
    stop(
      "Phase 18 first-wave summary report already exists: ",
      report_path,
      call. = FALSE
    )
  }
  if (render && (dir.exists(report_path) ||
                 (file.exists(report_path) && file.access(report_path, 2L) != 0L) ||
                 (file.exists(report_dir) && !dir.exists(report_dir)) ||
                 (dir.exists(report_dir) && file.access(report_dir, 2L) != 0L))) {
    stop("Summary report target is not writable: ", report_path, call. = FALSE)
  }

  # Preflight both staging areas before either writer can modify an output.
  status_paths <- phase18_first_wave_artifact_status_paths(status_dir)
  table_paths <- phase18_first_wave_table_bundle_paths(table_dir, artifacts)
  table_paths$artifact_grain_status_csv <- file.path(
    table_dir, "phase18-first-wave-artifact-grain-status.csv"
  )
  phase18_assert_first_wave_artifact_status_overwrite(status_paths, overwrite)
  phase18_assert_first_wave_table_bundle_overwrite(table_paths, overwrite)
  if (require_complete) {
    phase18_first_wave_assert_complete(grid_outputs, artifacts)
  }

  status <- phase18_write_first_wave_artifact_status(
    output_dir = status_dir,
    grid_outputs = grid_outputs,
    overwrite = overwrite
  )
  tables <- phase18_write_first_wave_table_bundle(
    output_dir = table_dir,
    grid_outputs = grid_outputs,
    artifacts = artifacts,
    overwrite = overwrite
  )
  params <- phase18_first_wave_summary_report_params(
    status = status,
    tables = tables,
    require_complete = require_complete,
    notes = notes
  )
  if (require_complete) {
    phase18_first_wave_assert_staged_complete(status, tables, artifacts)
  }

  rendered <- NULL
  if (render) {
    if (!requireNamespace("rmarkdown", quietly = TRUE)) {
      stop("Package `rmarkdown` is required to render the report.", call. = FALSE)
    }
    if (!rmarkdown::pandoc_available()) {
      stop("Pandoc is required to render the report.", call. = FALSE)
    }
    report_dir <- phase18_first_wave_prepare_directory(report_dir)
    template <- system.file(
      "sim/reports/phase18-first-wave-summary-report.Rmd",
      package = "drmTMB",
      mustWork = TRUE
    )
    rendered <- rmarkdown::render(
      input = template,
      output_file = basename(report_path),
      output_dir = report_dir,
      intermediates_dir = report_dir,
      quiet = TRUE,
      params = params
    )
    if (!phase18_first_wave_string(rendered) || !file.exists(rendered) ||
        dir.exists(rendered) || !file.exists(report_path) ||
        !identical(normalizePath(rendered, mustWork = TRUE),
                   normalizePath(report_path, mustWork = TRUE))) {
      stop("Rendering did not produce the expected summary report: ",
           report_path, call. = FALSE)
    }
    rendered <- normalizePath(report_path, mustWork = TRUE)
  }

  list(
    surface = "phase18_first_wave_summary_report",
    output_dir = output_dir,
    status = status,
    tables = tables,
    report_path = rendered
  )
}

phase18_first_wave_assert_report_options <- function(require_complete, notes) {
  phase18_first_wave_assert_flag(require_complete, "require_complete")
  # The empty string is the documented default for an omitted note.
  if (!is.character(notes) || !is.null(dim(notes)) || length(notes) != 1L ||
      is.na(notes) || (nzchar(notes) && !nzchar(trimws(notes)))) {
    stop("`notes` must be one character string.", call. = FALSE)
  }
  invisible(NULL)
}

phase18_first_wave_assert_complete <- function(grid_outputs, artifacts) {
  phase18_assert_first_wave_grid_outputs(grid_outputs)
  phase18_validate_first_wave_manifests(grid_outputs)
  phase18_assert_first_wave_artifacts(artifacts)
  # Table selection is independent of completeness. Each producer declares
  # its own artifacts, including optional and legitimately zero-row outputs.
  # Check every declaration, even when it is outside the selected tables.
  for (entry in grid_outputs) {
    phase18_first_wave_assert_manifest_exists(entry[["artifact_manifest"]])
  }
  invisible(TRUE)
}

phase18_first_wave_assert_manifest_exists <- function(manifest) {
  phase18_validate_first_wave_manifest(manifest, "artifact manifest")
  paths <- manifest[["path"]]
  declared <- manifest[["exists"]]
  missing <- !declared | !file.exists(paths) | dir.exists(paths)
  if (any(missing)) {
    labels <- paste0(manifest[["surface"]][missing], "/",
                     manifest[["artifact"]][missing])
    reasons <- ifelse(declared[missing], "missing file", "manifest reports missing")
    problems <- paste0(labels, " (", reasons, "): ", paths[missing])
    stop("`require_complete = TRUE`: missing required artifacts: ",
         paste(unique(problems), collapse = "; "), call. = FALSE)
  }
  invisible(TRUE)
}

phase18_first_wave_assert_staged_complete <- function(status, tables, artifacts) {
  # Validate the writers' actual declarations, not a reconstructed list of
  # required tables. CSV contents and row counts are not existence checks.
  phase18_assert_first_wave_artifacts(artifacts)
  phase18_first_wave_assert_manifest_exists(status[["artifact_manifest"]])
  phase18_first_wave_assert_manifest_exists(tables[["artifact_manifest"]])
  invisible(TRUE)
}

phase18_first_wave_summary_report_params <- function(
  status,
  tables,
  require_complete,
  notes
) {
  phase18_first_wave_assert_report_options(require_complete, notes)
  if (!is.list(status) || is.data.frame(status)) {
    stop("`status` must contain a valid `artifact_status_csv` path.", call. = FALSE)
  }
  status_path <- phase18_first_wave_optional_path(
    status[["paths"]], "artifact_status_csv"
  )
  if (is.null(status_path)) {
    stop("`status` must contain a valid `artifact_status_csv` path.", call. = FALSE)
  }
  if (!is.list(tables) || is.data.frame(tables)) {
    stop("`tables` must be a table bundle list.", call. = FALSE)
  }
  paths <- tables[["paths"]]
  list(
    artifact_status_csv = status_path,
    artifact_grain_status_csv = phase18_first_wave_optional_path(
      paths, "artifact_grain_status_csv"
    ),
    aggregate_csv = phase18_first_wave_optional_path(paths, "aggregate_csv"),
    manifest_csv = phase18_first_wave_optional_path(paths, "manifest_csv"),
    failures_csv = phase18_first_wave_optional_path(paths, "failures_csv"),
    wald_coverage_csv = phase18_first_wave_optional_path(paths, "wald_coverage_csv"),
    profile_coverage_csv = phase18_first_wave_optional_path(paths, "profile_coverage_csv"),
    bootstrap_coverage_csv = phase18_first_wave_optional_path(paths, "bootstrap_coverage_csv"),
    interval_diagnostics_csv = phase18_first_wave_optional_path(paths, "interval_diagnostics_csv"),
    interval_failures_csv = phase18_first_wave_optional_path(paths, "interval_failures_csv"),
    require_complete = require_complete,
    notes = notes
  )
}

phase18_first_wave_optional_path <- function(paths, name) {
  if (!is.list(paths) || is.data.frame(paths) || !is.null(dim(paths)) ||
      !is.character(name) || !is.null(dim(name)) || length(name) != 1L ||
      is.na(name) || !nzchar(trimws(name)) ||
      sum(names(paths) %in% name) != 1L) {
    return(NULL)
  }
  path <- paths[[name]]
  if (!is.character(path) || !is.null(dim(path)) || length(path) != 1L ||
      is.na(path) || !nzchar(trimws(path))) {
    return(NULL)
  }
  path
}
