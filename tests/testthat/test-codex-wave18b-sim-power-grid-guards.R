# Isolated Phase 18 power-grid guard tests. No TMB fits or parallel workers.
wave18b_source <- function(wrappers = FALSE) {
  env <- new.env(parent = baseenv())
  scripts <- c("sim_run_power_grid.R", "sim_write_power_grid.R")
  if (wrappers) {
    scripts <- c(scripts, "sim_run_gaussian_ls_power_smoke.R",
                 "sim_run_meta_v_power_smoke.R",
                 "sim_run_poisson_mu_re_power_smoke.R")
  }
  for (script in scripts) {
    local_path <- testthat::test_path("..", "..", "inst", "sim", "run", script)
    installed <- system.file("sim", "run", script, package = "drmTMB")
    path <- if (file.exists(local_path)) local_path else installed
    if (!nzchar(path) || !file.exists(path)) {
      stop("Cannot locate simulation script: ", script)
    }
    sys.source(path, envir = env)
  }
  env
}

wave18b_fixture <- function() {
  list(
    surface = "mock_power",
    power = data.frame(cell_id = c("a", "b"), parameter = "mu:x",
                       n = c(10L, 20L), power = c(0, 0.75)),
    curve = data.frame(n = c(10L, 20L), power = c(0, 0.75)),
    sample_size = data.frame(n_target = NA_real_, status = "not_reached"),
    registry = list(cells = data.frame(cell_id = c("a", "b"),
                                      n = c(10L, 20L))),
    summary = data.frame(cell_id = c("a", "b"), parameter = "mu:x",
                         estimate = c(0, 0.4))
  )
}

wave18b_args <- function() {
  list(surface = "mock_power", base_conditions = data.frame(n = c(10L, 20L)),
       dgp_fun = function(...) NULL, fit_fun = function(...) NULL,
       summarise_fun = function(...) NULL, effect_values = c(0, 0.4),
       master_seed = 1L)
}

wave18b_call <- function(fun, args, key, value) {
  args[key] <- list(value)
  do.call(fun, args)
}

wave18b_engine <- function() {
  e <- wave18b_source(TRUE)
  e$phase18_power_grid_conditions <- function(base_conditions, effect_name,
                                               effect_values, null_value) {
    index <- rep(seq_len(nrow(base_conditions)), each = length(effect_values))
    out <- base_conditions[index, , drop = FALSE]
    out$effect_size <- rep(effect_values, times = nrow(base_conditions))
    out[[effect_name]] <- out$effect_size
    out$is_null <- out$effect_size == null_value
    out
  }
  e$phase18_cell_registry <- function(surface, conditions, n_rep, master_seed) {
    conditions$cell_id <- paste0("cell", seq_len(nrow(conditions)))
    conditions$surface <- surface
    list(cells = conditions, seeds = data.frame(seed = master_seed))
  }
  e$phase18_run_replicates <- function(cells, seeds, dgp_fun, fit_fun,
                                        summarise_fun, result_dir, overwrite,
                                        cores, backend) {
    out <- list(cells = cells, seeds = seeds)
    attr(out, "phase18_parallel") <- list(cores = cores, backend = backend)
    out
  }
  e$phase18_result_summaries <- function(results) {
    data.frame(surface = "mock", cell_id = results$cells$cell_id,
               parameter = "mu:x", estimate = results$cells$effect_size)
  }
  e$phase18_assemble_power_table <- function(summary, conditions, null_value,
                                             conf.level, by) {
    conditions$parameter <- summary$parameter
    conditions$power <- as.numeric(!conditions$is_null)
    conditions
  }
  e$phase18_power_curve_data <- function(target_rows, sample_size, conf.level) {
    target_rows[, c(sample_size, "power"), drop = FALSE]
  }
  e$phase18_power_target_sample_size <- function(curve, target_power, sample_size) {
    data.frame(n_target = max(curve[[sample_size]]), status = "achieved")
  }
  e
}

wave18b_bad_counts <- function() {
  list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, 0, -1, 1.2, TRUE, "1",
       c(1, 2), matrix(1), as.double(.Machine$integer.max) + 1)
}

wave18b_bad_strings <- function() {
  list(NULL, character(), NA_character_, "", " \t", c("x", "y"), 1L,
       FALSE, matrix("x"))
}

