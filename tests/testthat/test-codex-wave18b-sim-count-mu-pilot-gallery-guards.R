wave18b_source <- function() {
  env <- new.env(parent = baseenv())
  # file_test lives in utils, not base, in a clean source environment.
  env$file_test <- utils::file_test
  for (filename in c(
    "sim_summary_count_mu_random_effect_pilot.R",
    "sim_write_count_mu_random_effect_grid.R",
    "sim_render_count_mu_gallery_smoke.R"
  )) {
    path <- testthat::test_path("..", "..", "inst", "sim", "run", filename)
    if (!file.exists(path)) {
      path <- system.file("sim", "run", filename, package = "drmTMB", mustWork = TRUE)
    }
    sys.source(path, envir = env)
  }
  env
}

wave18b_conditions <- function() {
  data.frame(n_group = 4L, n_per_group = 3L)
}

wave18b_summary <- function(surface = "poisson_mu_random_effect", failed = FALSE) {
  aggregate <- data.frame(surface = surface, n_replicate = 1L, estimate = 0.25)
  replicates <- data.frame(surface = surface, artifact_grain = "replicate", estimate = 0.25)
  failures <- data.frame(cell_id = character(), severity = character(), message = character())
  if (failed) {
    aggregate <- aggregate[FALSE, , drop = FALSE]
    replicates <- replicates[FALSE, , drop = FALSE]
    failures <- data.frame(cell_id = "cell1", severity = "error", message = "fit failed")
  }
  list(
    aggregate = aggregate,
    replicates = replicates,
    manifest = data.frame(status = if (failed) "error" else "ok"),
    failures = failures,
    wald_intervals = data.frame(),
    wald_coverage = data.frame(),
    profile_intervals = data.frame(),
    profile_coverage = data.frame()
  )
}

wave18b_env <- function() {
  env <- wave18b_source()
  env$calls <- list()
  env$phase18_poisson_mu_re_conditions <- function(...) wave18b_conditions()
  env$phase18_nbinom2_mu_re_conditions <- function(...) wave18b_conditions()
  env$phase18_summarise_poisson_mu_re_smoke <- function(...) {
    env$calls$poisson <- list(...)
    wave18b_summary()
  }
  env$phase18_summarise_nbinom2_mu_re_smoke <- function(...) {
    env$calls$nbinom2 <- list(...)
    wave18b_summary("nbinom2_mu_random_effect")
  }
  env$phase18_grid_artifact_manifest <- function(surface, paths) {
    data.frame(surface = surface, exists = file.exists(unlist(paths, use.names = FALSE)))
  }
  env$phase18_render_count_mu_re_gallery <- function(pilot, output_dir, notes, overwrite, template) {
    env$calls$gallery <- list(notes = notes, overwrite = overwrite, template = template)
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
    path <- file.path(output_dir, "gallery.html")
    if (file.exists(path) && !overwrite) stop("gallery already exists")
    writeLines(c("<html>", notes, "</html>"), path)
    list(output_file = path, inputs = list())
  }
  env
}

wave18b_temp <- function() {
  root <- tempfile("wave18b-")
  dir.create(root)
  withr::defer(unlink(root, recursive = TRUE), envir = parent.frame())
  root
}

wave18b_template <- function(root) {
  path <- file.path(root, "template.Rmd")
  writeLines("# Test gallery", path)
  path
}

wave18b_link <- function(target, path) {
  made <- suppressWarnings(file.symlink(target, path))
  testthat::skip_if_not(isTRUE(made), "Symbolic links are unavailable")
  target_read <- suppressWarnings(Sys.readlink(path))
  testthat::skip_if_not(!is.na(target_read) && nzchar(target_read), "Cannot inspect symbolic links")
}

