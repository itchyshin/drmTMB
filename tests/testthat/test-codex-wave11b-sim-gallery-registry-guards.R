wave11b_sim_environment <- function() {
  env <- new.env(parent = baseenv())
  for (script in c(
    "sim_gallery.R",
    "sim_gallery_grain.R",
    "sim_registry.R"
  )) {
    relative <- file.path("sim", "R", script)
    path <- system.file(relative, package = "drmTMB")
    if (!nzchar(path) || !file.exists(path)) {
      path <- file.path(
        testthat::test_path("..", ".."),
        "inst",
        relative
      )
    }
    sys.source(path, envir = env)
  }
  env
}

wave11b_with_rng_state <- function(code) {
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) {
    old_seed <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  }
  on.exit({
    if (had_seed) {
      assign(".Random.seed", old_seed, envir = .GlobalEnv)
    } else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
      rm(list = ".Random.seed", envir = .GlobalEnv)
    }
  }, add = TRUE)
  force(code)
}

wave11b_remove_seed <- function() {
  if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
    rm(list = ".Random.seed", envir = .GlobalEnv)
  }
  invisible(NULL)
}

wave11b_gallery_plot_fixture <- function() {
  list(
    aggregate = data.frame(cell_id = "demo_001", bias = 0.02),
    replicates = data.frame(
      cell_id = c("demo_001", "demo_001"),
      replicate = 1:2,
      estimate = c(0.1, 0.2)
    ),
    coverage = data.frame(cell_id = "demo_001", coverage = 0.95),
    manifest = data.frame(cell_id = "demo_001", status = "ok"),
    failures = data.frame()
  )
}

test_that("gallery writers reject malformed output directories and flags", {
  sim <- wave11b_sim_environment()
  write_inputs <- sim$phase18_write_count_mu_re_gallery_inputs
  render <- sim$phase18_render_count_mu_re_gallery
  invalid_paths <- list(
    NULL, character(), NA_character_, "", "  ", 1L, FALSE, c("a", "b")
  )
  for (path in invalid_paths) {
    expect_error(write_inputs(NULL, path), "output_dir")
    expect_error(render(NULL, path), "output_dir")
  }

  output_dir <- tempfile("wave11b-gallery-")
  withr::defer(unlink(output_dir, recursive = TRUE))
  invalid_flags <- list(
    NULL, logical(), NA, NA_integer_, 0L, 1L, "TRUE", c(TRUE, FALSE)
  )
  for (flag in invalid_flags) {
    expect_error(write_inputs(NULL, output_dir, flag), "overwrite")
    expect_error(
      render(NULL, output_dir, overwrite = flag),
      "overwrite"
    )
    expect_error(
      sim$phase18_assert_gallery_overwrite(list(output_dir), flag),
      "overwrite"
    )
  }
  expect_false(file.exists(output_dir))

  file_path <- tempfile("wave11b-not-a-directory-")
  withr::defer(unlink(file_path))
  expect_true(file.create(file_path))
  expect_error(write_inputs(NULL, file_path), "output_dir")
  expect_error(render(NULL, file_path), "output_dir")
  expect_error(
    write_inputs(NULL, file.path(file_path, "child")),
    "output_dir"
  )
})