wave18b_bad_flags <- function() {
  list(NULL, logical(), NA, NA_integer_, 0, 1, "TRUE", c(TRUE, FALSE),
       matrix(TRUE))
}

test_that("grid validates all scalar names, flags and adapter functions up front", {
  e <- wave18b_source()
  run <- e$phase18_run_power_grid
  args <- wave18b_args()
  for (key in c("surface", "effect_name", "target_parameter", "sample_size",
                "backend")) {
    for (bad in wave18b_bad_strings()) {
      expect_error(wave18b_call(run, args, key, bad), key, fixed = TRUE)
    }
  }
  for (key in c("dgp_fun", "fit_fun", "summarise_fun")) {
    for (bad in list(NULL, FALSE, 1, "mean", list(function() NULL))) {
      expect_error(wave18b_call(run, args, key, bad), key, fixed = TRUE)
    }
    missing_arg <- args
    missing_arg[[key]] <- NULL
    expect_error(do.call(run, missing_arg), key, fixed = TRUE)
  }
  for (bad in wave18b_bad_flags()) {
    expect_error(wave18b_call(run, args, "overwrite", bad), "overwrite")
  }
  expect_error(wave18b_call(run, args, "effect_name", "n"), "different")
  for (bad in wave18b_bad_strings()[-1L]) {
    expect_error(wave18b_call(run, args, "result_dir", bad), "result_dir")
  }
  path <- tempfile()
  withr::defer(unlink(path))
  file.create(path)
  expect_error(wave18b_call(run, args, "result_dir", path), "result_dir")
})

test_that("grid rejects invalid integer controls and probability boundaries", {
  run <- wave18b_source()$phase18_run_power_grid
  args <- wave18b_args()
  for (key in c("n_rep", "master_seed", "cores")) {
    for (bad in wave18b_bad_counts()) {
      expect_error(wave18b_call(run, args, key, bad), key, fixed = TRUE)
    }
  }
  for (key in c("conf.level", "target_power")) {
    for (bad in list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, 0, 1, -0.1,
                     1.1, TRUE, "0.8", c(0.5, 0.9), matrix(0.8))) {
      expect_error(wave18b_call(run, args, key, bad), key, fixed = TRUE)
    }
  }
  for (bad in list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, FALSE, "0",
                   c(0, 1), matrix(0))) {
    expect_error(wave18b_call(run, args, "null_value", bad), "null_value")
  }
  expect_error(wave18b_call(run, args, "n_rep", .Machine$integer.max),
               "integer range")
})

test_that("effect vectors must be finite, nonempty and distinct", {
  run <- wave18b_source()$phase18_run_power_grid
  args <- wave18b_args()
  for (bad in list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, c(0, NA),
                   c(0, Inf), c(0, NaN), TRUE, "0.1", list(1), matrix(1:2),
                   c(0, 0), c(-0.3, 1, -0.3))) {
    expect_error(wave18b_call(run, args, "effect_values", bad), "effect_values")
  }
  expect_error(wave18b_call(run, args, "effect_values", c(0, -0)), "duplicate")
})

test_that("base conditions require well-shaped columns and positive sample sizes", {
  run <- wave18b_source()$phase18_run_power_grid
  args <- wave18b_args()
  for (bad in list(NULL, list(n = 1L), matrix(1L), data.frame(),
                   data.frame(n = integer()), data.frame(other = 1L))) {
    expect_error(wave18b_call(run, args, "base_conditions", bad),
                 "base_conditions")
  }
  for (bad in list(NA_real_, NaN, Inf, -Inf, 0, -1, 1.2, TRUE, "20",
                   c(1, NA), c(2, 0), .Machine$integer.max + 1)) {
    expect_error(wave18b_call(run, args, "base_conditions", data.frame(n = bad)),
                 "whole numbers")
  }
  x <- data.frame(n = 1:2, other = 1:2)
  names(x) <- c("n", "n")
  expect_error(wave18b_call(run, args, "base_conditions", x), "unique")
  names(x) <- c("n", " ")
  expect_error(wave18b_call(run, args, "base_conditions", x), "column names")
  names(x) <- c("n", NA_character_)
  expect_error(wave18b_call(run, args, "base_conditions", x), "column names")
  x <- data.frame(n = 1:2)
  x$other <- I(list(1, 2))
  expect_error(wave18b_call(run, args, "base_conditions", x), "vector columns")
  x$other <- I(matrix(1:4, nrow = 2))
  expect_error(wave18b_call(run, args, "base_conditions", x), "vector columns")
  for (bad in list(NaN, Inf, -Inf)) {
    x <- data.frame(n = 1:2, other = bad)
    expect_error(wave18b_call(run, args, "base_conditions", x), "other")
  }
})