test_that("wave18b scalar controls reject non-finite, fractional and malformed inputs", {
  env <- wave18b_env()
  bad <- list(NULL, numeric(), NA_integer_, NA_real_, NaN, Inf, -Inf, 0, -1,
    1.5, c(1, 2), TRUE, "1", list(1), matrix(1), .Machine$integer.max + 1)
  for (field in c("n_rep", "master_seed", "cores")) {
    for (value in bad) {
      args <- setNames(list(value), field)
      expect_error(do.call(env$phase18_summarise_count_mu_re_pilot, args), field)
    }
  }
  expect_error(env$phase18_summarise_count_mu_re_pilot(master_seed = .Machine$integer.max), "master_seed")
  expect_length(env$calls, 0L)
  out <- env$phase18_summarise_count_mu_re_pilot(
    n_rep = 2, master_seed = .Machine$integer.max - 1L, cores = 10L
  )
  expect_identical(env$calls$nbinom2$master_seed, .Machine$integer.max)
  expect_identical(env$calls$poisson$cores, 10L)
  expect_equal(env$calls$poisson$n_rep, 2)
  expect_identical(out$surface, "count_mu_random_effect_pilot")
})

test_that("wave18b all entry points reject malformed flags and backend before writing", {
  env <- wave18b_env()
  root <- wave18b_temp()
  path <- file.path(root, "not-created")
  runners <- list(
    function(...) env$phase18_summarise_count_mu_re_pilot(result_dir = path, ...),
    function(...) env$phase18_write_count_mu_re_grid_outputs(path, ...),
    function(...) env$phase18_render_count_mu_re_gallery_smoke(path, ...)
  )
  for (run in runners) {
    for (value in list(NULL, NA, NA_integer_, logical(), c(TRUE, FALSE), 0L, 1, "FALSE", matrix(TRUE))) {
      expect_error(run(overwrite = value), "overwrite")
    }
    for (value in list(NULL, NA_character_, character(), "", "  ", c("none", "none"), 1, matrix("none"))) {
      expect_error(run(backend = value), "backend")
    }
    expect_error(run(n_rep = NaN), "n_rep")
    expect_error(run(master_seed = Inf), "master_seed")
    expect_error(run(cores = 0), "cores")
  }
  expect_false(file.exists(path))
  expect_length(env$calls, 0L)
})

test_that("wave18b path arguments reject missing, empty and non-scalar paths", {
  env <- wave18b_env()
  for (value in list(NA_character_, "", " \t", character(), c("a", "b"), 1L, TRUE, list("a"), matrix("a"))) {
    expect_error(env$phase18_summarise_count_mu_re_pilot(result_dir = value), "path string")
    expect_error(env$phase18_write_count_mu_re_grid_outputs(value), "output_dir")
    expect_error(env$phase18_render_count_mu_re_gallery_smoke(value), "output_dir")
  }
  expect_error(env$phase18_write_count_mu_re_grid_outputs(NULL), "output_dir")
  expect_error(env$phase18_render_count_mu_re_gallery_smoke(NULL), "output_dir")
  expect_length(env$calls, 0L)
  env$phase18_summarise_count_mu_re_pilot(result_dir = NULL)
  expect_null(env$calls$poisson$result_dir)
  expect_null(env$calls$nbinom2$result_dir)
})

