phase18_first_wave_table_artifacts <- function() {
  c(
    "aggregate_csv",
    "replicate_csv",
    "manifest_csv",
    "failures_csv",
    "wald_intervals_csv",
    "wald_coverage_csv",
    "profile_intervals_csv",
    "profile_coverage_csv",
    "bootstrap_intervals_csv",
    "bootstrap_coverage_csv",
    "interval_evidence_csv",
    "interval_diagnostics_csv",
    "interval_failures_csv"
  )
}

phase18_first_wave_string <- function(x) {
  is.character(x) && is.null(dim(x)) && length(x) == 1L &&
    !is.na(x) && nzchar(trimws(x))
}

phase18_first_wave_assert_flag <- function(x, name) {
  if (!is.logical(x) || !is.null(dim(x)) || length(x) != 1L || is.na(x)) {
    stop("`", name, "` must be TRUE or FALSE.", call. = FALSE)
  }
  invisible(x)
}

phase18_first_wave_assert_output_dir <- function(output_dir) {
  if (!phase18_first_wave_string(output_dir)) {
    stop("`output_dir` must be one non-empty path string.", call. = FALSE)
  }
  invisible(output_dir)
}

phase18_first_wave_prepare_directory <- function(output_dir) {
  phase18_first_wave_assert_output_dir(output_dir)
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  }
  if (!dir.exists(output_dir)) {
    stop("Cannot create `output_dir`: ", output_dir, call. = FALSE)
  }
  normalizePath(output_dir, mustWork = TRUE)
}

phase18_write_first_wave_table_bundle <- function(
  output_dir,
  grid_outputs,
  artifacts = phase18_first_wave_table_artifacts(),
  overwrite = FALSE
) {
  phase18_first_wave_assert_output_dir(output_dir)
  phase18_first_wave_assert_flag(overwrite, "overwrite")
  phase18_assert_first_wave_artifacts(artifacts)
  phase18_assert_first_wave_grid_outputs(grid_outputs)

  output_dir <- phase18_first_wave_prepare_directory(output_dir)
  paths <- phase18_first_wave_table_bundle_paths(output_dir, artifacts)
  paths$artifact_grain_status_csv <- file.path(
    output_dir, "phase18-first-wave-artifact-grain-status.csv"
  )
  phase18_assert_first_wave_table_bundle_overwrite(paths, overwrite)

  tables <- lapply(artifacts, function(artifact) {
    phase18_collect_first_wave_table(grid_outputs, artifact)
  })
  names(tables) <- artifacts
  grain_status <- phase18_first_wave_artifact_grain_status(
    grid_outputs = grid_outputs,
    artifacts = artifacts
  )
  for (artifact in artifacts) {
    phase18_write_first_wave_table_csv(tables[[artifact]], paths[[artifact]])
  }
  phase18_write_first_wave_table_csv(grain_status, paths$artifact_grain_status_csv)

  list(
    surface = "phase18_first_wave_table_bundle",
    output_dir = output_dir,
    paths = paths,
    artifact_manifest = phase18_grid_artifact_manifest(
      "phase18_first_wave_table_bundle", paths
    ),
    tables = tables,
    grain_status = grain_status
  )
}

phase18_write_first_wave_table_csv <- function(x, path) {
  fail <- function(e) {
    stop("Cannot write first-wave table CSV `", path, "`: ", conditionMessage(e),
         call. = FALSE)
  }
  tryCatch(utils::write.csv(x, path, row.names = FALSE),
           warning = fail, error = fail)
  invisible(path)
}

phase18_collect_first_wave_table <- function(grid_outputs, artifact) {
  phase18_assert_first_wave_grid_outputs(grid_outputs)
  phase18_assert_first_wave_artifacts(artifact)
  if (length(artifact) != 1L) {
    stop("`artifact` must be one artifact name.", call. = FALSE)
  }
  pieces <- list()
  index <- 0L
  for (grid_output in grid_outputs) {
    paths <- phase18_first_wave_grid_paths(grid_output)
    if (!artifact %in% names(paths)) {
      next
    }
    table <- phase18_read_first_wave_table(paths[[artifact]])
    if (nrow(table) == 0L) {
      next
    }
    index <- index + 1L
    table$source_surface <- phase18_first_wave_grid_surface(grid_output)
    table$source_artifact <- artifact
    pieces[[index]] <- table
  }
  if (length(pieces) == 0L) {
    return(data.frame(
      source_surface = character(),
      source_artifact = character(),
      stringsAsFactors = FALSE
    ))
  }
  phase18_row_bind_fill(pieces)
}

