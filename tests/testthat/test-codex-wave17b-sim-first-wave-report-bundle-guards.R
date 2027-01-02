wave17b_source <- function() {
  env <- new.env(parent = environment(wave17b_source))
  scripts <- c(
    "sim/R/sim_runner.R",
    "sim/run/sim_write_first_wave_artifact_status.R",
    "sim/run/sim_write_first_wave_table_bundle.R",
    "sim/run/sim_render_first_wave_summary_report.R"
  )
  for (script in scripts) {
    source(system.file(script, package = "drmTMB", mustWork = TRUE), local = env)
  }
  env
}

wave17b_root <- function(envir = parent.frame()) {
  root <- tempfile("wave17b-")
  dir.create(root)
  withr::defer(unlink(root, recursive = TRUE, force = TRUE), envir = envir)
  root
}

wave17b_manifest <- function(path, artifact = "aggregate_csv", n = 1L,
                             exists = TRUE, surface = "synthetic_grid") {
  data.frame(surface = surface, artifact = artifact, path = path,
             exists = exists, n_row = n, stringsAsFactors = FALSE)
}

test_that("manifest counts survive a CSV round trip when all files are missing", {
  e <- wave17b_source()
  path <- file.path(wave17b_root(), "manifest.csv")
  manifest <- wave17b_manifest("missing.csv", n = NA_integer_, exists = FALSE)
  utils::write.csv(manifest, path, row.names = FALSE)
  restored <- utils::read.csv(path)
  expect_identical(restored$n_row, NA)
  expect_identical(e$phase18_validate_first_wave_manifest(restored, "manifest"), restored)
  for (bad in c(TRUE, FALSE)) {
    restored$n_row <- bad
    expect_error(e$phase18_validate_first_wave_manifest(restored, "manifest"), "n_row")
  }
})

wave17b_grid <- function(root) {
  path <- file.path(root, "source.csv")
  utils::write.csv(data.frame(id = 1L, artifact_grain = "aggregate"),
                   path, row.names = FALSE)
  list(surface = "synthetic_grid", paths = list(aggregate_csv = path),
       artifact_manifest = wave17b_manifest(path))
}

wave17b_bad_strings <- function() {
  list(NULL, NA_character_, character(), "", "  ", "\t\n", c("a", "b"),
       1L, FALSE, factor("a"), list("x"), matrix("x"))
}

wave17b_bad_flags <- function() {
  list(NULL, NA, NA_integer_, logical(), c(TRUE, FALSE), c(FALSE, FALSE),
       1L, 0, "TRUE", list(TRUE), matrix(FALSE))
}

test_that("wave17b scalar path, flag and report option validation is uniform", {
  e <- wave17b_source()
  root <- wave17b_root()
  grid <- list(wave17b_grid(root))
  status <- e$phase18_write_first_wave_artifact_status
  bundle <- e$phase18_write_first_wave_table_bundle
  report <- e$phase18_render_first_wave_summary_report
  target <- file.path(root, "not-created")
  for (bad in wave17b_bad_strings()) {
    expect_error(status(bad, grid), "output_dir")
    expect_error(bundle(bad, grid), "output_dir")
    expect_error(report(bad, grid, render = FALSE), "output_dir")
    expect_error(e$phase18_first_wave_table_bundle_paths(bad, "aggregate_csv"),
                 "output_dir")
  }
  for (bad in wave17b_bad_flags()) {
    expect_error(status(target, grid, overwrite = bad), "overwrite")
    expect_error(bundle(target, grid, overwrite = bad), "overwrite")
    expect_error(report(target, grid, overwrite = bad, render = FALSE), "overwrite")
    expect_error(report(target, grid, render = bad), "render")
    expect_error(report(target, grid, render = FALSE, require_complete = bad),
                 "require_complete")
  }
  for (bad in wave17b_bad_strings()) {
    if (!identical(bad, "")) {
      expect_error(report(target, grid, render = FALSE, notes = bad), "notes")
    }
  }
  expect_false(file.exists(target))
  expect_silent(e$phase18_first_wave_assert_report_options(FALSE, ""))
  expect_silent(e$phase18_first_wave_assert_report_options(TRUE, "some notes"))
  blocked <- file.path(root, "file-not-directory")
  writeLines("preserve", blocked)
  expect_error(status(blocked, grid), "output_dir")
  expect_error(bundle(blocked, grid), "output_dir")
  expect_error(report(blocked, grid, render = FALSE), "output_dir")
  expect_identical(readLines(blocked), "preserve")
})