test_that("wave18b conditions enforce non-empty frames, names and group domains", {
  env <- wave18b_env()
  root <- wave18b_temp()
  path <- file.path(root, "results")
  pilot <- env$phase18_summarise_count_mu_re_pilot
  for (bad in list(NULL, list(), list(x = 1), matrix(1), data.frame(),
    data.frame(n_group = integer(), n_per_group = integer()), data.frame(row.names = "a"))) {
    expect_error(pilot(poisson_conditions = bad, result_dir = path), "non-empty data frame")
    expect_error(pilot(nbinom2_conditions = bad, result_dir = path), "non-empty data frame")
  }
  for (bad in list(data.frame(x = 1), data.frame(n_group = 1), data.frame(n_per_group = 1))) {
    expect_error(pilot(poisson_conditions = bad), "missing required columns")
    expect_error(pilot(nbinom2_conditions = bad), "missing required columns")
  }
  for (bad_names in list(c("n_group", "n_group"), c("", "n_per_group"), c(NA_character_, "n_per_group"))) {
    x <- wave18b_conditions()
    names(x) <- bad_names
    expect_error(pilot(poisson_conditions = x), "column names")
  }
  for (field in c("n_group", "n_per_group")) {
    for (value in list(NA_real_, NaN, Inf, -Inf, 0, -2, 1.1, "4", TRUE,
      factor("4"), I(list(4)), matrix(4), .Machine$integer.max + 1)) {
      x <- wave18b_conditions()
      x[[field]] <- value
      expect_error(pilot(poisson_conditions = x), field)
      expect_error(pilot(nbinom2_conditions = x), field)
    }
  }
  x <- rbind(wave18b_conditions(), wave18b_conditions())
  x$n_group[2L] <- NA_integer_
  expect_error(pilot(poisson_conditions = x), "n_group")
  x <- data.frame(n_group = .Machine$integer.max, n_per_group = 2L)
  expect_error(pilot(poisson_conditions = x), "unrepresentable")
  malformed <- structure(list(n_group = 1:2, n_per_group = 1L), class = "data.frame", row.names = 1:2)
  expect_error(pilot(poisson_conditions = malformed), "inconsistent")
  expect_false(dir.exists(path))
  expect_length(env$calls, 0L)
})

test_that("wave18b invalid conditions cannot create grid or gallery directories", {
  env <- wave18b_env()
  root <- wave18b_temp()
  path <- file.path(root, "no-output")
  template <- wave18b_template(root)
  expect_error(env$phase18_write_count_mu_re_grid_outputs(path, poisson_conditions = data.frame()), "poisson_conditions")
  expect_error(env$phase18_render_count_mu_re_gallery_smoke(path, nbinom2_conditions = data.frame(x = 1), template = template), "nbinom2_conditions")
  expect_false(dir.exists(path))
  expect_length(env$calls, 0L)
})

test_that("wave18b bind preserves schemas, reorders compatible columns and handles empty pieces", {
  bind <- wave18b_env()$phase18_bind_count_mu_re_outputs
  x <- data.frame(a = 1L, b = "first", row.names = "old")
  y <- data.frame(b = "second", a = 2L, row.names = "other")
  expect_identical(bind(), data.frame())
  expect_identical(bind(NULL, data.frame(a = integer())), data.frame())
  expect_identical(bind(x, NULL, data.frame(), y), data.frame(a = 1:2, b = c("first", "second")))
  expect_identical(bind(first = x, second = y), bind(x, y))
  expect_error(bind(x, list(a = 1)), "data frame")
  expect_error(bind(x, 1), "data frame")
  expect_error(bind(x, data.frame(a = 1L)), "matching columns")
  expect_error(bind(data.frame(row.names = "x")), "columns")
  names(y) <- c("a", "a")
  expect_error(bind(x, y), "column names")
})