test_that("valid grids preserve schema, custom sample sizes and scalar effects", {
  e <- wave18b_engine()
  args <- wave18b_args()
  args$base_conditions <- data.frame(n_group = c(2L, 5L), beta_mu_x = NA_real_)
  args$sample_size <- "n_group"
  args$effect_values <- c(-0.5, 0, 0.7)
  args$null_value <- -0.5
  args$cores <- 2L
  args$backend <- "custom"
  args$overwrite <- TRUE
  args$result_dir <- tempfile()
  args$conf.level <- 0.9
  args$target_power <- 0.95
  out <- do.call(e$phase18_run_power_grid, args)
  expect_identical(names(out), c("surface", "effect_name", "target_parameter",
                                 "sample_size_column", "registry", "parallel",
                                 "results", "summary", "power", "curve", "sample_size"))
  expect_identical(out$sample_size_column, "n_group")
  expect_identical(out$parallel, list(cores = 2L, backend = "custom"))
  expect_equal(nrow(out$power), 6L)
  expect_equal(sum(out$registry$cells$is_null), 2L)
  expect_identical(names(out$curve), c("n_group", "power"))
  expect_equal(out$sample_size$n_target, 5)
  args$effect_values <- -0.1
  expect_equal(nrow(do.call(e$phase18_run_power_grid, args)$power), 2L)
})

test_that("malformed grid helper results fail at their schema boundary", {
  args <- wave18b_args()
  e <- wave18b_engine()
  e$phase18_power_grid_conditions <- function(...) data.frame(n = 1L)
  expect_error(do.call(e$phase18_run_power_grid, args), "effect_size")
  e$phase18_power_grid_conditions <- function(...) {
    data.frame(n = 1L, effect_size = Inf, is_null = FALSE)
  }
  expect_error(do.call(e$phase18_run_power_grid, args), "finite effect_size")
  e$phase18_power_grid_conditions <- function(...) {
    data.frame(n = 1L, effect_size = 0, is_null = NA)
  }
  expect_error(do.call(e$phase18_run_power_grid, args), "is_null")
  e$phase18_power_grid_conditions <- function(...) {
    data.frame(n = 0L, effect_size = 0, is_null = TRUE)
  }
  expect_error(do.call(e$phase18_run_power_grid, args), "whole numbers")
  e <- wave18b_engine()
  for (bad in list(NULL, list(), list(cells = data.frame(n = 1)),
                   list(cells = data.frame(n = 1), seeds = integer()))) {
    e$phase18_cell_registry <- function(...) bad
    expect_error(do.call(e$phase18_run_power_grid, args), "registry")
  }
  e$phase18_cell_registry <- function(...) list(cells = data.frame(n = 1), seeds = 1)
  expect_error(do.call(e$phase18_run_power_grid, args), "cell_id")
  for (id in list(c("a", "a"), c("a", NA), c("a", " "))) {
    e$phase18_cell_registry <- function(...) {
      list(cells = data.frame(cell_id = id, n = 1, effect_size = 0,
                              is_null = TRUE), seeds = 1)
    }
    expect_error(do.call(e$phase18_run_power_grid, args), "unique")
  }
})