test_that("wave17b manifests reject malformed entries and unsafe schemas before writing", {
  e <- wave17b_source()
  root <- wave17b_root()
  target <- file.path(root, "status")
  writer <- e$phase18_write_first_wave_artifact_status
  manifest <- wave17b_manifest("synthetic.csv")
  for (bad in list(NULL, list(), 1, "bad", manifest, matrix(list(1)))) {
    expect_error(writer(target, bad), "non-empty list")
  }
  for (bad in list(NULL, 1L, TRUE, "bad", list(), list(foo = manifest),
                   list(artifact_manifest = "bad"), list(artifact_manifest = list()),
                   list(artifact_manifest_extra = manifest),
                   list(artifact_manifest = manifest, artifact_manifest = manifest))) {
    expect_error(writer(target, list(bad)), "artifact manifest")
  }
  for (column in names(manifest)) {
    bad <- manifest
    bad[[column]] <- NULL
    expect_error(writer(target, list(bad)), column)
  }
  for (column in c("surface", "artifact", "path")) {
    for (bad in list(NA_character_, "", " \t", TRUE, 1L, factor("x"))) {
      x <- manifest
      x[[column]] <- bad
      expect_error(writer(target, list(x)), column)
    }
  }
  for (bad in list(NA, 1L, 0, "FALSE", factor("TRUE"))) {
    x <- manifest
    x$exists <- bad
    expect_error(writer(target, list(x)), "exists")
  }
  for (bad in list(-1L, 0.5, NaN, Inf, -Inf, "1", FALSE, factor("1"))) {
    x <- manifest
    x$n_row <- bad
    expect_error(writer(target, list(x)), "n_row")
  }
  x <- manifest
  x$extra <- I(list(1:2))
  expect_error(writer(target, list(x)), "flat")
  x <- manifest
  x$extra <- 1L
  names(x)[ncol(x)] <- "path"
  expect_error(writer(target, list(x)), "unique")
  expect_error(writer(target, list(manifest[FALSE, ])), "at least one")
  expect_false(dir.exists(target))
  second <- wave17b_manifest("missing.csv", n = NA_integer_, exists = FALSE,
                             surface = "other_grid")
  out <- writer(target, list(manifest, list(artifact_manifest = second)))
  expect_identical(names(out), c("surface", "output_dir", "paths",
                                 "artifact_manifest", "manifest", "status"))
  expect_identical(out$surface, "phase18_first_wave_artifact_status")
  expect_identical(out$output_dir, normalizePath(target))
  expect_equal(nrow(out$manifest), 2L)
  expect_equal(nrow(out$status), 2L)
  expect_equal(sum(out$status$n_missing), 1L)
  expect_true(all(file.exists(unlist(out$paths))))
  expect_true(all(out$artifact_manifest$exists))
  expect_error(writer(target, list(manifest)), "already exists")
  expect_silent(writer(target, list(manifest), overwrite = TRUE))
})

test_that("wave17b writers preflight every output including later targets", {
  e <- wave17b_source()
  root <- wave17b_root()
  grid <- list(wave17b_grid(root))
  status_dir <- file.path(root, "status")
  dir.create(status_dir)
  paths <- e$phase18_first_wave_artifact_status_paths(status_dir)
  writeLines("preserve", paths$artifact_status_csv)
  expect_error(e$phase18_write_first_wave_artifact_status(status_dir, grid),
               "artifact-status.csv")
  expect_false(file.exists(paths$artifact_manifest_csv))
  expect_identical(readLines(paths$artifact_status_csv), "preserve")
  unlink(paths$artifact_status_csv)
  dir.create(paths$artifact_status_csv)
  expect_error(e$phase18_write_first_wave_artifact_status(status_dir, grid, TRUE),
               "writable file")
  expect_false(file.exists(paths$artifact_manifest_csv))
  table_dir <- file.path(root, "tables")
  dir.create(table_dir)
  grain <- file.path(table_dir, "phase18-first-wave-artifact-grain-status.csv")
  aggregate <- file.path(table_dir, "phase18-first-wave-aggregate.csv")
  writeLines("preserve", grain)
  expect_error(e$phase18_write_first_wave_table_bundle(table_dir, grid,
                                                       "aggregate_csv"),
               "already exists")
  expect_false(file.exists(aggregate))
  expect_identical(readLines(grain), "preserve")
  unlink(grain)
  dir.create(grain)
  expect_error(e$phase18_write_first_wave_table_bundle(table_dir, grid,
                                                       "aggregate_csv", TRUE),
               "writable file")
  expect_false(file.exists(aggregate))
  for (guard in list(e$phase18_assert_first_wave_artifact_status_overwrite,
                     e$phase18_assert_first_wave_table_bundle_overwrite)) {
    for (bad in list(NULL, list(), list(NA_character_), list("  "), list(1L),
                     list(c("x", "y")), list(NULL))) {
      expect_error(guard(bad, FALSE), "paths")
    }
    expect_error(guard(list("x", "x"), TRUE), "unique")
    expect_error(guard(list("x"), NA), "overwrite")
    expect_silent(guard(list(file.path(root, "fresh")), FALSE))
    expect_error(guard(list(paths$artifact_status_csv, grain), FALSE),
                 "artifact-status.csv.*artifact-grain-status.csv")
  }
})