test_that("gallery rendering validates arguments before optional dependencies", {
  sim <- wave11b_sim_environment()
  render <- sim$phase18_render_count_mu_re_gallery
  output_dir <- tempfile("wave11b-render-")
  withr::defer(unlink(output_dir, recursive = TRUE))
  template <- tempfile(fileext = ".Rmd")
  withr::defer(unlink(template))
  writeLines("# Test gallery", template)

  for (filename in list(
    NULL, character(), NA_character_, "", "  ", 1L, c("a", "b"),
    ".", "..", "../gallery.html", "sub/gallery.html", "sub\\gallery.html"
  )) {
    expect_error(
      render(NULL, output_dir, output_file = filename, template = template),
      "output_file"
    )
  }
  for (notes in list(NULL, character(), NA_character_, 1L, c("a", "b"))) {
    expect_error(
      render(NULL, output_dir, notes = notes, template = template),
      "notes"
    )
  }
  for (bad_template in list(
    NULL, character(), NA_character_, "", "  ", 1L,
    c("one.Rmd", "two.Rmd"), tempfile(), tempdir()
  )) {
    expect_error(
      render(NULL, output_dir, template = bad_template),
      "template"
    )
  }
  for (filename in c(
    "count-mu-aggregate.csv", "count-mu-replicates.csv",
    "count-mu-coverage.csv", "count-mu-manifest.csv", "count-mu-failures.csv",
    "COUNT-MU-AGGREGATE.CSV"
  )) {
    expect_error(
      render(
        NULL,
        output_dir,
        output_file = filename,
        overwrite = TRUE,
        template = template
      ),
      "output_file"
    )
  }
  expect_false(dir.exists(output_dir))

  dir.create(output_dir)
  report <- file.path(output_dir, "gallery.html")
  writeLines("existing report", report)
  expect_error(
    render(NULL, output_dir, output_file = "gallery.html", overwrite = TRUE,
           template = file.path(output_dir, ".", "gallery.html")),
    "template"
  )
  csv <- file.path(output_dir, "count-mu-aggregate.csv")
  writeLines("protected input", csv)
  expect_error(
    render(NULL, output_dir, overwrite = TRUE, template = csv),
    "template"
  )
  expect_identical(readLines(csv), "protected input")
  expect_identical(readLines(report), "existing report")
  expect_error(
    render(NULL, output_dir, output_file = "gallery.html", template = template),
    "Gallery output already exists"
  )
  expect_identical(readLines(report), "existing report")
  dir.create(file.path(output_dir, "directory.html"))
  expect_error(
    render(
      NULL,
      output_dir,
      output_file = "directory.html",
      overwrite = TRUE,
      template = template
    ),
    "output_file"
  )
})

test_that("gallery overwrite checks validate paths and preserve valid inputs", {
  sim <- wave11b_sim_environment()
  check <- sim$phase18_assert_gallery_overwrite
  path <- tempfile("wave11b-artifact-")
  withr::defer(unlink(path))
  paths <- list(first = path, second = paste0(path, ".other"))
  for (bad_paths in list(
    NULL, list(), character(), NA_character_, "", "  ", 1L,
    list(NULL), list(NA_character_), list(""), list(1L),
    list(character()), list(c("a", "b")), list(path, FALSE),
    data.frame(path = path)
  )) {
    expect_error(check(bad_paths, FALSE), "paths")
    expect_error(check(bad_paths, TRUE), "paths")
  }
  expect_error(check(list(tempdir()), TRUE), "directories")
  expect_error(check(list(tempdir()), FALSE), "directories")

  result <- withVisible(check(paths, FALSE))
  expect_false(result$visible)
  expect_identical(result$value, paths)
  expect_identical(check(unlist(paths), FALSE), unlist(paths))
  expect_identical(check(paths, c(replace = FALSE)), paths)
  expect_identical(check(paths, c(replace = TRUE)), paths)
  writeLines("keep me", path)
  expect_error(check(paths, FALSE), "already exists")
  expect_error(check(paths, c(replace = FALSE)), "already exists")
  expect_identical(check(paths, TRUE), paths)
  expect_identical(readLines(path), "keep me")
})

test_that("gallery failure tables retain their typed fallback and supplied schema", {
  sim <- wave11b_sim_environment()
  failure_table <- sim$phase18_gallery_failure_table
  expected <- c(
    cell_id = "character",
    replicate = "integer",
    seed = "integer",
    status = "character",
    severity = "character",
    message = "character",
    skipped = "logical"
  )
  for (empty in list(NULL, list(), data.frame(), character())) {
    table <- failure_table(empty)
    expect_true(is.data.frame(table))
    expect_identical(nrow(table), 0L)
    expect_identical(vapply(table, typeof, character(1)), expected)
  }
  populated <- data.frame(
    cell_id = "demo_001",
    message = "fit failed",
    skipped = FALSE
  )
  expect_identical(failure_table(populated), populated)
  empty_schema <- populated[FALSE, , drop = FALSE]
  expect_identical(failure_table(empty_schema), empty_schema)
})