test_that("missing summary parameters and malformed downstream tables are diagnosed", {
  e <- wave18b_engine()
  args <- wave18b_args()
  for (bad in list(NULL, list(), data.frame(), data.frame(cell_id = "cell1"))) {
    e$phase18_result_summaries <- function(...) bad
    expect_error(do.call(e$phase18_run_power_grid, args), "summary")
  }
  e$phase18_result_summaries <- function(...) {
    data.frame(surface = "mock", cell_id = "unknown", parameter = "mu:x")
  }
  expect_error(do.call(e$phase18_run_power_grid, args), "unknown cell_id")
  e <- wave18b_engine()
  expect_error(wave18b_call(e$phase18_run_power_grid, args, "target_parameter",
                            "absent"), "target_parameter")
  e$phase18_assemble_power_table <- function(...) data.frame(power = 0.5)
  expect_error(do.call(e$phase18_run_power_grid, args), "required column")
  e$phase18_assemble_power_table <- function(...) {
    data.frame(cell_id = "cell1", parameter = "other", n = 10, power = 0.1)
  }
  expect_error(do.call(e$phase18_run_power_grid, args), "power table")
  e <- wave18b_engine()
  e$phase18_power_curve_data <- function(...) data.frame(power = 0.5)
  expect_error(do.call(e$phase18_run_power_grid, args), "curve")
  e <- wave18b_engine()
  e$phase18_power_target_sample_size <- function(...) data.frame(n_target = 1L)
  expect_error(do.call(e$phase18_run_power_grid, args), "status")
  e$phase18_power_target_sample_size <- function(...) data.frame(status = character())
  expect_equal(nrow(do.call(e$phase18_run_power_grid, args)$sample_size), 0L)
})

test_that("all surface wrappers validate adapters and forward their sample sizes", {
  specs <- list(
    list(fun = "phase18_run_gaussian_ls_power", surface = "gaussian_ls_power",
         column = "n", adapters = c("phase18_dgp_gaussian_ls_cell",
         "phase18_fit_gaussian_ls", "phase18_summarise_gaussian_ls_fit")),
    list(fun = "phase18_run_meta_v_power", surface = "meta_v_power",
         column = "n_study", adapters = c("phase18_dgp_meta_v_cell",
         "phase18_fit_meta_v", "phase18_summarise_meta_v_fit")),
    list(fun = "phase18_run_poisson_mu_re_power", surface = "poisson_mu_re_power",
         column = "n_group", adapters = c("phase18_dgp_poisson_mu_re_cell",
         "phase18_fit_poisson_mu_re", "phase18_summarise_poisson_mu_re_fit"))
  )
  for (spec in specs) {
    e <- wave18b_engine()
    run <- e[[spec$fun]]
    base <- data.frame(size = c(5L, 10L))
    names(base) <- spec$column
    expect_error(run(base_conditions = data.frame(other = 1)), "required column")
    invalid <- base
    invalid[[spec$column]][1] <- 0
    expect_error(run(base_conditions = invalid), "whole numbers")
    for (adapter in spec$adapters) {
      expect_error(run(base_conditions = base), adapter, fixed = TRUE)
      e[[adapter]] <- 1L
      expect_error(run(base_conditions = base), adapter, fixed = TRUE)
      e[[adapter]] <- function(...) NULL
    }
    out <- run(base_conditions = base, effect_values = c(0, 0.3))
    expect_identical(out$surface, spec$surface)
    expect_identical(out$sample_size_column, spec$column)
    expect_equal(nrow(out$power), 4L)
    expect_error(run(base_conditions = base, target_power = 1), "target_power")
    if (spec$column != "n") {
      base$custom <- c(11, 12)
      out <- run(base_conditions = base, sample_size = "custom")
      expect_identical(out$sample_size_column, "custom")
      expect_error(run(base_conditions = base, sample_size = NA_character_),
                   "sample_size")
      base[[spec$column]] <- -1
      expect_error(run(base_conditions = base, sample_size = "custom"),
                   spec$column, fixed = TRUE)
    }
  }
})

test_that("Poisson grouped counts cannot be invalid or overflow", {
  run <- wave18b_source(TRUE)$phase18_run_poisson_mu_re_power
  for (bad in list(0, -1, 2.5, NA_real_, NaN, Inf, "2")) {
    expect_error(run(base_conditions = data.frame(n_group = 5L,
                                                   n_per_group = bad)),
                 "n_per_group")
  }
  expect_error(run(base_conditions = data.frame(n_group = 100000L,
                                                 n_per_group = 100000L)),
               "integer range")
})