phase18_first_wave_artifact_grain_status <- function(
  grid_outputs,
  artifacts = phase18_first_wave_table_artifacts()
) {
  phase18_assert_first_wave_artifacts(artifacts)
  phase18_assert_first_wave_grid_outputs(grid_outputs)
  rows <- list()
  index <- 0L
  for (grid_output in grid_outputs) {
    paths <- phase18_first_wave_grid_paths(grid_output)
    surface <- phase18_first_wave_grid_surface(grid_output)
    for (artifact in artifacts) {
      index <- index + 1L
      path <- if (artifact %in% names(paths)) paths[[artifact]] else NA_character_
      rows[[index]] <- phase18_first_wave_artifact_grain_row(
        surface = surface, artifact = artifact, path = path
      )
    }
  }
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}

phase18_first_wave_artifact_grain_row <- function(surface, artifact, path) {
  if (!phase18_first_wave_string(surface)) {
    stop("`surface` must be one non-empty character string.", call. = FALSE)
  }
  if (!phase18_first_wave_string(artifact)) {
    stop("`artifact` must be one non-empty artifact name.", call. = FALSE)
  }
  if (!phase18_first_wave_string(path)) {
    path <- NA_character_
  }
  record <- function(n_row, grain, status, geometry) {
    phase18_first_wave_artifact_grain_record(
      surface = surface, artifact = artifact, path = path,
      n_row = n_row, artifact_grain = grain,
      grain_status = status, plot_geometry = geometry
    )
  }
  if (is.na(path) || !file.exists(path) || dir.exists(path)) {
    return(record(NA_integer_, NA_character_, "missing_artifact", "not_available"))
  }
  table <- phase18_read_first_wave_table(path)
  n <- nrow(table)
  if (!n) {
    return(record(0L, NA_character_, "empty_artifact", "not_available"))
  }
  if (!"artifact_grain" %in% names(table)) {
    return(record(n, NA_character_, "missing_grain", "grain_audit_needed"))
  }
  grain <- trimws(as.character(table[["artifact_grain"]]))
  grain <- sort(unique(grain[!is.na(grain) & nzchar(grain)]))
  if (!length(grain)) {
    return(record(n, NA_character_, "missing_grain", "grain_audit_needed"))
  }
  if (length(grain) > 1L) {
    return(record(n, paste(grain, collapse = ";"), "mixed_grain",
                  "grain_audit_needed"))
  }
  grain_status <- switch(
    grain,
    replicate = "replicate_ready",
    aggregate = "aggregate_only",
    "supporting_table"
  )
  plot_geometry <- switch(
    grain,
    replicate = "replicate_clouds_allowed",
    aggregate = "aggregate_points_bars_mcse_only",
    "table_only"
  )
  record(n, grain, grain_status, plot_geometry)
}

phase18_first_wave_artifact_grain_record <- function(
  surface,
  artifact,
  path,
  n_row,
  artifact_grain,
  grain_status,
  plot_geometry
) {
  replicate_cloud_allowed <- identical(plot_geometry, "replicate_clouds_allowed")
  data.frame(
    source_surface = surface,
    source_artifact = artifact,
    path = path,
    n_row = n_row,
    artifact_grain = artifact_grain,
    grain_status = grain_status,
    plot_geometry = plot_geometry,
    replicate_cloud_allowed = replicate_cloud_allowed,
    stringsAsFactors = FALSE
  )
}

phase18_first_wave_table_bundle_paths <- function(output_dir, artifacts) {
  phase18_first_wave_assert_output_dir(output_dir)
  phase18_assert_first_wave_artifacts(artifacts)
  # Artifact identifiers are unrestricted by the default selection, but
  # output filenames must remain within the bundle directory. In particular,
  # a reserved key would be silently replaced by the grain-status assignment.
  if (any(grepl("/", artifacts, fixed = TRUE)) ||
      any(grepl("\\", artifacts, fixed = TRUE))) {
    stop("`artifacts` used as output filenames must not contain path separators.",
         call. = FALSE)
  }
  stems <- sub("_csv$", "", artifacts)
  stems <- gsub("_", "-", stems, fixed = TRUE)
  if (any(stems == "artifact-grain-status")) {
    stop("`artifacts` must not collide with the reserved artifact grain status output.",
         call. = FALSE)
  }
  paths <- file.path(output_dir, paste0("phase18-first-wave-", stems, ".csv"))
  if (anyDuplicated(paths)) {
    stop("Table bundle output paths must be unique.", call. = FALSE)
  }
  stats::setNames(as.list(paths), artifacts)
}