test_that("gallery CSV artifacts are complete and protected before rewriting", {
  sim <- wave11b_sim_environment()
  sim$phase18_count_mu_re_plot_data <- function(pilot) pilot
  output_dir <- tempfile("wave11b-inputs-")
  withr::defer(unlink(output_dir, recursive = TRUE))
  pilot <- wave11b_gallery_plot_fixture()
  write_inputs <- sim$phase18_write_count_mu_re_gallery_inputs
  paths <- write_inputs(pilot, output_dir)
  expect_identical(
    names(paths),
    c(
      "aggregate_csv", "replicate_csv", "coverage_csv",
      "manifest_csv", "failures_csv", "plot_data"
    )
  )
  csv_paths <- unlist(paths[1:5], use.names = FALSE)
  expect_true(all(file.exists(csv_paths)))
  expect_true(all(dirname(csv_paths) == normalizePath(output_dir)))
  expect_identical(
    basename(csv_paths),
    c(
      "count-mu-aggregate.csv", "count-mu-replicates.csv",
      "count-mu-coverage.csv", "count-mu-manifest.csv", "count-mu-failures.csv"
    )
  )
  expect_identical(
    vapply(csv_paths, function(path) nrow(utils::read.csv(path)), integer(1),
      USE.NAMES = FALSE
    ),
    c(1L, 2L, 1L, 1L, 0L)
  )
  expect_identical(
    names(utils::read.csv(paths$failures_csv)),
    c("cell_id", "replicate", "seed", "status", "severity", "message", "skipped")
  )
  expect_identical(paths$plot_data$aggregate, pilot$aggregate)
  expect_identical(paths$plot_data$replicates, pilot$replicates)
  expect_identical(utils::read.csv(paths$replicate_csv)$replicate, 1:2)
  expect_equal(utils::read.csv(paths$replicate_csv)$estimate, c(0.1, 0.2))
  expect_equal(utils::read.csv(paths$coverage_csv)$coverage, 0.95)
  expect_identical(utils::read.csv(paths$manifest_csv)$status, "ok")

  writeLines("sentinel", paths$aggregate_csv)
  expect_error(write_inputs(pilot, output_dir), "already exists")
  expect_identical(readLines(paths$aggregate_csv), "sentinel")
  pilot$aggregate$bias <- 0.75
  pilot$failures <- data.frame(message = "one failure", skipped = TRUE)
  updated <- write_inputs(pilot, output_dir, overwrite = TRUE)
  expect_equal(utils::read.csv(updated$aggregate_csv)$bias, 0.75)
  expect_identical(updated$plot_data$failures, pilot$failures)
  expect_identical(
    utils::read.csv(updated$failures_csv)$message,
    "one failure"
  )

  unlink(updated$failures_csv)
  dir.create(updated$failures_csv)
  writeLines("unchanged", updated$aggregate_csv)
  expect_error(write_inputs(pilot, output_dir, TRUE), "directories")
  expect_identical(readLines(updated$aggregate_csv), "unchanged")
})

test_that("replicate clouds require valid data and required column names", {
  sim <- wave11b_sim_environment()
  can_draw <- sim$phase18_gallery_can_draw_replicate_cloud
  data <- data.frame(
    artifact_grain = rep("replicate", 2L),
    estimate = c(0.2, 0.3)
  )
  expect_true(can_draw(data))
  expect_true(can_draw(data, character()))
  expect_true(can_draw(data, c("artifact_grain", "estimate")))
  expect_true(can_draw(data, c("estimate", "estimate")))
  expect_true(can_draw(data, c(measure = "estimate")))
  expect_false(can_draw(data, c("estimate", "missing")))
  for (required in list(
    NULL, 1L, FALSE, list("estimate"), factor("estimate"),
    NA_character_, "", c("estimate", NA_character_), c("estimate", "")
  )) {
    expect_identical(can_draw(data, required), FALSE)
  }
  expect_false(can_draw(NULL))
  expect_false(can_draw(list(artifact_grain = "replicate")))
  expect_false(can_draw(data[FALSE, , drop = FALSE]))
  expect_false(can_draw(data.frame(estimate = 1)))

  malformed <- data
  names(malformed)[2L] <- NA_character_
  expect_false(can_draw(malformed, NA_character_))
  names(malformed)[2L] <- ""
  expect_false(can_draw(malformed, ""))
})