test_that("wave17b artifact and grid schemas reject ambiguous paths and names", {
  e <- wave17b_source()
  root <- wave17b_root()
  grid <- wave17b_grid(root)
  target <- file.path(root, "bundle")
  artifacts <- e$phase18_first_wave_table_artifacts()
  expect_length(artifacts, 13L)
  expect_identical(anyDuplicated(artifacts), 0L)
  expect_silent(e$phase18_assert_first_wave_artifacts(artifacts))
  custom <- c("mixed_csv", "legacy_csv", "empty_csv", "absent_csv")
  expect_identical(e$phase18_assert_first_wave_artifacts(custom), custom)
  expect_silent(e$phase18_assert_first_wave_artifacts(
    c("unknown_csv", "custom name", "not_a_csv", "producer/key")))
  for (bad in list(NULL, character(), 1L, NA_character_, "", "  ",
                   c("aggregate_csv", NA_character_), c("custom_csv", " \t"),
                   c("custom_csv", "custom_csv"),
                   c("aggregate_csv", "aggregate_csv"), matrix("aggregate_csv"))) {
    expect_error(e$phase18_write_first_wave_table_bundle(target, list(grid), bad),
                 "artifacts")
    expect_error(e$phase18_render_first_wave_summary_report(
      target, list(grid), bad, render = FALSE), "artifacts")
  }
  expect_error(e$phase18_collect_first_wave_table(list(grid), artifacts[1:2]),
               "artifact")
  for (bad in list(NULL, list(), 1L, "bad", data.frame(a = 1L))) {
    expect_error(e$phase18_assert_first_wave_grid_outputs(bad), "non-empty list")
  }
  for (bad in list(NULL, 1L, "bad", list(), unname(grid), data.frame(x = 1),
                   list(surface = "a", surface = "b", paths = grid$paths))) {
    expect_error(e$phase18_assert_first_wave_grid_outputs(list(bad)), "paths")
  }
  for (bad in wave17b_bad_strings()) {
    x <- grid
    x["surface"] <- list(bad)
    expect_error(e$phase18_assert_first_wave_grid_outputs(list(x)), "surface")
    x <- grid
    x$paths <- list(aggregate_csv = bad)
    expect_error(e$phase18_assert_first_wave_grid_outputs(list(x)), "paths")
  }
  for (bad in list(NULL, character(), list("a"), data.frame(x = "a"),
                   list(a = "a", a = "b"), structure(list("a"), names = " "),
                   structure(list("a"), names = NA_character_))) {
    x <- grid
    x["paths"] <- list(bad)
    expect_error(e$phase18_assert_first_wave_grid_outputs(list(x)), "paths")
  }
  expect_error(e$phase18_write_first_wave_table_bundle(
    target, list(list(paths = list())), artifacts = character()), "artifacts")
  expect_false(file.exists(target))
  empty <- list(surface = "empty_grid", paths = list())
  expect_identical(e$phase18_first_wave_grid_paths(empty), list())
  expect_silent(e$phase18_assert_first_wave_grid_outputs(list(empty)))
  expect_error(e$phase18_assert_first_wave_grid_outputs(list(list(paths = list()))),
               "surface")
  expect_error(e$phase18_first_wave_grid_paths(list(surface = "grid")), "paths")
  missing <- e$phase18_first_wave_artifact_grain_status(list(empty), custom)
  expect_identical(missing$source_artifact, custom)
  expect_identical(missing$grain_status, rep("missing_artifact", length(custom)))
  expect_true(all(is.na(missing$path)))
  expect_true(all(is.na(missing$n_row)))
  expect_false(any(missing$replicate_cloud_allowed))
  custom_grid <- grid
  custom_grid$paths <- list(mixed_csv = grid$paths$aggregate_csv)
  out <- e$phase18_write_first_wave_table_bundle(target, list(custom_grid), custom)
  expect_identical(names(out$tables), custom)
  expect_identical(out$tables$mixed_csv$source_artifact, "mixed_csv")
  expect_identical(out$grain_status$grain_status,
                   c("aggregate_only", rep("missing_artifact", 3L)))
  expect_true(all(file.exists(unlist(out$paths, use.names = FALSE))))
  expect_silent(e$phase18_assert_first_wave_grid_outputs(list(grid)))
  expect_identical(e$phase18_first_wave_grid_surface(grid), grid$surface)
  expect_identical(e$phase18_first_wave_grid_paths(grid), grid$paths)
  paths <- e$phase18_first_wave_table_bundle_paths(root, artifacts[1:3])
  expect_identical(names(paths), artifacts[1:3])
  expect_identical(basename(paths$aggregate_csv), "phase18-first-wave-aggregate.csv")
  for (bad in list("a/../../escape_csv", "a\\..\\escape_csv")) {
    expect_error(e$phase18_first_wave_table_bundle_paths(root, bad),
                 "path separators")
  }
  for (bad in c("artifact_grain_status_csv", "artifact-grain-status_csv",
                "artifact_grain_status")) {
    expect_error(e$phase18_first_wave_table_bundle_paths(root, bad), "reserved")
  }
  for (bad in list(c("custom_csv", "custom"), c("a_b_csv", "a-b_csv"))) {
    expect_error(e$phase18_first_wave_table_bundle_paths(root, bad), "unique")
  }
  unsafe <- file.path(root, "unsafe-summary")
  expect_error(e$phase18_render_first_wave_summary_report(
    unsafe, list(grid), "artifact_grain_status_csv", render = FALSE), "reserved")
  expect_false(dir.exists(file.path(unsafe, "status")))
  expect_false(dir.exists(file.path(unsafe, "tables")))
})