test_that("writer validates its complete input before creating output", {
  e <- wave18b_source()
  write <- e$phase18_write_power_grid_tables
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  good <- wave18b_fixture()
  for (bad in list(NULL, 1L, list(), data.frame(a = 1L))) {
    expect_error(write(bad, root), "result")
  }
  for (key in names(good)) {
    x <- good
    x[[key]] <- NULL
    expect_error(write(x, root), "result")
  }
  x <- c(good, good["power"])
  expect_error(write(x, root), "result")
  for (bad in wave18b_bad_strings()) {
    x <- good
    x["surface"] <- list(bad)
    expect_error(write(x, root), "surface")
  }
  for (bad in list(NULL, data.frame(cells = 1), list(), list(cells_extra = 1),
                   list(cells = NULL), list(cells = data.frame(x = 1)))) {
    x <- good
    x["registry"] <- list(bad)
    expect_error(write(x, root), "registry")
  }
  for (key in c("power", "curve", "sample_size", "summary")) {
    for (bad in list(NULL, list(a = 1L), matrix(1), data.frame(),
                     data.frame(unrelated = 1))) {
      x <- good
      x[key] <- list(bad)
      expect_error(write(x, root), key, fixed = TRUE)
    }
  }
  for (key in c("power", "summary")) {
    x <- good
    x[[key]] <- x[[key]][FALSE, , drop = FALSE]
    expect_error(write(x, root), "non-empty")
  }
  x <- good
  x$registry$cells <- x$registry$cells[FALSE, , drop = FALSE]
  expect_error(write(x, root), "non-empty")
  x <- good
  x$summary$bad <- I(list(1, 2))
  expect_error(write(x, root), "CSV-compatible")
  x <- good
  x$summary$bad <- I(matrix(1:4, nrow = 2))
  expect_error(write(x, root), "CSV-compatible")
  for (bad in list("cell_id", " ", NA_character_)) {
    x <- good
    names(x$summary)[2] <- bad
    expect_error(write(x, root), "column names")
  }
  expect_false(file.exists(root))
})

test_that("writer checks power domains, registry identities and declared size columns", {
  e <- wave18b_source()
  write <- e$phase18_write_power_grid_tables
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  good <- wave18b_fixture()
  for (key in c("curve", "power")) {
    for (bad in list(-0.1, 1.1, Inf, -Inf, "0.5", TRUE)) {
      x <- good
      x[[key]]$power <- bad
      expect_error(write(x, root), "power must be numeric")
    }
  }
  for (bad in list(c("a", "a"), c("a", NA), c("a", " "))) {
    x <- good
    x$registry$cells$cell_id <- bad
    expect_error(write(x, root), "unique non-missing")
  }
  for (key in c("power", "summary")) {
    for (bad in list("unknown", NA_character_)) {
      x <- good
      x[[key]]$cell_id[1] <- bad
      expect_error(write(x, root), "unknown cell_id")
    }
  }
  x <- good
  x$sample_size_column <- "other"
  expect_error(write(x, root), "missing sample-size")
  x$sample_size_column <- NA_character_
  expect_error(write(x, root), "sample_size_column")
  x$sample_size_column <- "n"
  x$curve$n <- NULL
  expect_error(write(x, root), "missing sample-size")
  for (bad in list(NA_real_, Inf, 0, -1, 2.5, "3")) {
    x <- good
    x$sample_size_column <- "n"
    x$registry$cells$n <- bad
    expect_error(write(x, root), "whole numbers")
    x <- good
    x$sample_size_column <- "n"
    x$curve$n <- bad
    expect_error(write(x, root), "whole numbers")
  }
  expect_false(file.exists(root))
})

test_that("output paths, filename prefixes and overwrite flags are validated", {
  e <- wave18b_source()
  write <- e$phase18_write_power_grid_tables
  x <- wave18b_fixture()
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  for (bad in wave18b_bad_strings()) {
    expect_error(write(x, bad), "output_dir")
    expect_error(write(x, root, prefix = bad), "prefix")
    expect_error(e$phase18_power_grid_paths(bad, "ok"), "table_dir")
  }
  for (bad in c(".", "..", "../outside", "a/b", "a\\b", "C:outside",
                "absolute/path", "bad\nname")) {
    expect_error(write(x, root, prefix = bad), "prefix")
    expect_error(e$phase18_power_grid_paths(root, bad), "prefix")
  }
  for (bad in wave18b_bad_flags()) {
    expect_error(write(x, root, overwrite = bad), "overwrite")
  }
  expect_false(file.exists(root))
  file.create(root)
  expect_error(write(x, root), "output_dir")
  expect_error(write(x, file.path(root, "child")), "Cannot create")
  unlink(root)
  dir.create(root)
  file.create(file.path(root, "tables"))
  expect_error(write(x, root), "not a directory")
  unlink(file.path(root, "tables"))
  block <- file.path(root, "tables", "power-curve.csv")
  dir.create(block, recursive = TRUE)
  expect_error(write(x, root, overwrite = TRUE), "is a directory")
  expect_false(file.exists(file.path(root, "tables", "power-power.csv")))
})