test_that("wave18b summary validation diagnoses absent tables and malformed successful fits", {
  env <- wave18b_env()
  check <- function(x) env$phase18_count_mu_assert_summary(x, "test_summary")
  for (bad in list(NULL, list(), data.frame(), 1, unname(wave18b_summary()))) {
    expect_error(check(bad), "summary")
  }
  x <- wave18b_summary()
  names(x)[2L] <- names(x)[1L]
  expect_error(check(x), "uniquely named")
  for (field in names(wave18b_summary())) {
    x <- wave18b_summary()
    x[[field]] <- NULL
    expect_error(check(x), field)
    x <- wave18b_summary()
    x[[field]] <- list(bad = 1)
    expect_error(check(x), field)
  }
  for (bad in list(data.frame(), data.frame(status = character()), data.frame(x = 1),
    data.frame(status = NA_character_), data.frame(status = " "), data.frame(status = 1L))) {
    x <- wave18b_summary()
    x$manifest <- bad
    expect_error(check(x), "manifest")
  }
  for (field in c("aggregate", "replicates")) {
    x <- wave18b_summary()
    x[[field]] <- data.frame()
    expect_error(check(x), "successful fits")
  }
  for (bad in list(data.frame(x = 1), data.frame(surface = NA_character_), data.frame(surface = ""), data.frame(surface = TRUE))) {
    x <- wave18b_summary()
    x$aggregate <- bad
    expect_error(check(x), "surface")
  }
  x <- wave18b_summary()
  x$manifest$status <- factor("ok")
  x$aggregate$surface <- factor(x$aggregate$surface)
  expect_identical(check(x), x)
  env$phase18_summarise_poisson_mu_re_smoke <- function(...) list(bad = 1)
  expect_error(env$phase18_summarise_count_mu_re_pilot(), "poisson")
  expect_null(env$calls$nbinom2)
})

test_that("wave18b pilot preserves output order, seed pairing and diagnostic rows", {
  env <- wave18b_env()
  root <- wave18b_temp()
  env$phase18_summarise_poisson_mu_re_smoke <- function(...) {
    env$calls$poisson <- list(...)
    wave18b_summary(failed = TRUE)
  }
  out <- env$phase18_summarise_count_mu_re_pilot(result_dir = root, master_seed = 123L, overwrite = TRUE)
  expect_identical(names(out), c("surface", "poisson", "nbinom2", names(wave18b_summary())))
  expect_identical(out$manifest$status, c("error", "ok"))
  expect_identical(out$failures$message, "fit failed")
  expect_equal(nrow(out$aggregate), 1L)
  expect_equal(nrow(out$replicates), 1L)
  expect_identical(out$profile_intervals, data.frame())
  expect_identical(env$calls$poisson$master_seed, 123L)
  expect_identical(env$calls$nbinom2$master_seed, 124L)
  expect_true(env$calls$nbinom2$overwrite)
  for (family in c("poisson", "nbinom2")) {
    expected <- file.path(root, paste0(family, "_mu_random_effect"))
    expect_true(dir.exists(expected))
    expect_identical(env$calls[[family]]$result_dir, expected)
  }
  env$phase18_summarise_nbinom2_mu_re_smoke <- function(...) wave18b_summary(failed = TRUE)
  failed <- env$phase18_summarise_count_mu_re_pilot()
  expect_identical(failed$aggregate, data.frame())
  expect_identical(failed$replicates, data.frame())
  expect_equal(nrow(failed$failures), 2L)
  expect_equal(nrow(failed$manifest), 2L)
})

test_that("wave18b directory collisions and failed recursive creation abort before fitting", {
  env <- wave18b_env()
  root <- wave18b_temp()
  file <- file.path(root, "regular-file")
  writeLines("original", file)
  template <- wave18b_template(root)
  expect_error(env$phase18_summarise_count_mu_re_pilot(result_dir = file), "directory")
  expect_error(env$phase18_write_count_mu_re_grid_outputs(file), "directory")
  expect_error(env$phase18_render_count_mu_re_gallery_smoke(file, template = template), "directory")
  expect_error(env$phase18_write_count_mu_re_grid_outputs(file.path(file, "child")), "Could not create")
  expect_error(env$phase18_summarise_count_mu_re_pilot(result_dir = file.path(file, "child")), "Could not create")
  expect_identical(readLines(file), "original")
  for (child in c("results", "tables", "gallery", "poisson_mu_random_effect", "nbinom2_mu_random_effect")) {
    dir <- file.path(root, paste0("case-", child))
    dir.create(dir)
    writeLines("keep", file.path(dir, child))
    if (child %in% c("results", "tables")) {
      expect_error(env$phase18_write_count_mu_re_grid_outputs(dir), "directory")
    }
    if (child %in% c("results", "gallery")) {
      expect_error(env$phase18_render_count_mu_re_gallery_smoke(dir, template = template), "directory")
    }
    if (grepl("random_effect", child)) {
      expect_error(env$phase18_summarise_count_mu_re_pilot(result_dir = dir), "directory")
    }
    expect_identical(readLines(file.path(dir, child)), "keep")
  }
  expect_length(env$calls, 0L)
})

