phase18_write_count_mu_re_gallery_inputs <- function(
  pilot,
  output_dir,
  overwrite = FALSE
) {
  phase18_assert_gallery_output_dir(output_dir)
  phase18_assert_gallery_overwrite_flag(overwrite)
  output_dir <- phase18_prepare_gallery_output_dir(output_dir)

  plot_data <- phase18_count_mu_re_plot_data(pilot)
  plot_data$failures <- phase18_gallery_failure_table(plot_data$failures)
  paths <- phase18_gallery_input_paths(output_dir)
  phase18_assert_gallery_overwrite(paths, overwrite)

  utils::write.csv(plot_data$aggregate, paths$aggregate_csv, row.names = FALSE)
  utils::write.csv(
    plot_data$replicates,
    paths$replicate_csv,
    row.names = FALSE
  )
  utils::write.csv(plot_data$coverage, paths$coverage_csv, row.names = FALSE)
  utils::write.csv(plot_data$manifest, paths$manifest_csv, row.names = FALSE)
  utils::write.csv(plot_data$failures, paths$failures_csv, row.names = FALSE)

  paths$plot_data <- plot_data
  paths
}

phase18_render_count_mu_re_gallery <- function(
  pilot,
  output_dir,
  output_file = "phase18-count-mu-gallery.html",
  notes = "",
  overwrite = FALSE,
  template = system.file(
    "sim/reports/phase18-count-mu-gallery.Rmd",
    package = "drmTMB",
    mustWork = TRUE
  )
) {
  phase18_assert_gallery_output_dir(output_dir)
  if (
    !is.character(output_file) ||
      length(output_file) != 1L ||
      is.na(output_file) ||
      !nzchar(trimws(output_file)) ||
      output_file %in% c(".", "..") ||
      grepl("[/\\\\]", output_file)
  ) {
    stop("`output_file` must be one non-empty file name.", call. = FALSE)
  }
  if (!is.character(notes) || length(notes) != 1L || is.na(notes)) {
    stop("`notes` must be one string.", call. = FALSE)
  }
  phase18_assert_gallery_overwrite_flag(overwrite)
  if (
    !is.character(template) ||
      length(template) != 1L ||
      is.na(template) ||
      !nzchar(trimws(template))
  ) {
    stop("`template` must be one non-empty path string.", call. = FALSE)
  }
  if (!file.exists(template) || dir.exists(template)) {
    stop("`template` must be an existing file.", call. = FALSE)
  }

  # A template can live in the output directory. Check all destinations
  # before writing even the first input, including on case-insensitive disks.
  inputs <- unlist(phase18_gallery_input_paths(output_dir), use.names = FALSE)
  output_path <- file.path(output_dir, output_file)
  path_key <- function(path) {
    tolower(normalizePath(path, winslash = "/", mustWork = FALSE))
  }
  if (tolower(output_file) %in% tolower(basename(inputs)) ||
      path_key(output_path) %in% path_key(inputs)) {
    stop("`output_file` must not overwrite a gallery input file.", call. = FALSE)
  }
  if (path_key(template) %in% path_key(c(inputs, output_path))) {
    stop("Gallery files must not overwrite the `template`.", call. = FALSE)
  }
  if (dir.exists(output_path)) {
    stop("`output_file` must not name an existing directory.", call. = FALSE)
  }
  if (!overwrite && file.exists(output_path)) {
    stop("Gallery output already exists: ", output_path, call. = FALSE)
  }

  if (!requireNamespace("rmarkdown", quietly = TRUE)) {
    stop("Rendering the count pilot gallery requires rmarkdown.", call. = FALSE)
  }
  if (!rmarkdown::pandoc_available()) {
    stop("Rendering the count pilot gallery requires Pandoc.", call. = FALSE)
  }
  output_dir <- phase18_prepare_gallery_output_dir(output_dir)

  inputs <- phase18_write_count_mu_re_gallery_inputs(
    pilot = pilot,
    output_dir = output_dir,
    overwrite = overwrite
  )

  rendered <- rmarkdown::render(
    input = template,
    output_file = output_file,
    output_dir = output_dir,
    intermediates_dir = output_dir,
    quiet = TRUE,
    params = list(
      aggregate_csv = inputs$aggregate_csv,
      replicate_csv = inputs$replicate_csv,
      coverage_csv = inputs$coverage_csv,
      manifest_csv = inputs$manifest_csv,
      failures_csv = inputs$failures_csv,
      notes = notes
    )
  )

  list(
    output_file = rendered,
    inputs = inputs
  )
}

phase18_assert_gallery_output_dir <- function(output_dir) {
  if (
    !is.character(output_dir) ||
      length(output_dir) != 1L ||
      is.na(output_dir) ||
      !nzchar(trimws(output_dir))
  ) {
    stop("`output_dir` must be one non-empty path string.", call. = FALSE)
  }
  if (file.exists(output_dir) && !dir.exists(output_dir)) {
    stop("`output_dir` must name a directory, not a file.", call. = FALSE)
  }
  invisible(output_dir)
}

phase18_prepare_gallery_output_dir <- function(output_dir) {
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  }
  if (!dir.exists(output_dir)) {
    stop("Could not create `output_dir`: ", output_dir, call. = FALSE)
  }
  normalizePath(output_dir, mustWork = TRUE)
}

phase18_assert_gallery_overwrite_flag <- function(overwrite) {
  if (
    !is.logical(overwrite) ||
      length(overwrite) != 1L ||
      is.na(overwrite)
  ) {
    stop("`overwrite` must be TRUE or FALSE.", call. = FALSE)
  }
  invisible(overwrite)
}

phase18_gallery_input_paths <- function(output_dir) {
  list(
    aggregate_csv = file.path(output_dir, "count-mu-aggregate.csv"),
    replicate_csv = file.path(output_dir, "count-mu-replicates.csv"),
    coverage_csv = file.path(output_dir, "count-mu-coverage.csv"),
    manifest_csv = file.path(output_dir, "count-mu-manifest.csv"),
    failures_csv = file.path(output_dir, "count-mu-failures.csv")
  )
}

phase18_assert_gallery_overwrite <- function(paths, overwrite) {
  phase18_assert_gallery_overwrite_flag(overwrite)
  valid_paths <- is.character(paths) ||
    (is.list(paths) && !is.data.frame(paths) && all(vapply(
      paths,
      function(path) is.character(path) && length(path) == 1L,
      logical(1)
    )))
  if (!valid_paths || length(paths) == 0L) {
    stop("`paths` must contain non-empty path strings.", call. = FALSE)
  }
  path_values <- unlist(paths, use.names = FALSE)
  if (anyNA(path_values) || any(!nzchar(trimws(path_values)))) {
    stop("`paths` must contain non-empty path strings.", call. = FALSE)
  }
  if (any(dir.exists(path_values))) {
    stop("Gallery input paths must not name existing directories.", call. = FALSE)
  }
  existing <- path_values[file.exists(path_values)]
  if (!overwrite && length(existing) > 0L) {
    stop(
      "Gallery input file already exists: ",
      paste(existing, collapse = ", "),
      call. = FALSE
    )
  }
  invisible(paths)
}

phase18_gallery_failure_table <- function(x) {
  if (is.data.frame(x) && ncol(x) > 0L) {
    return(x)
  }
  data.frame(
    cell_id = character(),
    replicate = integer(),
    seed = integer(),
    status = character(),
    severity = character(),
    message = character(),
    skipped = logical(),
    stringsAsFactors = FALSE
  )
}