test_that("manifest requires named scalar file paths and preserves missing-file metadata", {
  manifest <- wave18b_source()$phase18_power_grid_manifest
  root <- tempfile()
  dir.create(root)
  withr::defer(unlink(root, recursive = TRUE))
  p <- file.path(root, "a.csv")
  utils::write.csv(data.frame(a = c("first\nline", "second")), p,
                   row.names = FALSE)
  for (bad in wave18b_bad_strings()) {
    expect_error(manifest(bad, list(a = p)), "surface")
    expect_error(manifest("mock", list(a = bad)), "paths")
  }
  for (bad in list(NULL, list(), character(), list(p), c(p),
                   data.frame(a = p), list(a = p, a = p),
                   stats::setNames(list(p), " "),
                   stats::setNames(list(p), NA_character_), list(a = list(p)),
                   list(a = p, b = p), list(a = root))) {
    expect_error(manifest("mock", bad), "paths")
  }
  missing <- file.path(root, "missing.csv")
  m <- manifest("mock", list(first = p, second = missing))
  expect_identical(names(m), c("surface", "artifact", "path", "exists", "n_rows"))
  expect_identical(m$artifact, c("first", "second"))
  expect_identical(m$exists, c(TRUE, FALSE))
  expect_identical(m$n_rows, c(2L, NA_integer_))
  expect_identical(manifest("mock", c(first = p, second = missing)), m)
  empty <- file.path(root, "empty.csv")
  file.create(empty)
  expect_error(manifest("mock", list(empty = empty)), "Cannot read")
})

test_that("writer keeps return schema, verifies real rows and honors overwrite", {
  e <- wave18b_source()
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  x <- wave18b_fixture()
  x$sample_size_column <- "n"
  x$summary$note <- c("quoted, value", "a\nsecond line")
  out <- e$phase18_write_power_grid_tables(x, root, "test-grid")
  expect_identical(names(out), c("surface", "output_dir", "table_dir", "paths",
                                 "manifest_csv", "manifest", "result"))
  expect_identical(names(out$paths), c("power_csv", "curve_csv", "sample_size_csv",
                                      "conditions_csv", "replicate_csv"))
  expect_identical(out$result, x)
  expect_identical(out$output_dir, normalizePath(root))
  expect_identical(out$manifest$artifact, names(out$paths))
  expect_identical(out$manifest$path, unlist(out$paths, use.names = FALSE))
  expect_identical(out$manifest$n_rows, c(2L, 2L, 1L, 2L, 2L))
  expect_true(all(out$manifest$exists))
  expect_identical(out$manifest, e$phase18_power_grid_manifest(x$surface, out$paths))
  back <- utils::read.csv(out$manifest_csv, stringsAsFactors = FALSE)
  expect_equal(back, out$manifest)
  expect_equal(length(list.files(out$table_dir, all.files = TRUE,
                                 no.. = TRUE)), 6L)
  before <- tools::md5sum(c(unlist(out$paths), out$manifest_csv))
  x$power$power <- c(1, 0)
  expect_error(e$phase18_write_power_grid_tables(x, root, "test-grid"),
               "already exists")
  expect_identical(tools::md5sum(names(before)), before)
  changed <- e$phase18_write_power_grid_tables(x, root, "test-grid", TRUE)
  expect_equal(utils::read.csv(changed$paths$power_csv)$power, c(1, 0))
  expect_identical(changed$manifest, out$manifest)
})

test_that("minimal runner tables, missing estimates and empty derived tables persist", {
  e <- wave18b_source()
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  x <- list(surface = "fake", power = data.frame(power = 0.5),
            curve = data.frame(n = 1L, power = 0.5),
            sample_size = data.frame(status = "no_data"),
            registry = list(cells = data.frame(cell_id = "c1")),
            summary = data.frame(cell_id = "c1"))
  out <- e$phase18_write_power_grid_tables(x, root)
  expect_identical(out$manifest$n_rows, rep(1L, 5))
  x$power$power <- NA_real_
  x$curve <- data.frame(n = integer(), power = numeric())
  x$sample_size <- data.frame(status = character())
  out <- e$phase18_write_power_grid_tables(x, root, overwrite = TRUE)
  expect_identical(out$manifest$n_rows, c(1L, 0L, 0L, 1L, 1L))
  x$power$power <- NA
  expect_true(all(e$phase18_write_power_grid_tables(x, root,
                                                    overwrite = TRUE)$manifest$exists))
})