test_that("wave17b CSV ingestion and grain audits tolerate unavailable and corrupt sources", {
  e <- wave17b_source()
  root <- wave17b_root()
  read <- e$phase18_read_first_wave_table
  row <- function(path) {
    e$phase18_first_wave_artifact_grain_row("grid", "aggregate_csv", path)
  }
  for (bad in c(wave17b_bad_strings(), list(root, file.path(root, "missing.csv")))) {
    expect_identical(read(bad), data.frame())
    result <- row(bad)
    expect_identical(result$grain_status, "missing_artifact")
    expect_identical(result$n_row, NA_integer_)
    expect_false(result$replicate_cloud_allowed)
    expect_equal(nrow(result), 1L)
  }
  path <- file.path(root, "input.csv")
  for (lines in list(character(), "  ", c("a,b", "1,2,3"),
                     c("a,b", "1"), c("a,b", "1,\"unterminated"),
                     c("a,a", "1,2"), c("a,", "1,2"))) {
    writeLines(lines, path)
    expect_identical(read(path), data.frame())
    result <- row(path)
    expect_identical(result$grain_status, "empty_artifact")
    expect_identical(result$n_row, 0L)
    expect_identical(result$plot_geometry, "not_available")
  }
  writeLines("id,artifact_grain", path)
  expect_identical(names(read(path)), c("id", "artifact_grain"))
  expect_identical(nrow(read(path)), 0L)
  expect_identical(row(path)$grain_status, "empty_artifact")
  writeLines(c("id,value", "1,2"), path)
  expect_identical(row(path)$grain_status, "missing_grain")
  expect_identical(row(path)$n_row, 1L)
  writeLines(c("id,artifact_grain", "1,NA", "2,   ", "3,"), path)
  expect_identical(row(path)$grain_status, "missing_grain")
  expect_identical(row(path)$n_row, 3L)
  expect_identical(row(path)$plot_geometry, "grain_audit_needed")
  writeLines(c("id,artifact_grain", "1,replicate", "2,aggregate", "3,NA"), path)
  result <- row(path)
  expect_identical(result$grain_status, "mixed_grain")
  expect_identical(result$artifact_grain, "aggregate;replicate")
  expect_false(result$replicate_cloud_allowed)
  expect_identical(result$n_row, 3L)
  for (grain in c("replicate", "aggregate", "diagnostic")) {
    utils::write.csv(data.frame(id = 1:2, artifact_grain = c(grain, NA)),
                     path, row.names = FALSE)
    result <- row(path)
    expect_identical(result$n_row, 2L)
    expect_identical(result$artifact_grain, grain)
    expect_identical(result$grain_status, switch(grain, replicate = "replicate_ready",
                                                 aggregate = "aggregate_only",
                                                 "supporting_table"))
    expect_identical(result$replicate_cloud_allowed, grain == "replicate")
    expect_identical(names(result), c("source_surface", "source_artifact", "path",
                                      "n_row", "artifact_grain", "grain_status",
                                      "plot_geometry", "replicate_cloud_allowed"))
  }
  writeLines(c("id,message", "1,\"a,b\""), path)
  expect_identical(read(path)$message, "a,b")
  utils::write.csv(data.frame(id = 1L, message = "a\nb"), path, row.names = FALSE)
  expect_identical(read(path)$message, "a\nb")
  writeChar("id,value\n1,2", path, eos = NULL)
  expect_equal(read(path)$value, 2L)
  expect_error(e$phase18_first_wave_artifact_grain_row(NA_character_, "x", path),
               "surface")
  expect_error(e$phase18_first_wave_artifact_grain_row("grid", " ", path), "artifact")
})