test_that("wave18b overwrite helper validates path collections and existing destinations", {
  env <- wave18b_env()
  guard <- env$phase18_assert_count_mu_re_grid_overwrite
  root <- wave18b_temp()
  a <- file.path(root, "a.csv")
  b <- file.path(root, "b.csv")
  for (bad in list(NULL, list(), character(), NA_character_, "", " ", 1, TRUE,
    list(NULL), list(1), list(c(a, b)), list(list(a)), data.frame(path = a), matrix(a))) {
    expect_error(guard(bad, FALSE), "paths")
  }
  for (bad in list(NA, NULL, 1L, c(FALSE, TRUE), "TRUE")) {
    expect_error(guard(list(a), bad), "overwrite")
  }
  expect_error(guard(list(a, a), FALSE), "distinct")
  expect_identical(guard(list(a = a, b = b), FALSE), list(a = a, b = b))
  expect_identical(guard(c(a, b), FALSE), c(a, b))
  writeLines("existing", b)
  expect_error(guard(list(a, b), FALSE), "already exists")
  expect_identical(guard(list(a, b), TRUE), list(a, b))
  expect_error(guard(root, FALSE), "already exists")
  expect_error(guard(root, TRUE), "regular files")
  expect_identical(readLines(b), "existing")
})

test_that("wave18b grid writes all eight artifacts and preflights every collision", {
  env <- wave18b_env()
  root <- wave18b_temp()
  path <- file.path(root, "grid")
  out <- env$phase18_write_count_mu_re_grid_outputs(path, cores = 10L)
  expect_identical(names(out), c("surface", "output_dir", "result_dir", "table_dir", "paths", "artifact_manifest", "summary"))
  expect_identical(out$surface, "count_mu_random_effect_grid")
  expect_identical(out$output_dir, normalizePath(path))
  expect_identical(names(out$paths), c("aggregate_csv", "replicate_csv", "manifest_csv", "failures_csv",
    "wald_intervals_csv", "wald_coverage_csv", "profile_intervals_csv", "profile_coverage_csv"))
  expect_equal(nrow(out$artifact_manifest), 8L)
  expect_true(all(out$artifact_manifest$exists))
  expect_true(all(file.exists(unlist(out$paths))))
  expect_true(all(file.size(unlist(out$paths)) > 0))
  expect_equal(nrow(utils::read.csv(out$paths$aggregate_csv)), 2L)
  expect_equal(nrow(utils::read.csv(out$paths$replicate_csv)), 2L)
  expect_identical(names(utils::read.csv(out$paths$manifest_csv)), "status")
  expect_identical(env$calls$poisson$cores, 10L)
  expect_identical(env$calls$poisson$n_rep, 5L)
  expect_identical(env$calls$nbinom2$master_seed, 20260530L)
  env$calls <- list()
  expect_error(env$phase18_write_count_mu_re_grid_outputs(path), "already exists")
  expect_length(env$calls, 0L)
  unlink(unlist(out$paths)[-8L])
  expect_error(env$phase18_write_count_mu_re_grid_outputs(path), "already exists")
  expect_length(env$calls, 0L)
  writeLines("old content", out$paths$profile_coverage_csv)
  replaced <- env$phase18_write_count_mu_re_grid_outputs(path, overwrite = TRUE)
  expect_true(all(file.exists(unlist(replaced$paths))))
  expect_false(identical(readLines(replaced$paths$profile_coverage_csv), "old content"))
  expect_length(list.files(out$table_dir, pattern = "^\\.count-mu-grid-", all.files = TRUE), 0L)
})