test_that("manifest-only collisions and active writer locks prevent publication", {
  e <- wave18b_source()
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  table_dir <- file.path(root, "tables")
  dir.create(table_dir, recursive = TRUE)
  manifest <- file.path(table_dir, "power-manifest.csv")
  writeLines("keep me", manifest)
  expect_error(e$phase18_write_power_grid_tables(wave18b_fixture(), root),
               "already exists")
  expect_identical(readLines(manifest), "keep me")
  expect_identical(list.files(table_dir), "power-manifest.csv")
  unlink(manifest)
  lock <- file.path(table_dir, ".power-power-grid.lock")
  dir.create(lock)
  expect_error(e$phase18_write_power_grid_tables(wave18b_fixture(), root), "lock")
  expect_true(dir.exists(lock))
  expect_length(list.files(table_dir), 0L)
})

test_that("staging failures leave no public files and preserve old artifacts", {
  e <- wave18b_source()
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  x <- wave18b_fixture()
  original <- e$phase18_power_output_csv
  e$phase18_power_output_csv <- function(x, path) {
    if (endsWith(path, "-curve.csv")) stop("simulated write error")
    original(x, path)
  }
  expect_error(e$phase18_write_power_grid_tables(x, root), "simulated write error")
  table_dir <- file.path(root, "tables")
  expect_length(list.files(table_dir, all.files = TRUE, no.. = TRUE), 0L)
  e$phase18_power_output_csv <- original
  out <- e$phase18_write_power_grid_tables(x, root)
  before <- tools::md5sum(c(unlist(out$paths), out$manifest_csv))
  e$phase18_power_output_csv <- function(x, path) {
    if (endsWith(path, "-replicates.csv")) x <- x[1, , drop = FALSE]
    original(x, path)
  }
  expect_error(e$phase18_write_power_grid_tables(x, root, overwrite = TRUE),
               "metadata")
  expect_identical(tools::md5sum(names(before)), before)
  e$phase18_power_output_csv <- function(x, path) {
    if (endsWith(path, "-manifest.csv")) x$path <- "incorrect"
    original(x, path)
  }
  expect_error(e$phase18_write_power_grid_tables(x, root, overwrite = TRUE),
               "verification")
  expect_identical(tools::md5sum(names(before)), before)
  expect_length(list.files(table_dir, all.files = TRUE, no.. = TRUE), 6L)
})

test_that("publication errors restore prior artifacts and remove fresh partial files", {
  e <- wave18b_source()
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  x <- wave18b_fixture()
  move <- e$phase18_power_output_move
  fail_install <- function(from, to) {
    if (endsWith(from, "-curve.csv") && endsWith(to, "-curve.csv")) return(FALSE)
    move(from, to)
  }
  e$phase18_power_output_move <- fail_install
  expect_error(e$phase18_write_power_grid_tables(x, root), "Cannot publish")
  table_dir <- file.path(root, "tables")
  expect_length(list.files(table_dir, all.files = TRUE, no.. = TRUE), 0L)
  e$phase18_power_output_move <- move
  out <- e$phase18_write_power_grid_tables(x, root)
  before <- tools::md5sum(c(unlist(out$paths), out$manifest_csv))
  x$power$power <- c(1, 1)
  e$phase18_power_output_move <- fail_install
  expect_error(e$phase18_write_power_grid_tables(x, root, overwrite = TRUE),
               "Cannot publish")
  expect_identical(tools::md5sum(names(before)), before)
  e$phase18_power_output_move <- function(from, to) {
    if (endsWith(to, "backup-3")) return(FALSE)
    move(from, to)
  }
  expect_error(e$phase18_write_power_grid_tables(x, root, overwrite = TRUE),
               "Cannot back up")
  expect_identical(tools::md5sum(names(before)), before)
  expect_length(list.files(table_dir, all.files = TRUE, no.. = TRUE), 6L)
})