phase18_assert_first_wave_table_bundle_overwrite <- function(paths, overwrite) {
  phase18_first_wave_assert_flag(overwrite, "overwrite")
  if ((!is.list(paths) && !is.character(paths)) || is.data.frame(paths) ||
      !is.null(dim(paths)) || !length(paths) ||
      !all(vapply(paths, phase18_first_wave_string, logical(1)))) {
    stop("Table bundle `paths` must contain non-empty path strings.",
         call. = FALSE)
  }
  path_values <- unlist(paths, use.names = FALSE)
  if (anyDuplicated(path_values)) {
    stop("Table bundle output paths must be unique.", call. = FALSE)
  }
  existing <- path_values[file.exists(path_values)]
  if (!overwrite && length(existing) > 0L) {
    stop(
      "Phase 18 first-wave table bundle output already exists: ",
      paste(existing, collapse = ", "),
      call. = FALSE
    )
  }
  blocked <- existing[dir.exists(existing) | file.access(existing, 2L) != 0L]
  if (length(blocked)) {
    stop("Table bundle target is not a writable file: ",
         paste(blocked, collapse = ", "), call. = FALSE)
  }
  parents <- unique(dirname(path_values))
  blocked <- parents[(file.exists(parents) & !dir.exists(parents)) |
                       (dir.exists(parents) & file.access(parents, 2L) != 0L)]
  if (length(blocked)) {
    stop("Table bundle output directory is not writable: ",
         paste(blocked, collapse = ", "), call. = FALSE)
  }
  invisible(paths)
}

phase18_assert_first_wave_grid_outputs <- function(grid_outputs) {
  if (!is.list(grid_outputs) || is.data.frame(grid_outputs) ||
      !is.null(dim(grid_outputs)) || length(grid_outputs) == 0L) {
    stop("`grid_outputs` must be a non-empty list.", call. = FALSE)
  }
  for (i in seq_along(grid_outputs)) {
    entry <- grid_outputs[[i]]
    if (!is.list(entry) || is.data.frame(entry) || !is.null(dim(entry)) ||
        is.null(names(entry)) || anyNA(names(entry)) ||
        any(!nzchar(trimws(names(entry)))) || anyDuplicated(names(entry))) {
      stop("Each `grid_outputs` entry must be a named list containing `surface` ",
           "and a named `paths` list (entry ", i, ").", call. = FALSE)
    }
    phase18_first_wave_grid_paths(entry)
    phase18_first_wave_grid_surface(entry)
  }
  invisible(grid_outputs)
}

phase18_assert_first_wave_artifacts <- function(artifacts) {
  if (!is.character(artifacts) || !is.null(dim(artifacts)) ||
      length(artifacts) == 0L || anyNA(artifacts) ||
      any(!nzchar(trimws(artifacts)))) {
    stop("`artifacts` must be a non-empty character vector.", call. = FALSE)
  }
  if (anyDuplicated(artifacts)) {
    stop("`artifacts` must contain unique names; duplicates are not allowed.",
         call. = FALSE)
  }
  # The default table selection is not a whitelist. Grid producers and
  # grain audits may supply additional artifact names.
  invisible(artifacts)
}

phase18_first_wave_grid_paths <- function(grid_output) {
  paths <- if (is.list(grid_output) && !is.data.frame(grid_output)) {
    grid_output[["paths"]]
  } else {
    NULL
  }
  if (is.null(paths) || !is.list(paths) || is.data.frame(paths) ||
      !is.null(dim(paths)) ||
      (length(paths) > 0L &&
       (is.null(names(paths)) || anyNA(names(paths)) ||
        any(!nzchar(trimws(names(paths)))) || anyDuplicated(names(paths))))) {
    stop("Each grid output must contain a named `paths` list.", call. = FALSE)
  }
  valid <- vapply(paths, phase18_first_wave_string, logical(1))
  if (!all(valid)) {
    stop("Grid `paths` must contain one non-empty character path per entry: ",
         paste(names(paths)[!valid], collapse = ", "), call. = FALSE)
  }
  paths
}

phase18_first_wave_grid_surface <- function(grid_output) {
  surface <- if (is.list(grid_output) && !is.data.frame(grid_output)) {
    grid_output[["surface"]]
  } else {
    NULL
  }
  if (!phase18_first_wave_string(surface)) {
    stop("Each grid output must contain one non-empty `surface` string.",
         call. = FALSE)
  }
  surface
}