test_that("wave17b row binding preserves order and safely aligns mixed classes", {
  e <- wave17b_source()
  bind <- e$phase18_row_bind_fill
  for (pieces in list(NULL, list(), list(NULL), list(data.frame()),
                      list(data.frame(a = integer()), data.frame(b = character())))) {
    expect_identical(bind(pieces), data.frame())
  }
  expect_error(bind(1:3), "pieces")
  expect_error(bind(data.frame(a = 1L)), "pieces")
  a <- data.frame(id = 1L, value = 2L, source_surface = "a",
                  source_artifact = "aggregate_csv", only_a = 3.5)
  b <- data.frame(id = 2L, value = "different", only_b = TRUE,
                  source_surface = "b", source_artifact = "aggregate_csv")
  out <- bind(list(first = a, second = b, empty = data.frame(z = integer())))
  expect_identical(names(out), c("source_surface", "source_artifact", "id",
                                 "value", "only_a", "only_b"))
  expect_identical(out$id, 1:2)
  expect_identical(out$value, c("2", "different"))
  expect_identical(out$only_a, c(3.5, NA_real_))
  expect_identical(out$only_b, c(NA, TRUE))
  expect_identical(row.names(out), c("1", "2"))
  out <- bind(list(data.frame(x = factor("a")), data.frame(x = "b")))
  expect_identical(out$x, c("a", "b"))
  out <- bind(list(data.frame(x = factor("a")), data.frame(x = factor("b"))))
  expect_identical(as.character(out$x), c("a", "b"))
  out <- bind(list(data.frame(x = 1L), data.frame(x = 2.5)))
  expect_identical(out$x, c(1, 2.5))
  out <- bind(list(data.frame(x = NA), data.frame(x = 2L)))
  expect_identical(out$x, c(NA_integer_, 2L))
  out <- bind(list(data.frame(x = as.Date("2025-01-01")), data.frame(y = 1L)))
  expect_s3_class(out$x, "Date")
  expect_true(is.na(out$x[2L]))
  out <- bind(list(data.frame(x = as.Date("2025-01-01")), data.frame(x = "other")))
  expect_identical(out$x, c("2025-01-01", "other"))
  out <- bind(list(data.frame(row.names = 1:2), data.frame(y = 1L)))
  expect_identical(out$y, c(NA_integer_, NA_integer_, 1L))
  expect_equal(nrow(bind(list(data.frame(row.names = 1:2)))), 2L)
  bad <- data.frame(x = 1L, y = 2L)
  names(bad) <- c("x", "x")
  expect_error(bind(list(bad)), "unique")
  bad <- data.frame(x = 1L)
  bad$extra <- I(list(1:2))
  expect_error(bind(list(bad)), "atomic")
})

