# Persist a power-grid runner result to CSV artifacts plus a manifest.
#
# The writer can also be sourced independently of the grid engine. Keep its
# validation local and accept the minimal tables used by lightweight runners.
# Contract: docs/design/154-phase-18-power-simulation-plan.md.

phase18_power_output_string <- function(x, name) {
  if (!is.character(x) || length(x) != 1L || !is.null(dim(x)) ||
      is.na(x) || !nzchar(trimws(x))) {
    stop("`", name, "` must be one non-empty string.", call. = FALSE)
  }
  invisible(x)
}

phase18_power_output_prefix <- function(prefix) {
  phase18_power_output_string(prefix, "prefix")
  if (prefix %in% c(".", "..") || grepl("/", prefix, fixed = TRUE) ||
      grepl("\\", prefix, fixed = TRUE) || grepl("[[:cntrl:]]", prefix) ||
      grepl("^[A-Za-z]:", prefix)) {
    stop("`prefix` must be a filename prefix without path components.",
         call. = FALSE)
  }
  invisible(prefix)
}

phase18_power_grid_paths <- function(table_dir, prefix) {
  phase18_power_output_string(table_dir, "table_dir")
  phase18_power_output_prefix(prefix)
  list(
    power_csv = file.path(table_dir, paste0(prefix, "-power.csv")),
    curve_csv = file.path(table_dir, paste0(prefix, "-curve.csv")),
    sample_size_csv = file.path(table_dir, paste0(prefix, "-sample-size.csv")),
    conditions_csv = file.path(table_dir, paste0(prefix, "-conditions.csv")),
    replicate_csv = file.path(table_dir, paste0(prefix, "-replicates.csv"))
  )
}

phase18_power_grid_manifest <- function(surface, paths) {
  phase18_power_output_string(surface, "surface")
  if ((!is.list(paths) && !is.character(paths)) || is.data.frame(paths) ||
      !is.null(dim(paths)) || !length(paths) || is.null(names(paths)) ||
      anyNA(names(paths)) || any(!nzchar(trimws(names(paths)))) ||
      anyDuplicated(names(paths))) {
    stop("`paths` must be a non-empty collection with unique artifact names.",
         call. = FALSE)
  }
  files <- vapply(paths, function(p) {
    phase18_power_output_string(p, "paths")
    unname(p)
  }, character(1L), USE.NAMES = FALSE)
  names(files) <- names(paths)
  if (anyDuplicated(files)) {
    stop("`paths` must contain distinct artifact paths.", call. = FALSE)
  }
  if (any(dir.exists(files))) {
    stop("`paths` must refer to files, not directories.", call. = FALSE)
  }
  present <- file.exists(files)
  n_rows <- vapply(seq_along(files), function(i) {
    if (!present[[i]]) {
      return(NA_integer_)
    }
    p <- files[[i]]
    tryCatch(
      nrow(utils::read.csv(p, stringsAsFactors = FALSE, check.names = FALSE)),
      error = function(e) {
        stop("Cannot read power grid artifact `", p, "`: ",
             conditionMessage(e), call. = FALSE)
      }
    )
  }, integer(1L))
  data.frame(
    surface = surface,
    artifact = names(files),
    path = unname(files),
    exists = unname(present),
    n_rows = unname(n_rows),
    stringsAsFactors = FALSE
  )
}

phase18_power_output_table <- function(x, name, required,
                                       allow_empty = FALSE) {
  if (!is.data.frame(x) || !ncol(x) || (!allow_empty && !nrow(x))) {
    stop("`", name, "` must be a ", if (!allow_empty) "non-empty " else "",
         "data frame with columns.", call. = FALSE)
  }
  nm <- names(x)
  if (anyNA(nm) || any(!nzchar(trimws(nm))) || anyDuplicated(nm)) {
    stop("`", name, "` must have unique non-empty column names.", call. = FALSE)
  }
  absent <- setdiff(required, nm)
  if (length(absent)) {
    stop("`", name, "` is missing required column(s): ",
         paste(absent, collapse = ", "), ".", call. = FALSE)
  }
  if (any(vapply(x, function(column) {
    !is.atomic(column) || !is.null(dim(column)) || length(column) != nrow(x)
  }, logical(1L)))) {
    stop("`", name, "` must have CSV-compatible vector columns.", call. = FALSE)
  }
  invisible(x)
}

