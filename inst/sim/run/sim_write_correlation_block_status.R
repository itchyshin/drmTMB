phase18_write_correlation_block_status_outputs <- function(
  output_dir,
  registry = phase18_read_structured_workflow_registry(),
  overwrite = FALSE
) {
  if (missing(output_dir) || !is.character(output_dir) ||
      length(output_dir) != 1L || !is.null(dim(output_dir)) ||
      is.na(output_dir) || !nzchar(trimws(output_dir))) {
    stop(
      "`output_dir` must be a non-empty, non-NA scalar character path.",
      call. = FALSE
    )
  }
  if (file.exists(output_dir) && !dir.exists(output_dir)) {
    stop("`output_dir` must not be an existing file.", call. = FALSE)
  }
  if (!is.logical(overwrite) || length(overwrite) != 1L ||
      !is.null(dim(overwrite)) || is.na(overwrite)) {
    stop("`overwrite` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.data.frame(registry)) {
    stop("`registry` must be a data.frame.", call. = FALSE)
  }
  phase18_assert_simple_grid_output_dir(output_dir)

  dirs <- phase18_prepare_simple_grid_dirs(output_dir)
  if (!is.list(dirs) || is.data.frame(dirs) ||
      sum(names(dirs) %in% "table_dir") != 1L ||
      !is.character(dirs[["table_dir"]]) ||
      length(dirs[["table_dir"]]) != 1L ||
      !is.null(dim(dirs[["table_dir"]])) ||
      is.na(dirs[["table_dir"]]) || !nzchar(trimws(dirs[["table_dir"]])) ||
      !dir.exists(dirs[["table_dir"]])) {
    stop(
      "Correlation-block status requires an existing `table_dir` directory.",
      call. = FALSE
    )
  }
  paths <- list(
    correlation_block_plan_csv = file.path(
      dirs$table_dir,
      "correlation-block-plan.csv"
    ),
    correlation_block_dispatch_csv = file.path(
      dirs$table_dir,
      "correlation-block-dispatch.csv"
    ),
    correlation_block_wrapper_targets_csv = file.path(
      dirs$table_dir,
      "correlation-block-wrapper-targets.csv"
    ),
    correlation_block_registry_summary_csv = file.path(
      dirs$table_dir,
      "correlation-block-registry-summary.csv"
    )
  )
  phase18_assert_correlation_block_status_paths(paths, dirs$table_dir)

  # Inspect the complete set before any CSV is opened, including late outputs.
  files <- unlist(paths, use.names = FALSE)
  links <- Sys.readlink(files)
  linked <- !is.na(links) & nzchar(links)
  existing <- file.exists(files) | linked
  if (!overwrite && any(existing)) {
    stop(
      "Correlation-block status output already exists: ",
      paste(files[existing], collapse = ", "),
      ". Set `overwrite = TRUE` to replace existing files.",
      call. = FALSE
    )
  }
  if (any(linked)) {
    stop(
      "Correlation-block status output path is a symbolic link: ",
      paste(files[linked], collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  directories <- dir.exists(files)
  if (any(directories)) {
    stop(
      "Correlation-block status output path is a directory: ",
      paste(files[directories], collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  phase18_assert_simple_grid_overwrite(
    paths,
    unname(overwrite),
    "Correlation-block status"
  )

  plan <- phase18_correlation_block_workflow_plan(registry)
  if (!is.data.frame(plan) || sum(names(plan) %in% "actions_task") != 1L ||
      !is.atomic(plan[["actions_task"]]) ||
      !is.null(dim(plan[["actions_task"]])) ||
      length(plan[["actions_task"]]) != nrow(plan)) {
    stop(
      "The correlation-block workflow plan must be a data.frame with an `actions_task` vector.",
      call. = FALSE
    )
  }
  phase18_assert_correlation_block_status_table(plan, "workflow plan")
  dispatch <- plan[!is.na(plan[["actions_task"]]), , drop = FALSE]
  targets <- phase18_correlation_block_wrapper_target_plan(registry)
  if (!is.data.frame(targets)) {
    stop(
      "The correlation-block wrapper target plan must be a data.frame.",
      call. = FALSE
    )
  }
  summary <- phase18_structured_workflow_registry_summary(
    registry,
    by = c("workflow_lane", "admission_status")
  )
  if (!is.data.frame(summary) ||
      sum(names(summary) %in% "workflow_lane") != 1L ||
      !is.atomic(summary[["workflow_lane"]]) ||
      !is.null(dim(summary[["workflow_lane"]])) ||
      length(summary[["workflow_lane"]]) != nrow(summary)) {
    stop(
      "The registry summary must be a data.frame with a `workflow_lane` vector.",
      call. = FALSE
    )
  }
  phase18_assert_correlation_block_status_table(summary, "registry summary")
  summary <- summary[
    summary[["workflow_lane"]] %in% "correlation_blocks",
    ,
    drop = FALSE
  ]
  row.names(summary) <- NULL

  tables <- list(plan, dispatch, targets, summary)
  for (i in seq_along(tables)) {
    phase18_assert_correlation_block_status_table(tables[[i]], names(paths)[[i]])
  }
  for (i in seq_along(paths)) {
    tryCatch(
      utils::write.csv(tables[[i]], paths[[i]], row.names = FALSE),
      error = function(e) {
        stop(
          "Could not write correlation-block status file `", paths[[i]],
          "`: ", conditionMessage(e),
          call. = FALSE
        )
      }
    )
  }
  phase18_assert_correlation_block_status_paths(
    paths,
    dirs$table_dir,
    must_exist = TRUE
  )

  list(
    surface = "phase18_correlation_block_status",
    output_dir = dirs$output_dir,
    table_dir = dirs$table_dir,
    paths = paths,
    artifact_manifest = phase18_grid_artifact_manifest(
      "phase18_correlation_block_status",
      paths
    ),
    plan = plan,
    dispatch = dispatch,
    wrapper_targets = targets,
    registry_summary = summary
  )
}

phase18_assert_correlation_block_status_table <- function(table, label) {
  columns <- names(table)
  if (anyNA(columns) || any(!nzchar(trimws(columns))) ||
      anyDuplicated(columns) != 0L) {
    stop(
      "Invalid correlation-block status column names in ", label,
      ": names must be non-blank and unique.",
      call. = FALSE
    )
  }
  valid <- vapply(table, function(x) {
    is.atomic(x) && is.null(dim(x)) && length(x) == nrow(table)
  }, logical(1))
  if (any(!valid)) {
    stop(
      "Invalid correlation-block status CSV columns in ", label, ": ",
      paste(columns[!valid], collapse = ", "),
      ". Columns must be atomic vectors.",
      call. = FALSE
    )
  }
  invisible(table)
}

phase18_assert_correlation_block_status_paths <- function(
  paths,
  table_dir,
  must_exist = FALSE
) {
  expected <- c(
    correlation_block_plan_csv = "correlation-block-plan.csv",
    correlation_block_dispatch_csv = "correlation-block-dispatch.csv",
    correlation_block_wrapper_targets_csv = "correlation-block-wrapper-targets.csv",
    correlation_block_registry_summary_csv = "correlation-block-registry-summary.csv"
  )
  if (!is.character(table_dir) || length(table_dir) != 1L ||
      !is.null(dim(table_dir)) || is.na(table_dir) ||
      !nzchar(trimws(table_dir))) {
    stop("`table_dir` must be a non-empty scalar character path.", call. = FALSE)
  }
  if (!is.logical(must_exist) || length(must_exist) != 1L ||
      !is.null(dim(must_exist)) || is.na(must_exist)) {
    stop("`must_exist` must be TRUE or FALSE.", call. = FALSE)
  }
  valid_path <- function(x) {
    is.character(x) && length(x) == 1L && is.null(dim(x)) &&
      !is.na(x) && nzchar(trimws(x))
  }
  if (!is.list(paths) || is.data.frame(paths) ||
      !identical(names(paths), names(expected)) ||
      !all(vapply(paths, valid_path, logical(1)))) {
    stop("Invalid correlation-block status paths schema.", call. = FALSE)
  }
  files <- unlist(paths, use.names = FALSE)
  if (!identical(files, unname(file.path(table_dir, expected)))) {
    stop(
      "Correlation-block status paths do not match the expected file schema.",
      call. = FALSE
    )
  }
  if (must_exist) {
    missing_files <- !file.exists(files) | dir.exists(files)
    if (any(missing_files)) {
      stop(
        "Missing correlation-block status output files: ",
        paste(files[missing_files], collapse = ", "),
        ".",
        call. = FALSE
      )
    }
  }
  invisible(paths)
}