test_that("wave17b bundle output and partial report parameters remain compatible", {
  e <- wave17b_source()
  root <- wave17b_root()
  grid <- wave17b_grid(root)
  artifacts <- c("aggregate_csv", "failures_csv", "wald_coverage_csv")
  out <- e$phase18_write_first_wave_table_bundle(file.path(root, "bundle"),
                                                 list(grid), artifacts)
  expect_identical(names(out), c("surface", "output_dir", "paths",
                                 "artifact_manifest", "tables", "grain_status"))
  expect_identical(names(out$tables), artifacts)
  expect_identical(names(out$paths), c(artifacts, "artifact_grain_status_csv"))
  expect_true(all(file.exists(unlist(out$paths))))
  expect_equal(nrow(out$artifact_manifest), 4L)
  expect_equal(nrow(out$grain_status), 3L)
  expect_identical(out$grain_status$grain_status,
                   c("aggregate_only", "missing_artifact", "missing_artifact"))
  expect_identical(names(out$tables$aggregate_csv)[1:2],
                   c("source_surface", "source_artifact"))
  for (name in artifacts[-1L]) {
    expect_identical(names(out$tables[[name]]), c("source_surface", "source_artifact"))
    expect_equal(nrow(out$tables[[name]]), 0L)
  }
  optional <- e$phase18_first_wave_optional_path
  for (bad in list(NULL, 1L, "x", list(), data.frame(a = "a"),
                   list(a = "x", a = "y"), list(a_extra = "x"))) {
    expect_null(optional(bad, "a"))
  }
  for (bad in wave17b_bad_strings()) {
    expect_null(optional(list(a = bad), "a"))
    expect_null(optional(list(a = "ok"), bad))
  }
  expect_identical(optional(list(a = "ok"), "a"), "ok")
  params <- e$phase18_first_wave_summary_report_params
  status <- list(paths = list(artifact_status_csv = "status.csv"))
  p <- params(status, list(paths = list(aggregate_csv = "a.csv")), FALSE, "note")
  expect_identical(names(p), c("artifact_status_csv", "artifact_grain_status_csv",
                               "aggregate_csv", "manifest_csv", "failures_csv",
                               "wald_coverage_csv", "profile_coverage_csv",
                               "bootstrap_coverage_csv", "interval_diagnostics_csv",
                               "interval_failures_csv", "require_complete", "notes"))
  expect_identical(p$artifact_status_csv, "status.csv")
  expect_identical(p$aggregate_csv, "a.csv")
  expect_null(p$manifest_csv)
  expect_null(p$artifact_grain_status_csv)
  expect_false(p$require_complete)
  expect_identical(p$notes, "note")
  expect_error(params(NULL, list(), FALSE, ""), "status")
  expect_error(params(list(paths = list(artifact_status_csv = NA_character_)),
                      list(), FALSE, ""), "artifact_status_csv")
  expect_error(params(status, 1L, FALSE, ""), "tables")
  expect_error(params(status, list(), NA, ""), "require_complete")
  expect_error(params(status, list(), TRUE, NA_character_), "notes")
})