phase18_power_output_tables <- function(result) {
  required <- c("surface", "power", "curve", "sample_size", "registry", "summary")
  if (!is.list(result) || is.data.frame(result) ||
      !all(required %in% names(result)) || anyDuplicated(names(result))) {
    stop("`result` must be a power-grid runner result list with ",
         paste(required, collapse = ", "), ".", call. = FALSE)
  }
  phase18_power_output_string(result[["surface"]], "surface")
  registry <- result[["registry"]]
  if (!is.list(registry) || is.data.frame(registry) ||
      !"cells" %in% names(registry) || anyDuplicated(names(registry))) {
    stop("`result$registry` must be a list containing cells.", call. = FALSE)
  }
  tables <- list(
    power_csv = result[["power"]],
    curve_csv = result[["curve"]],
    sample_size_csv = result[["sample_size"]],
    conditions_csv = registry[["cells"]],
    replicate_csv = result[["summary"]]
  )
  phase18_power_output_table(tables$power_csv, "result$power", "power")
  phase18_power_output_table(tables$curve_csv, "result$curve", "power",
                             allow_empty = TRUE)
  phase18_power_output_table(tables$sample_size_csv, "result$sample_size",
                             "status", allow_empty = TRUE)
  phase18_power_output_table(tables$conditions_csv, "result$registry$cells",
                             "cell_id")
  phase18_power_output_table(tables$replicate_csv, "result$summary", "cell_id")
  for (key in c("power_csv", "curve_csv")) {
    value <- tables[[key]][["power"]]
    # Missing power is meaningful when no intervals were usable.
    if ((!is.numeric(value) && !(is.logical(value) && all(is.na(value)))) ||
        any(is.infinite(value)) || any(value < 0 | value > 1, na.rm = TRUE)) {
      stop("`", key, "` power must be numeric in [0, 1] or missing.",
           call. = FALSE)
    }
  }
  ids <- tables$conditions_csv[["cell_id"]]
  if (anyNA(ids) || any(!nzchar(trimws(as.character(ids)))) ||
      anyDuplicated(ids)) {
    stop("`result$registry$cells` must have unique non-missing cell_id values.",
         call. = FALSE)
  }
  for (key in c("power_csv", "replicate_csv")) {
    if ("cell_id" %in% names(tables[[key]])) {
      x <- tables[[key]][["cell_id"]]
      if (anyNA(x) || any(!x %in% ids)) {
        stop("`", key, "` contains missing or unknown cell_id values.",
             call. = FALSE)
      }
    }
  }
  if ("sample_size_column" %in% names(result)) {
    column <- result[["sample_size_column"]]
    phase18_power_output_string(column, "sample_size_column")
    for (key in c("conditions_csv", "curve_csv")) {
      if (!column %in% names(tables[[key]])) {
        stop("`", key, "` is missing sample-size column `", column, "`.",
             call. = FALSE)
      }
      x <- tables[[key]][[column]]
      if (!is.numeric(x) || any(!is.finite(x)) || any(x <= 0) ||
          any(x != floor(x)) || any(x > .Machine$integer.max)) {
        stop("`", column, "` must contain positive finite whole numbers.",
             call. = FALSE)
      }
    }
  }
  tables
}

phase18_power_output_entry_exists <- function(paths) {
  # file.exists() follows symlinks and misses dangling directory entries.
  links <- Sys.readlink(paths)
  (!is.na(links) & nzchar(links)) | file.exists(paths) | dir.exists(paths)
}

phase18_power_output_plan <- function(output_dir, prefix, overwrite,
                                      create = FALSE) {
  phase18_power_output_string(output_dir, "output_dir")
  phase18_power_output_prefix(prefix)
  if (!is.logical(overwrite) || length(overwrite) != 1L ||
      !is.null(dim(overwrite)) || is.na(overwrite)) {
    stop("`overwrite` must be TRUE or FALSE.", call. = FALSE)
  }
  if (file.exists(output_dir) && !dir.exists(output_dir)) {
    stop("`output_dir` must be a directory, not a file.", call. = FALSE)
  }
  if (create && !dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
    if (!dir.exists(output_dir)) {
      stop("Cannot create `output_dir`: ", output_dir, call. = FALSE)
    }
  }
  if (dir.exists(output_dir)) {
    output_dir <- normalizePath(output_dir, mustWork = TRUE)
  }
  table_dir <- file.path(output_dir, "tables")
  if (file.exists(table_dir) && !dir.exists(table_dir)) {
    stop("Power grid tables path is not a directory: ", table_dir,
         call. = FALSE)
  }
  if (create && !dir.exists(table_dir)) {
    dir.create(table_dir, recursive = TRUE, showWarnings = FALSE)
    if (!dir.exists(table_dir)) {
      stop("Cannot create power grid tables directory: ", table_dir,
           call. = FALSE)
    }
  }
  paths <- phase18_power_grid_paths(table_dir, prefix)
  manifest_csv <- file.path(table_dir, paste0(prefix, "-manifest.csv"))
  destinations <- c(unlist(paths, use.names = FALSE), manifest_csv)
  if (any(dir.exists(destinations))) {
    stop("Power grid output path is a directory: ",
         paste(destinations[dir.exists(destinations)], collapse = ", "),
         call. = FALSE)
  }
  existing <- destinations[phase18_power_output_entry_exists(destinations)]
  if (!overwrite && length(existing)) {
    stop("Power grid output already exists: ", paste(existing, collapse = ", "),
         call. = FALSE)
  }
  list(output_dir = output_dir, table_dir = table_dir, paths = paths,
       manifest_csv = manifest_csv, destinations = destinations)
}