test_that("replicate-cloud grain and gate predicates agree on all rows", {
  sim <- wave11b_sim_environment()
  can_draw <- sim$phase18_gallery_can_draw_replicate_cloud
  grain <- data.frame(artifact_grain = factor(rep("replicate", 2L)))
  gate <- data.frame(
    replicate_cloud_gate = factor(rep("replicate_clouds_allowed", 2L))
  )
  expect_true(can_draw(grain))
  expect_true(can_draw(gate))
  expect_true(can_draw(cbind(grain, gate)))
  for (bad in c("aggregate", "", NA_character_, "Replicate")) {
    mixed <- data.frame(artifact_grain = c("replicate", bad))
    expect_false(can_draw(mixed))
    expect_false(can_draw(cbind(mixed, gate)))
  }
  for (bad in c("replicate_clouds_blocked", "", NA_character_)) {
    mixed <- data.frame(
      replicate_cloud_gate = c("replicate_clouds_allowed", bad)
    )
    expect_false(can_draw(mixed))
    expect_false(can_draw(cbind(grain, mixed)))
  }
  empty_grain <- structure(
    list(artifact_grain = character()),
    class = "data.frame",
    row.names = 1L
  )
  empty_gate <- structure(
    list(replicate_cloud_gate = character()),
    class = "data.frame",
    row.names = 1L
  )
  expect_false(can_draw(empty_grain))
  expect_false(can_draw(empty_gate))
})

test_that("replicate-cloud metadata must describe every row exactly once", {
  sim <- wave11b_sim_environment()
  can_draw <- sim$phase18_gallery_can_draw_replicate_cloud
  metadata <- c(
    artifact_grain = "replicate",
    replicate_cloud_gate = "replicate_clouds_allowed"
  )
  for (column in names(metadata)) {
    value <- metadata[[column]]
    for (size in c(0L, 1L, 3L)) {
      columns <- list(estimate = c(0.1, 0.2))
      columns[[column]] <- rep(value, size)
      malformed <- structure(columns, class = "data.frame", row.names = 1:2)
      expect_identical(can_draw(malformed), FALSE)
      other <- setdiff(names(metadata), column)
      columns[[other]] <- rep(metadata[[other]], 2L)
      malformed <- structure(columns, class = "data.frame", row.names = 1:2)
      expect_identical(can_draw(malformed), FALSE)
    }
    duplicate <- data.frame(first = rep(value, 2L), second = c(value, "bad"))
    names(duplicate) <- c(column, column)
    expect_identical(can_draw(duplicate), FALSE)

    prefix_only <- data.frame(value = rep(value, 2L))
    names(prefix_only) <- paste0(column, "_extra")
    expect_identical(can_draw(prefix_only), FALSE)

    valid <- data.frame(value = rep(value, 2L))
    names(valid) <- column
    expect_identical(can_draw(valid), TRUE)
    expect_identical(can_draw(valid[1L, , drop = FALSE]), TRUE)
  }
})

test_that("gallery value matching rejects vacuous and recycled comparisons", {
  sim <- wave11b_sim_environment()
  matches <- sim$phase18_gallery_all_values
  expect_true(matches(c("replicate", "replicate"), "replicate"))
  expect_true(matches(factor(c("replicate", "replicate")), "replicate"))
  expect_true(matches(c(a = "replicate"), c(expected = "replicate")))
  expect_true(matches(1:1, "1"))
  expect_false(matches(c("replicate", NA_character_), "replicate"))
  expect_false(matches(c("replicate", ""), "replicate"))
  expect_false(matches(c("replicate", "aggregate"), "replicate"))
  for (x in list(NULL, character(), integer(), factor(character()), list())) {
    expect_identical(matches(x, "replicate"), FALSE)
  }
  for (value in list(
    NULL, character(), NA_character_, "", 1L, TRUE,
    c("replicate", "replicate"), c("replicate", "aggregate"),
    c("replicate", NA_character_)
  )) {
    expect_identical(matches(rep("replicate", 3L), value), FALSE)
  }
  expect_false(matches(c("a", "b"), c("a", "b")))
})