phase18_read_first_wave_table <- function(path) {
  empty <- function() data.frame(stringsAsFactors = FALSE)
  if (!phase18_first_wave_string(path) || !file.exists(path) ||
      dir.exists(path) || file.access(path, 4L) != 0L) {
    return(empty())
  }
  size <- file.size(path)
  if (is.na(size) || !is.finite(size) || size <= 0) {
    return(empty())
  }
  # A malformed source is unavailable to the collector. A header-only CSV,
  # in contrast, retains its schema so strict reports can distinguish it.
  tryCatch({
    lines <- readLines(path, warn = FALSE)
    if (!length(lines) || !any(nzchar(trimws(lines)))) {
      return(empty())
    }
    con <- textConnection(lines)
    on.exit(close(con), add = TRUE)
    widths <- utils::count.fields(con, sep = ",", quote = "\"",
                                  comment.char = "", blank.lines.skip = TRUE)
    # Quoted multiline fields have NA widths on continuation boundaries.
    if (!length(widths) || is.na(widths[length(widths)])) {
      return(empty())
    }
    widths <- widths[!is.na(widths)]
    if (!length(widths) || widths[1L] < 1L || any(widths != widths[1L])) {
      return(empty())
    }
    table <- utils::read.csv(text = lines, stringsAsFactors = FALSE,
                             check.names = FALSE, fill = FALSE)
    columns <- names(table)
    if (!length(columns) || anyNA(columns) || any(!nzchar(trimws(columns))) ||
        anyDuplicated(columns)) {
      return(empty())
    }
    # Retain read.csv's historical syntactic column names for valid inputs.
    names(table) <- make.names(columns, unique = TRUE)
    table
  }, warning = function(w) empty(), error = function(e) empty())
}

phase18_row_bind_fill <- function(pieces) {
  if (is.null(pieces)) {
    return(data.frame())
  }
  if (!is.list(pieces) || is.data.frame(pieces) || !is.null(dim(pieces))) {
    stop("`pieces` must be a list of data.frames.", call. = FALSE)
  }
  pieces <- unname(Filter(function(x) is.data.frame(x) && nrow(x) > 0L, pieces))
  if (!length(pieces)) {
    return(data.frame())
  }
  for (x in pieces) {
    columns <- names(x)
    if (anyNA(columns) || any(!nzchar(trimws(columns))) || anyDuplicated(columns)) {
      stop("Table pieces must have unique, non-empty column names.", call. = FALSE)
    }
    if (any(vapply(x, function(value) is.list(value) || !is.null(dim(value)),
                   logical(1)))) {
      stop("Table pieces must contain flat, atomic columns.", call. = FALSE)
    }
  }
  all_names <- unique(unlist(lapply(pieces, names), use.names = FALSE))
  if (!length(all_names)) {
    return(data.frame(row.names = seq_len(sum(vapply(pieces, nrow, integer(1))))))
  }
  # Convert incompatible classes before rbind can silently turn values into
  # invalid factor levels or attempt an inappropriate Date conversion.
  prototypes <- vector("list", length(all_names))
  names(prototypes) <- all_names
  for (column in all_names) {
    present <- which(vapply(pieces, function(x) column %in% names(x), logical(1)))
    values <- lapply(pieces[present], function(x) x[[column]])
    informative <- !vapply(values, function(x) is.logical(x) && all(is.na(x)),
                            logical(1))
    if (any(informative)) {
      values <- values[informative]
    }
    classes <- unique(vapply(values, function(x) paste(class(x), collapse = "/"),
                             character(1)))
    numeric_mix <- all(classes %in% c("logical", "integer", "numeric", "complex"))
    if (length(classes) > 1L && !numeric_mix) {
      for (i in present) {
        pieces[[i]][[column]] <- as.character(pieces[[i]][[column]])
      }
      prototypes[[column]] <- character()
    } else {
      prototypes[[column]] <- values[[1L]][0L]
      if (!numeric_mix) {
        for (i in present) {
          value <- pieces[[i]][[column]]
          if (is.logical(value) && all(is.na(value))) {
            pieces[[i]][[column]] <- prototypes[[column]][rep(NA_integer_, length(value))]
          }
        }
      }
    }
  }
  aligned <- lapply(pieces, function(x) {
    for (column in setdiff(all_names, names(x))) {
      x[[column]] <- prototypes[[column]][rep(NA_integer_, nrow(x))]
    }
    x[all_names]
  })
  fail <- function(e) {
    stop("Cannot combine first-wave table pieces: ", conditionMessage(e),
         call. = FALSE)
  }
  out <- tryCatch(do.call(rbind, aligned), warning = fail, error = fail)
  front <- intersect(c("source_surface", "source_artifact"), names(out))
  out <- out[c(front, setdiff(names(out), front))]
  row.names(out) <- NULL
  out
}