phase18_power_output_csv <- function(x, path) {
  # Treat write/close warnings (including a full filesystem) as failures.
  withCallingHandlers(
    utils::write.csv(x, path, row.names = FALSE),
    warning = function(w) stop(conditionMessage(w), call. = FALSE)
  )
}

phase18_power_output_move <- function(from, to) {
  isTRUE(suppressWarnings(file.rename(from, to)))
}

phase18_power_output_publish <- function(staged, destinations, stage,
                                         overwrite) {
  # Both the staged files and backups live on the destination filesystem.
  # Publish the manifest last; restore prior files on ordinary I/O errors.
  backups <- file.path(stage, paste0("backup-", seq_along(destinations)))
  saved <- installed <- rep(FALSE, length(destinations))
  committed <- FALSE
  on.exit({
    if (!committed) {
      failed <- character()
      # Remove newly installed files, starting with the manifest.
      for (i in rev(seq_along(destinations))) {
        if (installed[[i]] &&
            phase18_power_output_entry_exists(destinations[[i]])) {
          if (unlink(destinations[[i]], expand = FALSE) != 0L) {
            failed <- c(failed, destinations[[i]])
          }
        }
      }
      # Restore artifacts first. Never advertise an incompletely restored batch.
      for (i in seq_along(destinations)) {
        if (i == length(destinations) && length(failed)) {
          break
        }
        if (saved[[i]]) {
          if (!phase18_power_output_move(backups[[i]], destinations[[i]])) {
            failed <- c(failed, destinations[[i]])
          }
        }
      }
      if (length(failed)) {
        warning("Power grid rollback incomplete; inspect backups in ", stage,
                ": ", paste(unique(failed), collapse = ", "), call. = FALSE)
      }
    }
  }, add = TRUE)
  # Remove the old manifest first so it cannot advertise a mixed batch.
  for (i in rev(seq_along(destinations))) {
    dest <- destinations[[i]]
    if (dir.exists(dest)) {
      stop("Power grid output path is a directory: ", dest, call. = FALSE)
    }
    if (phase18_power_output_entry_exists(dest)) {
      if (!overwrite) {
        stop("Power grid output already exists: ", dest, call. = FALSE)
      }
      if (!phase18_power_output_move(dest, backups[[i]])) {
        stop("Cannot back up power grid output: ", dest, call. = FALSE)
      }
      saved[[i]] <- TRUE
    }
  }
  for (i in seq_along(destinations)) {
    dest <- destinations[[i]]
    if (phase18_power_output_entry_exists(dest) ||
        !phase18_power_output_move(staged[[i]], dest)) {
      stop("Cannot publish power grid output: ", dest, call. = FALSE)
    }
    installed[[i]] <- TRUE
  }
  committed <- TRUE
  invisible(TRUE)
}

