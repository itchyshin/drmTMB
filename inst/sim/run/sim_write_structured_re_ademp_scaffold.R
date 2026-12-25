phase18_write_structured_re_ademp_scaffold <- function(
  output_dir,
  conditions = NULL,
  n_rep = 500L,
  master_seed = 20260622L,
  overwrite = FALSE,
  level = 0.95,
  target_mcse = 0.01,
  ...
) {
  if (missing(output_dir)) {
    stop("`output_dir` must be a non-empty scalar character path.", call. = FALSE)
  }
  phase18_assert_structured_re_ademp_directory(output_dir, "output_dir")
  if (!is.logical(overwrite) || length(overwrite) != 1L ||
      !is.null(dim(overwrite)) || is.na(overwrite)) {
    stop("`overwrite` must be TRUE or FALSE.", call. = FALSE)
  }

  finite_scalar <- function(x) {
    is.numeric(x) && !is.complex(x) && length(x) == 1L &&
      is.null(dim(x)) && is.finite(x)
  }
  if (!finite_scalar(n_rep) || n_rep < 1 || n_rep != trunc(n_rep) ||
      n_rep > .Machine$integer.max) {
    stop(
      "`n_rep` must be a positive finite integer-valued scalar of at least 1 within the R integer range.",
      call. = FALSE
    )
  }
  if (!finite_scalar(master_seed) || master_seed != trunc(master_seed) ||
      abs(as.double(master_seed)) > .Machine$integer.max) {
    stop(
      "`master_seed` must be a finite integer-valued scalar within the R integer range.",
      call. = FALSE
    )
  }
  if (!finite_scalar(level) || level <= 0 || level >= 1) {
    stop(
      "`level` must be a finite numeric scalar strictly between 0 and 1.",
      call. = FALSE
    )
  }
  if (!finite_scalar(target_mcse) || target_mcse <= 0) {
    stop(
      "`target_mcse` must be a finite positive numeric scalar greater than 0.",
      call. = FALSE
    )
  }
  if (!is.null(conditions) &&
      (!is.data.frame(conditions) || nrow(conditions) == 0L ||
       ncol(conditions) == 0L)) {
    stop(
      "`conditions` must be NULL or a non-empty data.frame.",
      call. = FALSE
    )
  }
  if (!is.null(conditions) &&
      (anyNA(names(conditions)) || any(!nzchar(trimws(names(conditions)))) ||
       anyDuplicated(names(conditions)) != 0L)) {
    stop(
      "`conditions` must have non-blank, unique column names.",
      call. = FALSE
    )
  }
  phase18_assert_simple_grid_output_dir(output_dir)

  dirs <- phase18_prepare_simple_grid_dirs(output_dir)
  if (!is.list(dirs) || is.data.frame(dirs) ||
      sum(names(dirs) %in% "table_dir") != 1L) {
    stop("Could not prepare the scaffold `table_dir`.", call. = FALSE)
  }
  paths <- phase18_structured_re_ademp_scaffold_paths(dirs[["table_dir"]])
  if (!dir.exists(dirs[["table_dir"]])) {
    stop("The scaffold `table_dir` does not exist.", call. = FALSE)
  }

  # Perform the entire collision check before constructing or writing tables.
  files <- unlist(paths, use.names = FALSE)
  links <- Sys.readlink(files)
  linked <- !is.na(links) & nzchar(links)
  existing <- file.exists(files) | linked
  if (!overwrite && any(existing)) {
    stop(
      "Structured RE ADEMP scaffold output already exists: ",
      paste(files[existing], collapse = ", "),
      ". Set `overwrite = TRUE` to replace existing files.",
      call. = FALSE
    )
  }
  if (any(linked)) {
    stop(
      "Structured RE ADEMP scaffold output path is a symbolic link: ",
      paste(files[linked], collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  directories <- dir.exists(files)
  if (any(directories)) {
    stop(
      "Structured RE ADEMP scaffold output path is a directory: ",
      paste(files[directories], collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  phase18_assert_simple_grid_overwrite(
    paths,
    unname(overwrite),
    "Structured RE ADEMP scaffold"
  )
  registry <- phase18_structured_re_ademp_registry(
    conditions = conditions,
    n_rep = n_rep,
    master_seed = master_seed,
    ...
  )
  policy <- phase18_structured_re_ademp_mcse_policy(
    level = level,
    target_mcse = target_mcse,
    planned_n_rep = n_rep
  )
  accounting_template <- phase18_structured_re_ademp_accounting_template()
  q4_interval_diagnostic_plan <- phase18_structured_re_q4_interval_diagnostic_plan(
    level = level,
    target_mcse = target_mcse,
    planned_n_rep = n_rep
  )
  pilot_summary <- phase18_structured_re_ademp_pilot_summary(registry)
  if (!is.list(registry) ||
      sum(names(registry) %in% "cells") != 1L ||
      sum(names(registry) %in% "seeds") != 1L) {
    stop("The scaffold registry must contain `cells` and `seeds`.", call. = FALSE)
  }
  if (!is.list(pilot_summary) ||
      sum(names(pilot_summary) %in% "replicates") != 1L ||
      sum(names(pilot_summary) %in% "denominators") != 1L) {
    stop(
      "The scaffold pilot summary must contain `replicates` and `denominators`.",
      call. = FALSE
    )
  }
  calibration_gate <- phase18_structured_re_ademp_calibration_gate(
    pilot_summary[["replicates"]],
    policy = policy
  )

  tables <- list(
    cells_csv = registry[["cells"]],
    seeds_csv = registry[["seeds"]],
    mcse_policy_csv = policy,
    accounting_template_csv = accounting_template,
    q4_interval_diagnostic_plan_csv = q4_interval_diagnostic_plan,
    pilot_replicates_csv = pilot_summary[["replicates"]],
    pilot_denominators_csv = pilot_summary[["denominators"]],
    calibration_gate_csv = calibration_gate
  )
  if (!identical(names(paths), names(tables))) {
    stop("Invalid structured RE ADEMP scaffold paths schema.", call. = FALSE)
  }
  invalid <- !vapply(tables, is.data.frame, logical(1))
  if (any(invalid)) {
    stop(
      "Structured RE ADEMP scaffold tables must be data.frames: ",
      paste(names(tables)[invalid], collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  # Validate every table before opening even the first destination.
  for (i in seq_along(tables)) {
    table <- tables[[i]]
    columns <- names(table)
    if (anyNA(columns) || any(!nzchar(trimws(columns))) ||
        anyDuplicated(columns) != 0L) {
      stop(
        "Invalid scaffold column names in ", names(tables)[[i]],
        ": names must be non-blank and unique.",
        call. = FALSE
      )
    }
    valid <- vapply(table, function(x) {
      is.atomic(x) && is.null(dim(x)) && length(x) == nrow(table)
    }, logical(1))
    if (any(!valid)) {
      stop(
        "Invalid scaffold CSV columns in ", names(tables)[[i]], ": ",
        paste(columns[!valid], collapse = ", "),
        ". Columns must be atomic vectors.",
        call. = FALSE
      )
    }
  }
  for (i in seq_along(paths)) {
    tryCatch(
      utils::write.csv(tables[[i]], paths[[i]], row.names = FALSE),
      error = function(e) {
        stop(
          "Could not write structured RE ADEMP scaffold file `", paths[[i]],
          "`: ", conditionMessage(e),
          call. = FALSE
        )
      }
    )
  }
  missing_files <- !file.exists(files) | dir.exists(files)
  if (any(missing_files)) {
    stop(
      "Missing structured RE ADEMP scaffold output files: ",
      paste(files[missing_files], collapse = ", "),
      ".",
      call. = FALSE
    )
  }

  list(
    surface = "structured_re_ademp_scaffold",
    output_dir = dirs$output_dir,
    result_dir = dirs$result_dir,
    table_dir = dirs$table_dir,
    paths = paths,
    registry = registry,
    mcse_policy = policy,
    accounting_template = accounting_template,
    q4_interval_diagnostic_plan = q4_interval_diagnostic_plan,
    pilot_replicates = pilot_summary$replicates,
    pilot_denominators = pilot_summary$denominators,
    calibration_gate = calibration_gate,
    artifact_manifest = phase18_grid_artifact_manifest(
      "structured_re_ademp_scaffold",
      paths
    )
  )
}

phase18_assert_structured_re_ademp_directory <- function(path, argument) {
  if (!is.character(path) || length(path) != 1L || !is.null(dim(path)) ||
      is.na(path) || !nzchar(trimws(path))) {
    stop(
      "`", argument, "` must be a non-empty, non-NA scalar character path.",
      call. = FALSE
    )
  }
  if (file.exists(path) && !dir.exists(path)) {
    stop("`", argument, "` must not be an existing file.", call. = FALSE)
  }
  invisible(path)
}

phase18_structured_re_ademp_scaffold_paths <- function(table_dir) {
  if (missing(table_dir)) {
    stop("`table_dir` must be a non-empty scalar character path.", call. = FALSE)
  }
  phase18_assert_structured_re_ademp_directory(table_dir, "table_dir")
  list(
    cells_csv = file.path(table_dir, "structured-re-ademp-cells.csv"),
    seeds_csv = file.path(table_dir, "structured-re-ademp-seeds.csv"),
    mcse_policy_csv = file.path(
      table_dir,
      "structured-re-ademp-mcse-policy.csv"
    ),
    accounting_template_csv = file.path(
      table_dir,
      "structured-re-ademp-accounting-template.csv"
    ),
    q4_interval_diagnostic_plan_csv = file.path(
      table_dir,
      "structured-re-q4-interval-diagnostic-plan.csv"
    ),
    pilot_replicates_csv = file.path(
      table_dir,
      "structured-re-ademp-pilot-replicates.csv"
    ),
    pilot_denominators_csv = file.path(
      table_dir,
      "structured-re-ademp-pilot-denominators.csv"
    ),
    calibration_gate_csv = file.path(
      table_dir,
      "structured-re-ademp-calibration-gate.csv"
    )
  )
}