test_that("failed rollback retains recoverable backups rather than deleting them", {
  e <- wave18b_source()
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  x <- wave18b_fixture()
  out <- e$phase18_write_power_grid_tables(x, root)
  old <- readLines(out$paths$power_csv)
  move <- e$phase18_power_output_move
  e$phase18_power_output_move <- function(from, to) {
    if (endsWith(from, "backup-1")) return(FALSE)
    if (endsWith(from, "-curve.csv") && endsWith(to, "-curve.csv")) return(FALSE)
    move(from, to)
  }
  messages <- character()
  expect_error(withCallingHandlers(
    e$phase18_write_power_grid_tables(x, root, overwrite = TRUE),
    warning = function(w) {
      messages <<- c(messages, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  ), "Cannot publish")
  expect_true(any(grepl("rollback incomplete", messages)))
  backup <- list.files(out$table_dir, pattern = "^backup-1$", recursive = TRUE,
                       all.files = TRUE, full.names = TRUE)
  expect_length(backup, 1L)
  expect_identical(readLines(backup), old)
})

test_that("run-and-write preflights controls and collisions before calling the runner", {
  e <- wave18b_source()
  run <- e$phase18_run_and_write_power_grid
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  calls <- 0L
  observed <- NULL
  fake <- function(n_rep, master_seed, cores, backend, extra = NULL) {
    calls <<- calls + 1L
    observed <<- list(n_rep, master_seed, cores, backend, extra)
    wave18b_fixture()
  }
  args <- list(run_fun = fake, output_dir = root, prefix = "mock")
  expect_error(run(output_dir = root, prefix = "mock"), "run_fun")
  for (bad in list(NULL, 1L, "fake")) {
    expect_error(wave18b_call(run, args, "run_fun", bad), "run_fun")
  }
  for (key in c("n_rep", "master_seed", "cores")) {
    for (bad in wave18b_bad_counts()) {
      expect_error(wave18b_call(run, args, key, bad), key, fixed = TRUE)
    }
  }
  for (key in c("output_dir", "prefix", "backend")) {
    for (bad in wave18b_bad_strings()) {
      expect_error(wave18b_call(run, args, key, bad), key, fixed = TRUE)
    }
  }
  for (bad in wave18b_bad_flags()) {
    expect_error(wave18b_call(run, args, "overwrite", bad), "overwrite")
  }
  expect_error(wave18b_call(run, args, "prefix", "../escape"), "prefix")
  expect_identical(calls, 0L)
  expect_false(file.exists(root))
  out <- run(fake, root, "mock", n_rep = 2L, master_seed = 4L,
             cores = 3L, backend = "custom", extra = "pass-through")
  expect_identical(calls, 1L)
  expect_identical(observed, list(2L, 4L, 3L, "custom", "pass-through"))
  expect_true(file.exists(out$manifest_csv))
  expect_error(run(fake, root, "mock"), "already exists")
  expect_identical(calls, 1L)
  run(fake, root, "mock", overwrite = TRUE)
  expect_identical(calls, 2L)
  expect_identical(observed, list(5L, 20260602L, 1L, "none", NULL))
})

test_that("surface output wrappers retain their prefixes and forwarded controls", {
  e <- wave18b_source()
  root <- tempfile()
  withr::defer(unlink(root, recursive = TRUE))
  specs <- c(gaussian_ls = "gaussian-ls-power", meta_v = "meta-v-power",
             poisson_mu_re = "poisson-mu-re-power")
  for (surface in names(specs)) {
    observed <- NULL
    e[[paste0("phase18_run_", surface, "_power")]] <- function(...) {
      observed <<- list(...)
      wave18b_fixture()
    }
    writer <- e[[paste0("phase18_write_", surface, "_power_grid_outputs")]]
    out <- writer(root, n_rep = 2L, master_seed = 11L, cores = 2L,
                  backend = "custom")
    expect_identical(basename(out$manifest_csv),
                     paste0(specs[[surface]], "-manifest.csv"))
    expect_identical(observed, list(n_rep = 2L, master_seed = 11L,
                                    cores = 2L, backend = "custom"))
    expect_error(writer(root), "already exists")
    expect_error(writer(root, overwrite = NA), "overwrite")
  }
})