phase18_write_power_grid_tables <- function(
  result,
  output_dir,
  prefix = "power",
  overwrite = FALSE
) {
  tables <- phase18_power_output_tables(result)
  plan <- phase18_power_output_plan(output_dir, prefix, overwrite, create = TRUE)
  output_dir <- plan$output_dir
  table_dir <- plan$table_dir
  paths <- plan$paths
  manifest_csv <- plan$manifest_csv

  # Serialize cooperating writers of the same prefix, including overwrites.
  lock <- file.path(table_dir, paste0(".", prefix, "-power-grid.lock"))
  if (!dir.create(lock, showWarnings = FALSE)) {
    stop("Cannot acquire power grid output lock: ", lock, call. = FALSE)
  }
  on.exit(unlink(lock, recursive = TRUE, expand = FALSE), add = TRUE)
  stage <- tempfile(pattern = ".power-grid-", tmpdir = table_dir)
  if (!dir.create(stage, showWarnings = FALSE)) {
    stop("Cannot create power grid staging directory.", call. = FALSE)
  }
  completed <- FALSE
  on.exit({
    # Only the publisher's exact backup paths indicate retained backups.
    backups <- file.path(stage, paste0("backup-", seq_along(plan$destinations)))
    if (completed || !any(phase18_power_output_entry_exists(backups))) {
      unlink(stage, recursive = TRUE, expand = FALSE)
    }
  }, add = TRUE)
  staged_paths <- phase18_power_grid_paths(stage, prefix)
  for (key in names(tables)) {
    phase18_power_output_csv(tables[[key]], staged_paths[[key]])
  }
  manifest <- phase18_power_grid_manifest(result$surface, staged_paths)
  expected <- unname(vapply(tables, nrow, integer(1L)))
  if (!all(manifest$exists) || !identical(manifest$n_rows, expected) ||
      !identical(manifest$artifact, names(paths))) {
    stop("Staged power grid artifact metadata does not match the input tables.",
         call. = FALSE)
  }
  manifest$path <- unlist(paths, use.names = FALSE)
  staged_manifest <- file.path(stage, paste0(prefix, "-manifest.csv"))
  phase18_power_output_csv(manifest, staged_manifest)
  check <- utils::read.csv(staged_manifest, stringsAsFactors = FALSE,
                           colClasses = "character", na.strings = character())
  if (!identical(names(check), names(manifest)) ||
      nrow(check) != nrow(manifest) ||
      !all(vapply(names(manifest), function(key) {
        identical(check[[key]], as.character(manifest[[key]]))
      }, logical(1L)))) {
    stop("Staged power grid manifest failed verification.", call. = FALSE)
  }
  phase18_power_output_publish(
    c(unlist(staged_paths, use.names = FALSE), staged_manifest),
    plan$destinations, stage, overwrite
  )
  completed <- TRUE
  list(
    surface = result$surface,
    output_dir = output_dir,
    table_dir = table_dir,
    paths = paths,
    manifest_csv = manifest_csv,
    manifest = manifest,
    result = result
  )
}

phase18_run_and_write_power_grid <- function(
  run_fun,
  output_dir,
  prefix,
  n_rep = 5L,
  master_seed = 20260602L,
  overwrite = FALSE,
  cores = 1L,
  backend = "none",
  ...
) {
  if (missing(run_fun) || !is.function(run_fun)) {
    stop("`run_fun` must be a function.", call. = FALSE)
  }
  inputs <- list(n_rep = n_rep, master_seed = master_seed, cores = cores)
  for (name in names(inputs)) {
    x <- inputs[[name]]
    if (!is.numeric(x) || length(x) != 1L || !is.null(dim(x)) ||
        !is.finite(x) || x <= 0 || x != floor(x) ||
        x > .Machine$integer.max) {
      stop("`", name, "` must be a positive finite whole number within the integer range.",
           call. = FALSE)
    }
  }
  phase18_power_output_string(backend, "backend")
  # Reject malformed paths and known collisions before expensive simulation.
  phase18_power_output_plan(output_dir, prefix, overwrite)
  result <- run_fun(
    n_rep = n_rep,
    master_seed = master_seed,
    cores = cores,
    backend = backend,
    ...
  )
  phase18_write_power_grid_tables(
    result,
    output_dir = output_dir,
    prefix = prefix,
    overwrite = overwrite
  )
}

phase18_write_gaussian_ls_power_grid_outputs <- function(
  output_dir,
  n_rep = 5L,
  master_seed = 20260602L,
  overwrite = FALSE,
  cores = 1L,
  backend = "none"
) {
  phase18_run_and_write_power_grid(
    run_fun = phase18_run_gaussian_ls_power,
    output_dir = output_dir,
    prefix = "gaussian-ls-power",
    n_rep = n_rep,
    master_seed = master_seed,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
}

phase18_write_meta_v_power_grid_outputs <- function(
  output_dir,
  n_rep = 5L,
  master_seed = 20260602L,
  overwrite = FALSE,
  cores = 1L,
  backend = "none"
) {
  phase18_run_and_write_power_grid(
    run_fun = phase18_run_meta_v_power,
    output_dir = output_dir,
    prefix = "meta-v-power",
    n_rep = n_rep,
    master_seed = master_seed,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
}

phase18_write_poisson_mu_re_power_grid_outputs <- function(
  output_dir,
  n_rep = 5L,
  master_seed = 20260602L,
  overwrite = FALSE,
  cores = 1L,
  backend = "none"
) {
  phase18_run_and_write_power_grid(
    run_fun = phase18_run_poisson_mu_re_power,
    output_dir = output_dir,
    prefix = "poisson-mu-re-power",
    n_rep = n_rep,
    master_seed = master_seed,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
}