test_that("wave17b strict completeness follows declared manifests, not table selection", {
  e <- wave17b_source()
  root <- wave17b_root()
  grid <- wave17b_grid(root)
  report <- e$phase18_render_first_wave_summary_report
  target <- file.path(root, "summary")
  run <- function(entry, artifacts = "aggregate_csv", strict = TRUE) {
    report(target, list(entry), artifacts, overwrite = TRUE, render = FALSE,
           require_complete = strict, notes = "synthetic")
  }
  bad <- grid
  bad$artifact_manifest$exists <- FALSE
  expect_error(run(bad), "manifest reports missing")
  bad <- grid
  bad$artifact_manifest$path <- file.path(root, "absent.csv")
  expect_error(run(bad), "aggregate_csv.*missing file")
  bad$artifact_manifest$path <- root
  expect_error(run(bad), "aggregate_csv.*missing file")
  bad <- grid
  bad$artifact_manifest <- rbind(
    grid$artifact_manifest,
    wave17b_manifest(file.path(root, "unselected.csv"), "unselected_csv",
                     NA_integer_, exists = FALSE)
  )
  expect_error(run(bad), "unselected_csv.*manifest reports missing")
  bad$artifact_manifest$exists[2L] <- TRUE
  expect_error(run(bad), "unselected_csv.*missing file")
  bad <- grid
  bad$artifact_manifest$exists <- NA
  expect_error(run(bad), "exists")
  bad <- grid
  bad$artifact_manifest <- NULL
  expect_error(run(bad), "artifact manifest")
  expect_false(dir.exists(file.path(target, "status")))
  expect_false(dir.exists(file.path(target, "tables")))

  # A producer declaring only aggregate_csv is complete with the full default
  # selection. Optional omissions are still visible in the grain audit.
  out <- report(target, list(grid), render = FALSE, require_complete = TRUE)
  defaults <- e$phase18_first_wave_table_artifacts()
  expect_identical(names(out$tables$tables), defaults)
  expect_identical(out$tables$grain_status$source_artifact, defaults)
  expect_identical(out$tables$grain_status$grain_status,
                   c("aggregate_only", rep("missing_artifact", length(defaults) - 1L)))
  expect_identical(nrow(out$status$manifest), 1L)
  expect_true(all(out$status$manifest$exists))
  expect_null(out$report_path)
  out <- run(grid, c("aggregate_csv", "unknown_csv"))
  expect_identical(out$tables$grain_status$grain_status,
                   c("aggregate_only", "missing_artifact"))

  # Counts are metadata, not completeness requirements. The manifest is the
  # authority for existence; paths select the inputs used by the collector.
  entry <- grid
  entry$artifact_manifest$n_row <- NA_integer_
  expect_true(e$phase18_first_wave_assert_complete(list(entry), "aggregate_csv"))
  entry$artifact_manifest$n_row <- 9L
  expect_true(e$phase18_first_wave_assert_complete(list(entry), "aggregate_csv"))
  entry <- grid
  entry$paths <- list()
  out <- run(entry)
  expect_identical(out$tables$grain_status$grain_status, "missing_artifact")
  expect_true(all(out$status$manifest$exists))
  entry <- grid
  entry$artifact_manifest <- rbind(grid$artifact_manifest, grid$artifact_manifest)
  expect_true(e$phase18_first_wave_assert_complete(list(entry), "aggregate_csv"))
  entry <- grid
  entry$artifact_manifest$surface <- "different"
  expect_true(e$phase18_first_wave_assert_complete(list(entry), "aggregate_csv"))

  # Content validation belongs to ingestion, not the existence contract.
  writeLines(c("id,artifact_grain", "1"), grid$paths$aggregate_csv)
  expect_true(e$phase18_first_wave_assert_complete(list(grid), "aggregate_csv"))
  expect_identical(e$phase18_read_first_wave_table(grid$paths$aggregate_csv),
                   data.frame())
  writeLines("id,artifact_grain", grid$paths$aggregate_csv)
  grid$artifact_manifest$n_row <- 0L
  out <- run(grid)
  expect_identical(out$tables$grain_status$grain_status, "empty_artifact")
  expect_identical(out$tables$grain_status$n_row, 0L)
  expect_identical(nrow(out$tables$tables$aggregate_csv), 0L)
  grid <- wave17b_grid(root)
  failure <- file.path(root, "failures.csv")
  writeLines("id,message", failure)
  grid$paths$failures_csv <- failure
  grid$artifact_manifest <- rbind(grid$artifact_manifest,
                                  wave17b_manifest(failure, "failures_csv", 0L))
  out <- run(grid, c("aggregate_csv", "failures_csv"))
  expect_identical(names(out), c("surface", "output_dir", "status", "tables",
                                 "report_path"))
  expect_identical(out$surface, "phase18_first_wave_summary_report")
  expect_identical(out$output_dir, normalizePath(target))
  expect_null(out$report_path)
  expect_false(dir.exists(file.path(target, "report")))
  expect_true(all(file.exists(unlist(out$status$paths))))
  expect_true(all(file.exists(unlist(out$tables$paths))))
  expect_identical(out$tables$grain_status$grain_status,
                   c("aggregate_only", "empty_artifact"))
  expect_identical(out$tables$grain_status$n_row, c(1L, 0L))
  expect_identical(nrow(out$tables$tables$failures_csv), 0L)
  expect_true(all(out$status$manifest$exists))
  expect_silent(e$phase18_first_wave_assert_staged_complete(
    out$status, out$tables, c("aggregate_csv", "failures_csv")))
  staged <- out$status
  staged$artifact_manifest$exists[1L] <- FALSE
  expect_error(e$phase18_first_wave_assert_staged_complete(
    staged, out$tables, "aggregate_csv"), "manifest reports missing")
  unlink(out$tables$paths$aggregate_csv)
  expect_error(e$phase18_first_wave_assert_staged_complete(
    out$status, out$tables, "aggregate_csv"), "aggregate_csv")
  incomplete <- grid
  incomplete$artifact_manifest$exists[1L] <- FALSE
  out <- run(incomplete, c("aggregate_csv", "replicate_csv"), strict = FALSE)
  expect_null(out$report_path)
  expect_equal(sum(out$status$status$n_missing), 1L)
  expect_identical(out$tables$grain_status$grain_status[2L], "missing_artifact")
  expect_error(report(target, list(grid), "aggregate_csv", render = FALSE),
               "already exists")
})