test_that("registry integer guards reject invalid values without coercion warnings", {
  sim <- wave11b_sim_environment()
  assert_whole <- sim$assert_positive_whole_number
  seed_table <- sim$phase18_seed_table
  invalid <- list(
    NULL, numeric(), NA_integer_, NA_real_, NaN, Inf, -Inf,
    0L, -1L, 1.5, TRUE, "2", c(1L, 2L),
    .Machine$integer.max + 1, 1e100
  )
  for (value in invalid) {
    warnings <- character()
    error <- withCallingHandlers(
      tryCatch(assert_whole(value, "size"), error = identity),
      warning = function(w) {
        warnings <<- c(warnings, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
    expect_identical(warnings, character())
    expect_s3_class(error, "error")
    expect_match(conditionMessage(error), "size.*positive whole number")
    expect_error(seed_table(value, 1L), "n_cells.*positive whole number")
    expect_error(seed_table(1L, value), "n_rep.*positive whole number")
    expect_error(
      seed_table(1L, 1L, value),
      "master_seed.*positive whole number"
    )
  }
  for (value in list(1L, 2, c(size = 2L), c(size = 2), .Machine$integer.max)) {
    result <- withVisible(assert_whole(value, "size"))
    expect_false(result$visible)
    expect_identical(result$value, value)
  }
  expect_silent(assert_whole(.Machine$integer.max, "size"))
  expect_silent(seed_table(1L, 1L, .Machine$integer.max))
})

test_that("seed-table product overflow fails before RNG setup or allocation", {
  sim <- wave11b_sim_environment()
  sim$set.seed <- function(...) stop("unexpected RNG setup")
  sim$sample.int <- function(...) stop("unexpected sampling")
  seed_table <- sim$phase18_seed_table
  for (sizes in list(
    c(46341L, 46341L),
    c(50000L, 50000L),
    c(.Machine$integer.max, 2L),
    c(2L, .Machine$integer.max),
    c(.Machine$integer.max, .Machine$integer.max),
    c(50000, 50000)
  )) {
    expect_error(
      seed_table(sizes[1L], sizes[2L]),
      "n_cells.*n_rep.*integer.max"
    )
  }
  expect_error(
    sim$phase18_cell_registry(
      "demo", data.frame(x = 1:2), .Machine$integer.max
    ),
    "n_cells.*n_rep.*integer.max"
  )
})

test_that("seed tables are deterministic, ordered, unique and RNG-neutral", {
  sim <- wave11b_sim_environment()
  seed_table <- sim$phase18_seed_table
  wave11b_with_rng_state({
    set.seed(1042L)
    before <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    first <- seed_table(3L, 4L, 123L)
    after <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_identical(after, before)
    expect_identical(first, seed_table(3, 4, 123))
    expect_identical(
      first,
      seed_table(c(cells = 3L), c(reps = 4), c(master = 123L))
    )
    expect_identical(seed_table(2L, 2L), seed_table(2L, 2L, 20260517L))
    expect_identical(names(first), c("cell_index", "replicate", "seed"))
    expect_identical(nrow(first), 12L)
    expect_identical(first$cell_index, rep(1:3, each = 4L))
    expect_identical(first$replicate, rep(1:4, times = 3L))
    expect_identical(anyDuplicated(first$seed), 0L)
    expect_true(all(first$seed > 0L))
    expect_true(all(first$seed <= .Machine$integer.max))
    expect_false(identical(first$seed, seed_table(3L, 4L, 124L)$seed))
    expect_identical(
      get(".Random.seed", envir = .GlobalEnv, inherits = FALSE),
      before
    )

    set.seed(123L)
    expected <- sample.int(.Machine$integer.max, 12L)
    expect_identical(first$seed, expected)
  })
})

test_that("seed tables restore absent RNG state on success and validation errors", {
  sim <- wave11b_sim_environment()
  wave11b_with_rng_state({
    wave11b_remove_seed()
    table <- sim$phase18_seed_table(2L, 3L, 101L)
    present <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_false(present)
    expect_identical(nrow(table), 6L)

    wave11b_remove_seed()
    error <- tryCatch(
      sim$phase18_seed_table(50000L, 50000L),
      error = identity
    )
    present <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_false(present)
    expect_s3_class(error, "error")
    expect_match(conditionMessage(error), "n_cells.*n_rep")
  })
})

test_that("seed tables restore RNG state when sampling fails", {
  sim <- wave11b_sim_environment()
  sim$sample.int <- function(...) stop("sampling failed", call. = FALSE)
  wave11b_with_rng_state({
    set.seed(402L)
    before <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    error <- tryCatch(sim$phase18_seed_table(2L, 2L), error = identity)
    after <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_identical(after, before)
    expect_match(conditionMessage(error), "sampling failed")

    wave11b_remove_seed()
    error <- tryCatch(sim$phase18_seed_table(2L, 2L), error = identity)
    present <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_false(present)
    expect_match(conditionMessage(error), "sampling failed")
  })
})

test_that("RNG cleanup does not remove a seed that was never created", {
  sim <- wave11b_sim_environment()
  sim$set.seed <- function(...) stop("seed setup failed", call. = FALSE)
  wave11b_with_rng_state({
    wave11b_remove_seed()
    warnings <- character()
    error <- withCallingHandlers(
      tryCatch(sim$phase18_seed_table(1L, 1L), error = identity),
      warning = function(w) {
        warnings <<- c(warnings, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
    present <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_false(present)
    expect_identical(warnings, character())
    expect_match(conditionMessage(error), "seed setup failed")
  })
})

test_that("cell registries reject malformed surfaces and condition frames", {
  sim <- wave11b_sim_environment()
  registry <- sim$phase18_cell_registry
  valid <- data.frame(x = 1:2)
  for (surface in list(
    NULL, character(), NA_character_, "", "  ", "\t", 1L,
    factor("demo"), c("demo", "other")
  )) {
    expect_error(registry(surface, valid, 1L), "surface")
  }
  for (conditions in list(
    NULL, list(x = 1L), matrix(1L), data.frame(),
    data.frame(x = integer()), data.frame(row.names = 1:2)
  )) {
    expect_error(registry("demo", conditions, 1L), "conditions")
  }
  for (bad_names in list(
    c("x", "x"), c("x", ""), c("x", "  "), c("x", NA_character_)
  )) {
    conditions <- data.frame(x = 1:2, y = 3:4)
    names(conditions) <- bad_names
    expect_error(
      registry("demo", conditions, 1L),
      "conditions.*column names"
    )
  }
  malformed <- structure(
    list(x = 1:2, y = 1L),
    class = "data.frame",
    row.names = 1:2
  )
  expect_error(registry("demo", malformed, 1L), "conditions.*rows")
  unnamed <- structure(list(1:2), class = "data.frame", row.names = 1:2)
  expect_error(registry("demo", unnamed, 1L), "conditions.*column names")
})

test_that("cell registries reject generated column collisions explicitly", {
  sim <- wave11b_sim_environment()
  registry <- sim$phase18_cell_registry
  for (reserved in c("cell_id", "surface", "cell_index", "replicate", "seed")) {
    conditions <- data.frame(x = 1:2)
    conditions[[reserved]] <- 3:4
    expect_error(
      registry("demo", conditions, 2L),
      paste0("conditions.*", reserved)
    )
  }
  collisions <- data.frame(cell_id = "unexpected", surface = "other")
  expect_error(registry("demo", collisions, 1L), "cell_id.*surface")
  expect_error(registry("demo", data.frame(x = 1), 0L), "n_rep")
  expect_error(
    registry("demo", data.frame(x = 1), 1L, NA_integer_),
    "master_seed"
  )
})

test_that("cell registries preserve condition metadata and seed mappings", {
  sim <- wave11b_sim_environment()
  conditions <- data.frame(
    size = c(10L, 20L, 30L),
    family = factor(c("a", "b", "a")),
    check.names = FALSE
  )
  conditions[["non syntactic"]] <- c(0.1, NA_real_, 0.3)
  original <- conditions
  wave11b_with_rng_state({
    set.seed(881L)
    before <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    registry <- sim$phase18_cell_registry("demo", conditions, 2L, 77L)
    after <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_identical(after, before)
    expect_identical(conditions, original)
    expect_identical(names(registry), c("cells", "seeds", "n_rep", "master_seed"))
    expect_identical(registry$n_rep, 2L)
    expect_identical(registry$master_seed, 77L)
    expect_identical(
      names(registry$cells),
      c("cell_id", "surface", names(conditions))
    )
    expect_identical(registry$cells$cell_id, sprintf("demo_%03d", 1:3))
    expect_identical(registry$cells$surface, rep("demo", 3L))
    expect_identical(registry$cells[names(conditions)], conditions)
    expect_identical(
      names(registry$seeds),
      c("cell_id", "cell_index", "replicate", "seed")
    )
    expected <- sim$phase18_seed_table(3L, 2L, 77L)
    expect_identical(registry$seeds[names(expected)], expected)
    expect_identical(
      registry$seeds$cell_id,
      registry$cells$cell_id[registry$seeds$cell_index]
    )
    expect_identical(
      registry,
      sim$phase18_cell_registry("demo", conditions, 2L, 77L)
    )
    single <- sim$phase18_cell_registry("one", data.frame(x = 1L), 1L)
    expect_identical(single$cells$cell_id, "one_001")
    expect_identical(single$seeds$cell_id, "one_001")
    expect_identical(single$master_seed, 20260517L)
    expect_identical(nrow(single$seeds), 1L)
  })
})