test_that("wave18b failed-fit grids retain diagnostic files without inventing rows", {
  env <- wave18b_env()
  root <- wave18b_temp()
  env$phase18_summarise_poisson_mu_re_smoke <- function(...) wave18b_summary(failed = TRUE)
  env$phase18_summarise_nbinom2_mu_re_smoke <- function(...) wave18b_summary(failed = TRUE)
  out <- env$phase18_write_count_mu_re_grid_outputs(root)
  expect_identical(out$summary$aggregate, data.frame())
  expect_equal(nrow(utils::read.csv(out$paths$failures_csv)), 2L)
  expect_equal(nrow(utils::read.csv(out$paths$manifest_csv)), 2L)
  expect_true(all(file.exists(unlist(out$paths))))
})

test_that("wave18b grid rejects malformed pilot output before publication", {
  env <- wave18b_env()
  root <- wave18b_temp()
  env$phase18_summarise_count_mu_re_pilot <- function(...) list(aggregate = data.frame())
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root), "missing summary tables")
  expect_length(list.files(file.path(root, "tables"), all.files = TRUE, no.. = TRUE), 0L)
  env$phase18_summarise_count_mu_re_pilot <- function(...) {
    x <- wave18b_summary()
    x$manifest <- data.frame()
    x
  }
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root), "manifest")
  expect_length(list.files(file.path(root, "tables"), all.files = TRUE, no.. = TRUE), 0L)
})

test_that("wave18b staged serialization errors do not replace any artifact", {
  env <- wave18b_env()
  root <- wave18b_temp()
  out <- env$phase18_write_count_mu_re_grid_outputs(root)
  paths <- unlist(out$paths, use.names = FALSE)
  for (i in seq_along(paths)) writeLines(paste("original", i), paths[i])
  old <- lapply(paths, readLines)
  real_write <- env$phase18_count_mu_write_csv
  calls <- 0L
  env$phase18_count_mu_write_csv <- function(x, path) {
    calls <<- calls + 1L
    if (calls == 6L) stop("synthetic serialization failure")
    real_write(x, path)
  }
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root, overwrite = TRUE), "synthetic serialization")
  expect_identical(lapply(paths, readLines), old)
  expect_length(list.files(out$table_dir, all.files = TRUE, no.. = TRUE), 8L)
  unlink(paths)
  calls <- 0L
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root), "synthetic serialization")
  expect_length(list.files(out$table_dir, all.files = TRUE, no.. = TRUE), 0L)
})

test_that("wave18b late collisions are detected without deleting intervening files", {
  env <- wave18b_env()
  root <- wave18b_temp()
  destination <- file.path(root, "tables", "count-mu-re-profile-coverage.csv")
  real_write <- env$phase18_count_mu_write_csv
  env$phase18_count_mu_write_csv <- function(x, path) {
    real_write(x, path)
    if (!file.exists(destination)) writeLines("intervening writer", destination)
  }
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root), "already exists")
  expect_identical(readLines(destination), "intervening writer")
  expect_identical(list.files(dirname(destination)), basename(destination))
})

test_that("wave18b publication rolls back new and replaced files on manifest failure", {
  env <- wave18b_env()
  root <- wave18b_temp()
  out <- env$phase18_write_count_mu_re_grid_outputs(root)
  paths <- unlist(out$paths, use.names = FALSE)
  for (i in seq_along(paths)) writeLines(paste("prior", i), paths[i])
  old <- lapply(paths, readLines)
  env$phase18_grid_artifact_manifest <- function(...) stop("manifest failed")
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root, overwrite = TRUE), "manifest failed")
  expect_identical(lapply(paths, readLines), old)
  unlink(paths)
  for (bad in list(NULL, list(), data.frame(exists = TRUE), data.frame(x = 1:8),
    data.frame(exists = rep(NA, 8)), data.frame(exists = c(rep(TRUE, 7), FALSE)),
    data.frame(exists = rep(1, 8)))) {
    env$phase18_grid_artifact_manifest <- function(...) bad
    expect_error(env$phase18_write_count_mu_re_grid_outputs(root), "artifact manifest")
    expect_length(list.files(out$table_dir, all.files = TRUE, no.. = TRUE), 0L)
  }
})