test_that("wave17b strict reports allow different declared subsets across surfaces", {
  e <- wave17b_source()
  root <- wave17b_root()
  first <- wave17b_grid(root)
  failure <- file.path(root, "second-failures.csv")
  writeLines("id,message", failure)
  second <- list(
    surface = "second_grid",
    paths = list(failures_csv = failure),
    artifact_manifest = wave17b_manifest(failure, "failures_csv", 0L,
                                        surface = "second_grid")
  )
  target <- file.path(root, "mixed-summary")
  report <- e$phase18_render_first_wave_summary_report
  out <- report(target, list(first, second), render = FALSE,
                require_complete = TRUE)
  expect_identical(nrow(out$status$manifest), 2L)
  expect_true(all(out$status$manifest$exists))
  expect_equal(sum(out$status$status$n_missing), 0L)
  grain <- out$tables$grain_status
  expect_identical(nrow(grain), 2L * length(e$phase18_first_wave_table_artifacts()))
  expect_equal(sum(grain$grain_status == "aggregate_only"), 1L)
  expect_equal(sum(grain$grain_status == "empty_artifact"), 1L)
  expect_equal(sum(grain$grain_status == "missing_artifact"), nrow(grain) - 2L)
  expect_identical(grain$source_surface[grain$grain_status == "empty_artifact"],
                   "second_grid")
  expect_identical(grain$source_artifact[grain$grain_status == "empty_artifact"],
                   "failures_csv")
  expect_true(all(file.exists(unlist(out$tables$paths, use.names = FALSE))))
  unlink(failure)
  fresh <- file.path(root, "missing-second")
  expect_error(report(fresh, list(first, second), artifacts = "aggregate_csv",
                      render = FALSE, require_complete = TRUE),
               "second_grid/failures_csv.*missing file")
  expect_false(dir.exists(file.path(fresh, "status")))
  expect_false(dir.exists(file.path(fresh, "tables")))
})

test_that("wave17b report preflight avoids partial staging and unnecessary rendering", {
  e <- wave17b_source()
  root <- wave17b_root()
  grid <- list(wave17b_grid(root))
  report <- e$phase18_render_first_wave_summary_report
  target <- file.path(root, "summary")
  table_dir <- file.path(target, "tables")
  dir.create(table_dir, recursive = TRUE)
  existing <- file.path(table_dir, "phase18-first-wave-aggregate.csv")
  writeLines("preserve", existing)
  expect_error(report(target, grid, "aggregate_csv", render = FALSE),
               "table bundle output already exists")
  expect_identical(readLines(existing), "preserve")
  expect_false(dir.exists(file.path(target, "status")))
  report_dir <- file.path(target, "report")
  dir.create(report_dir)
  html <- file.path(report_dir, "phase18-first-wave-summary.html")
  writeLines("preserve html", html)
  expect_error(report(target, grid, "aggregate_csv", render = TRUE),
               "summary report already exists")
  expect_identical(readLines(html), "preserve html")
  expect_false(dir.exists(file.path(target, "status")))
  unlink(html)
  dir.create(html)
  expect_error(report(target, grid, "aggregate_csv", overwrite = TRUE,
                      render = TRUE), "not writable")
  expect_false(dir.exists(file.path(target, "status")))
  unlink(report_dir, recursive = TRUE)
  writeLines("blocked", report_dir)
  expect_error(report(target, grid, "aggregate_csv", overwrite = TRUE,
                      render = TRUE), "not writable")
  expect_identical(readLines(report_dir), "blocked")
  expect_false(dir.exists(file.path(target, "status")))
})