test_that("wave18b publication restores prior tables after a mid-commit backup failure", {
  env <- wave18b_env()
  root <- wave18b_temp()
  out <- env$phase18_write_count_mu_re_grid_outputs(root)
  paths <- unlist(out$paths, use.names = FALSE)
  for (i in seq_along(paths)) writeLines(paste("prior", i), paths[i])
  old <- lapply(paths, readLines)
  env$file.rename <- function(from, to) {
    if (identical(basename(to), "4.bak")) return(FALSE)
    base::file.rename(from, to)
  }
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root, overwrite = TRUE), "back up")
  expect_identical(lapply(paths, readLines), old)
  expect_length(list.files(out$table_dir, all.files = TRUE, no.. = TRUE), 8L)
})

test_that("wave18b grid rejects dangling and live symlinks without modifying their targets", {
  env <- wave18b_env()
  root <- wave18b_temp()
  table_dir <- file.path(root, "tables")
  dir.create(table_dir)
  path <- file.path(table_dir, "count-mu-re-aggregate.csv")
  target <- file.path(root, "missing-target")
  wave18b_link(target, path)
  expect_false(file.exists(path))
  expect_error(env$phase18_assert_count_mu_re_grid_overwrite(list(path), FALSE), "already exists")
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root), "already exists")
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root, overwrite = TRUE), "symbolic link")
  expect_false(file.exists(target))
  writeLines("untouched", target)
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root), "already exists")
  expect_error(env$phase18_write_count_mu_re_grid_outputs(root, overwrite = TRUE), "symbolic link")
  expect_identical(readLines(target), "untouched")
  expect_length(env$calls, 0L)
})

test_that("wave18b managed directory and nested symlinks cannot redirect writes", {
  env <- wave18b_env()
  root <- wave18b_temp()
  template <- wave18b_template(root)
  target <- file.path(root, "target")
  dir.create(target)
  grid <- file.path(root, "grid")
  dir.create(grid)
  wave18b_link(target, file.path(grid, "tables"))
  expect_error(env$phase18_write_count_mu_re_grid_outputs(grid, overwrite = TRUE), "symbolic link")
  gallery <- file.path(root, "smoke")
  dir.create(file.path(gallery, "gallery", "nested"), recursive = TRUE)
  wave18b_link(file.path(root, "missing"), file.path(gallery, "gallery", "nested", "artifact.html"))
  expect_error(env$phase18_render_count_mu_re_gallery_smoke(gallery, template = template), "symbolic link")
  results <- file.path(root, "pilot")
  dir.create(file.path(results, "poisson_mu_random_effect"), recursive = TRUE)
  wave18b_link(target, file.path(results, "poisson_mu_random_effect", "redirect"))
  expect_error(env$phase18_summarise_count_mu_re_pilot(result_dir = results), "symbolic link")
  dangling <- file.path(root, "dangling-root")
  wave18b_link(file.path(root, "absent"), dangling)
  expect_error(env$phase18_write_count_mu_re_grid_outputs(dangling), "symbolic link")
  expect_length(list.files(target), 0L)
  expect_length(env$calls, 0L)
})

test_that("wave18b gallery validates notes and template before creating output", {
  env <- wave18b_env()
  root <- wave18b_temp()
  path <- file.path(root, "not-created")
  template <- wave18b_template(root)
  for (bad in list(NULL, NA_character_, 1, FALSE, character(), c("one", "two"), matrix("note"))) {
    expect_error(env$phase18_render_count_mu_re_gallery_smoke(path, notes = bad, template = template), "notes")
  }
  for (bad in list(NULL, NA_character_, "", " ", character(), c("a", "b"), TRUE, root, file.path(root, "missing.Rmd"))) {
    expect_error(env$phase18_render_count_mu_re_gallery_smoke(path, template = bad), "template")
  }
  expect_false(dir.exists(path))
  expect_length(env$calls, 0L)
})

test_that("wave18b gallery forwards controls, preserves return schema and renderer overwrite behavior", {
  env <- wave18b_env()
  root <- wave18b_temp()
  path <- file.path(root, "smoke")
  template <- wave18b_template(root)
  out <- env$phase18_render_count_mu_re_gallery_smoke(path, template = template, notes = "synthetic", cores = 3L)
  expect_identical(names(out), c("surface", "output_dir", "result_dir", "gallery_dir", "pilot", "gallery"))
  expect_identical(out$surface, "count_mu_random_effect_gallery_smoke")
  expect_identical(out$output_dir, path)
  expect_identical(out$result_dir, file.path(path, "results"))
  expect_identical(out$gallery_dir, file.path(path, "gallery"))
  expect_true(dir.exists(out$result_dir))
  expect_true(file.exists(out$gallery$output_file))
  expect_identical(env$calls$gallery$notes, "synthetic")
  expect_identical(env$calls$gallery$template, template)
  expect_false(env$calls$gallery$overwrite)
  expect_identical(env$calls$poisson$master_seed, 20260521L)
  expect_identical(env$calls$nbinom2$master_seed, 20260522L)
  expect_identical(env$calls$poisson$cores, 3L)
  expect_error(env$phase18_render_count_mu_re_gallery_smoke(path, template = template), "already exists")
  replaced <- env$phase18_render_count_mu_re_gallery_smoke(path, template = template, overwrite = TRUE, notes = "")
  expect_true(env$calls$gallery$overwrite)
  expect_identical(env$calls$gallery$notes, "")
  expect_true(file.exists(replaced$gallery$output_file))
})

test_that("wave18b gallery rejects empty successful or all-failed output before rendering", {
  env <- wave18b_env()
  root <- wave18b_temp()
  template <- wave18b_template(root)
  path <- file.path(root, "smoke")
  env$phase18_summarise_count_mu_re_pilot <- function(...) wave18b_summary(failed = TRUE)
  expect_error(env$phase18_render_count_mu_re_gallery_smoke(path, template = template), "without aggregate")
  expect_null(env$calls$gallery)
  env$phase18_summarise_count_mu_re_pilot <- function(...) {
    x <- wave18b_summary()
    x$replicates <- data.frame()
    x
  }
  expect_error(env$phase18_render_count_mu_re_gallery_smoke(path, template = template), "successful fits")
  env$phase18_summarise_count_mu_re_pilot <- function(...) NULL
  expect_error(env$phase18_render_count_mu_re_gallery_smoke(path, template = template), "summary list")
  expect_null(env$calls$gallery)
})

test_that("wave18b gallery diagnoses missing, malformed and empty rendered artifacts", {
  env <- wave18b_env()
  root <- wave18b_temp()
  template <- wave18b_template(root)
  path <- file.path(root, "smoke")
  empty <- file.path(root, "empty.html")
  file.create(empty)
  for (bad in list(NULL, list(), 1, data.frame(output_file = template),
    list(output_file = NA_character_), list(output_file = ""),
    list(output_file = c(template, template)), list(output_file = root),
    list(output_file = file.path(root, "missing.html")), list(output_file = empty))) {
    env$phase18_render_count_mu_re_gallery <- function(...) bad
    expect_error(env$phase18_render_count_mu_re_gallery_smoke(path, template = template), "output_file")
  }
})
