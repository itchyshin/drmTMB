wave17b_script <- function(filename) {
  candidates <- c(
    testthat::test_path("..", "..", "inst", "sim", "run", filename),
    system.file("sim", "run", filename, package = "drmTMB")
  )
  candidates <- candidates[nzchar(candidates) & file.exists(candidates)]
  if (!length(candidates)) {
    stop("Cannot locate simulation script: ", filename, call. = FALSE)
  }
  normalizePath(candidates[[1L]], winslash = "/", mustWork = TRUE)
}

wave17b_env <- function() {
  env <- new.env(parent = baseenv())
  for (filename in c(
    "sim_phase18_structured_dependence_wrapper_readiness.R",
    "sim_write_correlation_block_status.R",
    "sim_write_structured_re_ademp_scaffold.R"
  )) {
    sys.source(wave17b_script(filename), envir = env)
  }

  env$phase18_read_structured_workflow_registry <- function() {
    data.frame(id = 1L)
  }
  env$phase18_structured_dependence_workflow_plan <- function(registry) registry
  env$phase18_assert_simple_grid_output_dir <- function(output_dir) {
    invisible(output_dir)
  }
  env$phase18_prepare_simple_grid_dirs <- function(output_dir) {
    table_dir <- file.path(output_dir, "tables")
    result_dir <- file.path(output_dir, "results")
    for (path in c(table_dir, result_dir)) {
      if (!dir.exists(path)) {
        dir.create(path, recursive = TRUE, showWarnings = FALSE)
      }
    }
    list(output_dir = output_dir, table_dir = table_dir, result_dir = result_dir)
  }
  # Deliberately do not enforce collisions here: the writers must preflight all files.
  env$phase18_assert_simple_grid_overwrite <- function(paths, overwrite, label) {
    invisible(paths)
  }
  env$phase18_grid_artifact_manifest <- function(surface, paths) {
    data.frame(
      surface = rep(surface, length(paths)),
      artifact = names(paths),
      path = unlist(paths, use.names = FALSE),
      exists = file.exists(unlist(paths, use.names = FALSE)),
      stringsAsFactors = FALSE
    )
  }
  env$phase18_correlation_block_workflow_plan <- function(registry) {
    data.frame(
      lane_id = c("first", "second", "third"),
      actions_task = c("task_a", NA_character_, "task_b"),
      stringsAsFactors = FALSE
    )
  }
  env$phase18_correlation_block_wrapper_target_plan <- function(registry) {
    data.frame(lane_id = character(), target = character())
  }
  env$phase18_structured_workflow_registry_summary <- function(registry, by) {
    stopifnot(identical(by, c("workflow_lane", "admission_status")))
    data.frame(
      workflow_lane = c("other", "correlation_blocks", NA_character_,
                        "correlation_blocks"),
      admission_status = c("other", "ready", "missing", "pending"),
      n = c(1L, 2L, 3L, 4L),
      stringsAsFactors = FALSE
    )
  }
  env$phase18_structured_re_ademp_registry <- function(
    conditions, n_rep, master_seed, ...
  ) {
    list(
      cells = data.frame(cell_id = "cell_1", stringsAsFactors = FALSE),
      seeds = data.frame(cell_id = "cell_1", seed = master_seed),
      conditions = conditions,
      n_rep = n_rep,
      master_seed = master_seed,
      extra = list(...)
    )
  }
  env$phase18_structured_re_ademp_mcse_policy <- function(
    level, target_mcse, planned_n_rep
  ) {
    data.frame(
      level = level,
      target_mcse = target_mcse,
      planned_n_rep = planned_n_rep
    )
  }
  env$phase18_structured_re_ademp_accounting_template <- function() {
    data.frame(cell_id = character(), replicate = integer())
  }
  env$phase18_structured_re_q4_interval_diagnostic_plan <- function(
    level, target_mcse, planned_n_rep
  ) {
    data.frame(
      dimension = "q4",
      level = level,
      target_mcse = target_mcse,
      planned_n_rep = planned_n_rep
    )
  }
  env$phase18_structured_re_ademp_pilot_summary <- function(registry) {
    list(
      replicates = data.frame(cell_id = "cell_1", covered = NA),
      denominators = data.frame(cell_id = "cell_1", n = 0L)
    )
  }
  env$phase18_structured_re_ademp_calibration_gate <- function(
    replicates, policy
  ) {
    data.frame(n = nrow(replicates), level = policy$level)
  }
  env
}

wave17b_ids <- function() {
  paste0("gaussian_", c("phylo", "spatial", "animal", "relmat"),
         "_mu_one_slope")
}

wave17b_plan <- function() {
  data.frame(
    lane_id = wave17b_ids(),
    family_group = "gaussian",
    family_route = "gaussian",
    dpar = "mu",
    dependence = c("phylo", "spatial", "animal", "relmat"),
    block_q = "q2",
    admission_status = "ready",
    dispatch_status = "needs_wrapper_target",
    actions_task = NA_character_,
    workflow_helper = "structured_dependence_wrapper",
    audit_focus = "audit",
    next_autonomous_action = "next",
    supervision_boundary = "boundary",
    stringsAsFactors = FALSE
  )
}

wave17b_correlation_names <- function() {
  c(
    correlation_block_plan_csv = "correlation-block-plan.csv",
    correlation_block_dispatch_csv = "correlation-block-dispatch.csv",
    correlation_block_wrapper_targets_csv = "correlation-block-wrapper-targets.csv",
    correlation_block_registry_summary_csv = "correlation-block-registry-summary.csv"
  )
}

wave17b_scaffold_names <- function() {
  c(
    cells_csv = "structured-re-ademp-cells.csv",
    seeds_csv = "structured-re-ademp-seeds.csv",
    mcse_policy_csv = "structured-re-ademp-mcse-policy.csv",
    accounting_template_csv = "structured-re-ademp-accounting-template.csv",
    q4_interval_diagnostic_plan_csv = "structured-re-q4-interval-diagnostic-plan.csv",
    pilot_replicates_csv = "structured-re-ademp-pilot-replicates.csv",
    pilot_denominators_csv = "structured-re-ademp-pilot-denominators.csv",
    calibration_gate_csv = "structured-re-ademp-calibration-gate.csv"
  )
}

wave17b_invalid_paths <- function() {
  list(
    NULL, character(), NA_character_, "", "  ", "\t\n", c("a", "b"),
    1L, TRUE, factor("directory"), list("directory"), matrix("directory")
  )
}

wave17b_invalid_scalars <- function() {
  list(
    NULL, numeric(), NA_real_, NA_integer_, NaN, Inf, -Inf,
    c(1, 2), "1", TRUE, factor("1"), list(1), matrix(1), 1 + 1i
  )
}

testthat::test_that("wave17b readiness validates registry and workflow plan schemas", {
  env <- wave17b_env()
  ready <- env$phase18_structured_dependence_wrapper_target_readiness
  plan <- wave17b_plan()
  env$phase18_structured_dependence_workflow_plan <- function(registry) {
    stop("plan must not run")
  }
  for (bad in list(NULL, list(), 1L, "registry", matrix(1), NA)) {
    testthat::expect_error(ready(bad), "registry.*data.frame")
  }
  for (bad in list(NULL, list(), 1L, matrix(1))) {
    env$phase18_structured_dependence_workflow_plan <- function(registry) bad
    testthat::expect_error(ready(plan), "plan.*data.frame")
  }
  env$phase18_structured_dependence_workflow_plan <- function(registry) registry
  for (column in names(plan)) {
    incomplete <- plan
    incomplete[[column]] <- NULL
    testthat::expect_error(ready(incomplete), column)
  }
  testthat::expect_error(ready(data.frame()), "missing required columns")
  duplicate <- plan
  duplicate$extra <- duplicate$lane_id
  names(duplicate)[ncol(duplicate)] <- "lane_id"
  testthat::expect_error(ready(duplicate), "duplicate.*lane_id")
  for (column in c("dispatch_status", "workflow_helper")) {
    malformed <- plan
    malformed[[column]] <- seq_len(nrow(plan))
    testthat::expect_error(ready(malformed), column)
    malformed[[column]] <- I(matrix("bad", nrow = nrow(plan)))
    testthat::expect_error(ready(malformed), column)
  }
})

testthat::test_that("wave17b readiness keeps its empty and non-empty schema aligned", {
  env <- wave17b_env()
  ready <- env$phase18_structured_dependence_wrapper_target_readiness
  empty <- env$phase18_empty_structured_dependence_wrapper_target_readiness()
  plan <- wave17b_plan()
  expected <- c(
    "lane_id", "family_group", "family_route", "dpar", "dependence",
    "block_q", "admission_status", "dispatch_status", "target_status",
    "actions_task", "workflow_helper", "required_artifact", "source_evidence",
    "dispatch_mode", "audit_focus", "next_autonomous_action",
    "supervision_boundary"
  )
  testthat::expect_identical(names(empty), expected)
  testthat::expect_identical(nrow(empty), 0L)
  testthat::expect_true(all(vapply(empty, is.character, logical(1))))
  testthat::expect_identical(ready(plan[FALSE, , drop = FALSE]), empty)
  no_targets <- plan
  no_targets$dispatch_status <- "wired"
  testthat::expect_identical(ready(no_targets), empty)
  no_targets <- plan
  no_targets$workflow_helper <- NA_character_
  testthat::expect_identical(ready(no_targets), empty)
  no_targets$workflow_helper <- NA
  testthat::expect_identical(ready(no_targets), empty)
  plan$extra <- 1:4
  plan$target_status <- "stale"
  row.names(plan) <- paste0("old_", 1:4)
  result <- ready(plan)
  testthat::expect_identical(names(result), expected)
  testthat::expect_identical(names(result), names(empty))
  testthat::expect_identical(nrow(result), 4L)
  testthat::expect_identical(row.names(result), as.character(1:4))
  testthat::expect_identical(result$lane_id, wave17b_ids())
  testthat::expect_identical(result$target_status, rep("grid_writer_available", 4))
  testthat::expect_identical(result$dispatch_mode, rep("wrapper_target_not_actions", 4))
  testthat::expect_true(all(is.na(result$actions_task)))
  testthat::expect_false("extra" %in% names(result))
  testthat::expect_identical(
    result$required_artifact,
    paste0("phase18_write_", plan$dependence, "_mu_slope_grid_outputs()")
  )
  for (i in seq_len(4L)) {
    testthat::expect_match(result$source_evidence[[i]], "tests/testthat/")
    testthat::expect_match(
      result$source_evidence[[i]],
      paste0("sim_write_", plan$dependence[[i]], "_mu_slope_grid.R"),
      fixed = TRUE
    )
  }
  mixed <- plan
  mixed$dispatch_status[1L] <- NA_character_
  mixed$workflow_helper[2L] <- NA_character_
  mixed$dispatch_status[3L] <- "wired"
  mixed$lane_id[1:3] <- NA_character_
  testthat::expect_identical(ready(mixed)$lane_id, wave17b_ids()[4L])
  mixed$dispatch_status <- factor(mixed$dispatch_status)
  mixed$workflow_helper <- factor(mixed$workflow_helper)
  testthat::expect_identical(ready(mixed)$lane_id, wave17b_ids()[4L])
  duplicate <- plan
  duplicate$lane_id[2L] <- duplicate$lane_id[1L]
  testthat::expect_error(ready(duplicate), "duplicate.*gaussian_phylo")
  bad <- plan
  bad$lane_id <- factor(bad$lane_id)
  testthat::expect_error(ready(bad), "lane_id.*character")
  bad <- plan
  bad$lane_id[1L] <- NA_character_
  testthat::expect_error(ready(bad), "lane_id.*NA")
  bad$lane_id[1L] <- "new_lane"
  testthat::expect_error(ready(bad), "unknown target rows.*new_lane")
})

testthat::test_that("wave17b wrapper lookup helpers reject malformed and unknown lane IDs", {
  env <- wave17b_env()
  ids <- wave17b_ids()
  helpers <- list(
    env$phase18_structured_dependence_wrapper_target_status,
    env$phase18_structured_dependence_wrapper_required_artifact,
    env$phase18_structured_dependence_wrapper_source_evidence
  )
  for (helper in helpers) {
    testthat::expect_identical(helper(character()), character())
    testthat::expect_length(helper(ids), 4L)
    testthat::expect_identical(helper(rev(ids)), rev(helper(ids)))
    testthat::expect_false(anyNA(helper(ids)))
    for (bad in list(NULL, 1L, TRUE, factor(ids), list(ids), matrix(ids))) {
      testthat::expect_error(helper(bad), "lane_id.*character")
    }
    for (bad in list(NA_character_, c(ids[1L], NA_character_))) {
      testthat::expect_error(helper(bad), "lane_id.*NA")
    }
    for (bad in c("", " ", "\t", "\n")) {
      testthat::expect_error(helper(c(ids[1L], bad)), "lane_id.*empty")
    }
    testthat::expect_error(helper(rep(ids[1L], 2L)), "duplicate.*gaussian_phylo")
    testthat::expect_error(helper("missing_lane"), "unknown target rows.*missing_lane")
    testthat::expect_error(
      helper(c("unknown_a", ids[2L], "unknown_b")),
      "unknown_a, unknown_b"
    )
  }
  check <- env$phase18_assert_known_structured_dependence_wrapper_targets
  testthat::expect_identical(check(character(), character()), character())
  testthat::expect_identical(check("ok", ids[1L]), "ok")
  testthat::expect_false(withVisible(check("ok", ids[1L]))$visible)
  testthat::expect_error(check("ok", NA_character_), "lane_id.*NA")
  testthat::expect_error(check("ok", NA), "lane_id.*character")
  testthat::expect_error(check("ok", 1L), "lane_id.*character")
  testthat::expect_error(check("ok", "  "), "lane_id.*empty")
  testthat::expect_error(check("ok", "unknown"), "unknown target rows.*unknown")
  testthat::expect_error(check(NA_character_, ids[1L]), "unknown target rows.*phylo")
  testthat::expect_error(check(" ", ids[1L]), "unknown target rows.*phylo")
  for (bad in list(Inf, -Inf, NaN, complex(real = Inf), factor(" "))) {
    testthat::expect_error(check(bad, ids[1L]), "unknown target rows.*phylo")
  }
  testthat::expect_identical(check(1L, ids[1L]), 1L)
  testthat::expect_error(check("ok", ids), "same length")
  testthat::expect_error(check(matrix("ok"), ids[1L]), "values")
  testthat::expect_error(check(list("ok"), ids[1L]), "values")
  testthat::expect_error(check(c("a", "b"), rep(ids[1L], 2)), "duplicate")
})

testthat::test_that("wave17b writers reject invalid paths and flags before directory creation", {
  env <- wave17b_env()
  correlation <- env$phase18_write_correlation_block_status_outputs
  scaffold <- env$phase18_write_structured_re_ademp_scaffold
  paths <- env$phase18_structured_re_ademp_scaffold_paths
  root <- tempfile("wave17b-invalid-")
  withr::defer(unlink(root, recursive = TRUE))
  testthat::expect_error(correlation(), "output_dir")
  testthat::expect_error(scaffold(), "output_dir")
  testthat::expect_error(paths(), "table_dir")
  for (bad in wave17b_invalid_paths()) {
    testthat::expect_error(correlation(bad), "output_dir")
    testthat::expect_error(scaffold(bad), "output_dir")
    testthat::expect_error(paths(bad), "table_dir")
  }
  for (bad in list(NULL, logical(), NA, NA_integer_, 0, 1L, "TRUE",
                   c(TRUE, FALSE), list(TRUE), matrix(TRUE), factor("TRUE"))) {
    testthat::expect_error(correlation(root, overwrite = bad), "overwrite")
    testthat::expect_error(scaffold(root, overwrite = bad), "overwrite")
  }
  for (bad in list(NULL, list(), matrix(1), "registry", TRUE, NA, 1L)) {
    testthat::expect_error(correlation(root, registry = bad), "registry.*data.frame")
  }
  testthat::expect_false(file.exists(root))
  writeLines("existing regular file", root)
  testthat::expect_error(correlation(root), "output_dir")
  testthat::expect_error(scaffold(root), "output_dir")
  testthat::expect_error(paths(root), "table_dir")
  testthat::expect_identical(readLines(root), "existing regular file")
})

testthat::test_that("wave17b scaffold validates every numerical argument and conditions", {
  env <- wave17b_env()
  write <- env$phase18_write_structured_re_ademp_scaffold
  root <- tempfile("wave17b-numeric-")
  withr::defer(unlink(root, recursive = TRUE))
  for (argument in c("n_rep", "master_seed", "level", "target_mcse")) {
    for (bad in wave17b_invalid_scalars()) {
      args <- list(output_dir = root)
      args[argument] <- list(bad)
      testthat::expect_error(do.call(write, args), argument)
    }
  }
  for (bad in c(0, -1, -0.5, 0.5, 1.25, .Machine$integer.max + 1)) {
    testthat::expect_error(write(root, n_rep = bad), "n_rep")
  }
  for (bad in c(-1.5, 0.5, 1.25, .Machine$integer.max + 1,
                -.Machine$integer.max - 1)) {
    testthat::expect_error(write(root, master_seed = bad), "master_seed")
  }
  for (bad in c(-2, -0.001, 0, 1, 1.001, 2)) {
    testthat::expect_error(write(root, level = bad), "level.*between 0 and 1")
  }
  for (bad in c(-10, -0.1, 0)) {
    testthat::expect_error(write(root, target_mcse = bad), "target_mcse")
  }
  for (bad in list(
    list(), 1L, TRUE, "conditions", matrix(1), data.frame(),
    data.frame(x = integer()), data.frame(row.names = "one")
  )) {
    testthat::expect_error(write(root, conditions = bad), "conditions.*data.frame")
  }
  for (bad_name in c("x", "", "  ", NA_character_)) {
    conditions <- data.frame(x = 1L, y = 2L)
    names(conditions)[2L] <- bad_name
    testthat::expect_error(
      write(root, conditions = conditions), "conditions.*column names"
    )
  }
  testthat::expect_false(file.exists(root))
})

testthat::test_that("wave17b correlation output and manifest preserve their public schemas", {
  env <- wave17b_env()
  root <- tempfile("wave17b-correlation-")
  withr::defer(unlink(root, recursive = TRUE))
  write <- env$phase18_write_correlation_block_status_outputs
  expected <- wave17b_correlation_names()
  testthat::expect_silent(out <- write(root))
  testthat::expect_identical(names(out), c(
    "surface", "output_dir", "table_dir", "paths", "artifact_manifest",
    "plan", "dispatch", "wrapper_targets", "registry_summary"
  ))
  testthat::expect_identical(out$surface, "phase18_correlation_block_status")
  testthat::expect_identical(out$output_dir, root)
  testthat::expect_identical(out$table_dir, file.path(root, "tables"))
  testthat::expect_identical(names(out$paths), names(expected))
  files <- unlist(out$paths, use.names = FALSE)
  testthat::expect_identical(basename(files), unname(expected))
  testthat::expect_true(all(file.exists(files)))
  testthat::expect_false(any(dir.exists(files)))
  testthat::expect_true(all(file.info(files)$size > 0))
  testthat::expect_identical(out$artifact_manifest$artifact, names(expected))
  testthat::expect_identical(out$artifact_manifest$path, files)
  testthat::expect_true(all(out$artifact_manifest$exists))
  testthat::expect_identical(out$dispatch$lane_id, c("first", "third"))
  testthat::expect_identical(nrow(out$wrapper_targets), 0L)
  testthat::expect_identical(out$registry_summary$n, c(2L, 4L))
  testthat::expect_identical(row.names(out$registry_summary), c("1", "2"))
  tables <- list(out$plan, out$dispatch, out$wrapper_targets, out$registry_summary)
  for (i in seq_along(files)) {
    csv <- utils::read.csv(
      files[[i]], stringsAsFactors = FALSE, check.names = FALSE,
      colClasses = "character"
    )
    testthat::expect_identical(names(csv), names(tables[[i]]))
    testthat::expect_identical(nrow(csv), nrow(tables[[i]]))
    testthat::expect_identical(
      lapply(csv, as.character), lapply(tables[[i]], as.character)
    )
  }
  testthat::expect_error(write(root), "already exists")
  testthat::expect_silent(rewritten <- write(root, overwrite = TRUE))
  testthat::expect_identical(rewritten$paths, out$paths)
  testthat::expect_silent(write(root, overwrite = c(named = TRUE)))
})

testthat::test_that("wave17b correlation path validation catches malformed and missing artifacts", {
  env <- wave17b_env()
  check <- env$phase18_assert_correlation_block_status_paths
  root <- tempfile("wave17b-schema-")
  withr::defer(unlink(root, recursive = TRUE))
  expected <- wave17b_correlation_names()
  paths <- lapply(expected, function(x) file.path(root, x))
  testthat::expect_identical(check(paths, root), paths)
  testthat::expect_error(check(paths, root, TRUE), "Missing.*correlation-block-plan")
  testthat::expect_error(check(paths, NA_character_), "table_dir")
  testthat::expect_error(check(paths, root, NA), "must_exist")
  testthat::expect_error(check(paths, root, 1L), "must_exist")
  testthat::expect_error(check(unname(paths), root), "schema")
  testthat::expect_error(check(rev(paths), root), "schema")
  testthat::expect_error(check(paths[-4L], root), "schema")
  testthat::expect_error(check(unlist(paths), root), "schema")
  testthat::expect_error(check(as.data.frame(paths), root), "schema")
  for (bad in list(NULL, NA_character_, "", " ", 1L, matrix("x"), c("a", "b"))) {
    broken <- paths
    broken[1L] <- list(bad)
    testthat::expect_error(check(broken, root), "schema")
  }
  broken <- paths
  broken[[4L]] <- broken[[1L]]
  testthat::expect_error(check(broken, root), "schema")
  broken[[4L]] <- file.path(root, "unexpected.csv")
  testthat::expect_error(check(broken, root), "schema")
  dir.create(root)
  invisible(file.create(unlist(paths, use.names = FALSE)))
  testthat::expect_identical(check(paths, root, TRUE), paths)
  unlink(paths[[4L]])
  dir.create(paths[[4L]])
  testthat::expect_error(check(paths, root, TRUE), "registry-summary")
})

testthat::test_that("wave17b scaffold preserves filenames, arguments, tables and manifest", {
  env <- wave17b_env()
  root <- tempfile("wave17b-scaffold-")
  withr::defer(unlink(root, recursive = TRUE))
  expected <- wave17b_scaffold_names()
  table_dir <- file.path(root, "tables")
  paths <- env$phase18_structured_re_ademp_scaffold_paths(table_dir)
  testthat::expect_false(dir.exists(root))
  testthat::expect_identical(names(paths), names(expected))
  testthat::expect_identical(
    unlist(paths, use.names = FALSE),
    unname(file.path(table_dir, expected))
  )
  testthat::expect_identical(anyDuplicated(unlist(paths)), 0L)
  write <- env$phase18_write_structured_re_ademp_scaffold
  testthat::expect_silent(default <- write(root))
  testthat::expect_identical(default$registry$n_rep, 500L)
  testthat::expect_identical(default$registry$master_seed, 20260622L)
  testthat::expect_null(default$registry$conditions)
  testthat::expect_identical(default$mcse_policy$level, 0.95)
  testthat::expect_identical(default$mcse_policy$target_mcse, 0.01)
  testthat::expect_error(write(root), "already exists")
  conditions <- data.frame(dimension = c("q1", "q4"))
  testthat::expect_silent(out <- write(
    root, conditions = conditions, n_rep = 1, master_seed = -7,
    level = 0.8, target_mcse = 0.025, overwrite = TRUE,
    dimensions = c("q1", "q4")
  ))
  testthat::expect_identical(names(out), c(
    "surface", "output_dir", "result_dir", "table_dir", "paths", "registry",
    "mcse_policy", "accounting_template", "q4_interval_diagnostic_plan",
    "pilot_replicates", "pilot_denominators", "calibration_gate",
    "artifact_manifest"
  ))
  testthat::expect_identical(out$surface, "structured_re_ademp_scaffold")
  testthat::expect_identical(out$output_dir, root)
  testthat::expect_identical(out$result_dir, file.path(root, "results"))
  testthat::expect_identical(out$table_dir, table_dir)
  testthat::expect_identical(out$paths, paths)
  testthat::expect_identical(out$registry$conditions, conditions)
  testthat::expect_identical(out$registry$n_rep, 1)
  testthat::expect_identical(out$registry$master_seed, -7)
  testthat::expect_identical(out$registry$extra$dimensions, c("q1", "q4"))
  testthat::expect_identical(out$mcse_policy$planned_n_rep, 1)
  testthat::expect_identical(out$mcse_policy$level, 0.8)
  testthat::expect_identical(out$mcse_policy$target_mcse, 0.025)
  testthat::expect_identical(out$q4_interval_diagnostic_plan$planned_n_rep, 1)
  testthat::expect_identical(out$q4_interval_diagnostic_plan$level, 0.8)
  testthat::expect_identical(out$calibration_gate$level, 0.8)
  testthat::expect_identical(out$artifact_manifest$artifact, names(expected))
  testthat::expect_true(all(out$artifact_manifest$exists))
  tables <- list(
    out$registry$cells, out$registry$seeds, out$mcse_policy,
    out$accounting_template, out$q4_interval_diagnostic_plan,
    out$pilot_replicates, out$pilot_denominators, out$calibration_gate
  )
  for (i in seq_along(paths)) {
    testthat::expect_true(file.exists(paths[[i]]))
    csv <- utils::read.csv(
      paths[[i]], stringsAsFactors = FALSE, check.names = FALSE,
      colClasses = "character"
    )
    testthat::expect_identical(names(csv), names(tables[[i]]))
    testthat::expect_identical(nrow(csv), nrow(tables[[i]]))
    testthat::expect_identical(
      lapply(csv, as.character), lapply(tables[[i]], as.character)
    )
  }
  testthat::expect_silent(write(root, n_rep = 2L, master_seed = 0L,
                                overwrite = c(named = TRUE)))
})

testthat::test_that("wave17b every isolated collision is detected before any other file is written", {
  env <- wave17b_env()
  root <- tempfile("wave17b-collisions-")
  withr::defer(unlink(root, recursive = TRUE))
  writers <- list(
    correlation = env$phase18_write_correlation_block_status_outputs,
    scaffold = env$phase18_write_structured_re_ademp_scaffold
  )
  filenames <- list(
    correlation = wave17b_correlation_names(),
    scaffold = wave17b_scaffold_names()
  )
  for (kind in names(writers)) {
    write <- writers[[kind]]
    expected <- filenames[[kind]]
    for (i in seq_along(expected)) {
      output_dir <- file.path(root, kind, as.character(i))
      table_dir <- file.path(output_dir, "tables")
      dir.create(table_dir, recursive = TRUE)
      collision <- file.path(table_dir, expected[[i]])
      writeLines("preserve this content", collision)
      testthat::expect_error(write(output_dir), "already exists")
      testthat::expect_identical(list.files(table_dir), expected[[i]])
      testthat::expect_identical(readLines(collision), "preserve this content")
    }
    output_dir <- file.path(root, kind, "multiple")
    table_dir <- file.path(output_dir, "tables")
    dir.create(table_dir, recursive = TRUE)
    collision_names <- unname(expected[c(2L, length(expected))])
    for (filename in collision_names) {
      writeLines("unchanged", file.path(table_dir, filename))
    }
    testthat::expect_error(write(output_dir), "already exists")
    testthat::expect_identical(sort(list.files(table_dir)), sort(collision_names))
    for (filename in collision_names) {
      testthat::expect_identical(readLines(file.path(table_dir, filename)), "unchanged")
    }
    testthat::expect_silent(out <- write(output_dir, overwrite = TRUE))
    testthat::expect_true(all(file.exists(unlist(out$paths, use.names = FALSE))))
    testthat::expect_identical(sort(list.files(table_dir)), sort(unname(expected)))
    output_dir <- file.path(root, kind, "directory-collision")
    table_dir <- file.path(output_dir, "tables")
    last <- expected[[length(expected)]]
    dir.create(file.path(table_dir, last), recursive = TRUE)
    testthat::expect_error(write(output_dir), "already exists")
    testthat::expect_error(write(output_dir, overwrite = TRUE), "directory")
    testthat::expect_identical(list.files(table_dir), last)
  }
})

testthat::test_that("wave17b invalid upstream tables and directory preparation fail before CSV writes", {
  env <- wave17b_env()
  root <- tempfile("wave17b-upstream-")
  withr::defer(unlink(root, recursive = TRUE))
  correlation <- env$phase18_write_correlation_block_status_outputs
  scaffold <- env$phase18_write_structured_re_ademp_scaffold
  prepare <- env$phase18_prepare_simple_grid_dirs
  env$phase18_prepare_simple_grid_dirs <- function(output_dir) NULL
  testthat::expect_error(correlation(root), "table_dir")
  testthat::expect_error(scaffold(root), "table_dir")
  env$phase18_prepare_simple_grid_dirs <- function(output_dir) {
    list(table_dir = file.path(output_dir, "missing"))
  }
  testthat::expect_error(correlation(root), "table_dir")
  testthat::expect_error(scaffold(root), "table_dir")
  for (bad_dirs in list(
    list(),
    list(table_directory = tempdir()),
    list(table_dir = tempdir(), table_dir = tempdir()),
    data.frame(table_dir = tempdir(), stringsAsFactors = FALSE)
  )) {
    env$phase18_prepare_simple_grid_dirs <- function(output_dir) bad_dirs
    testthat::expect_error(correlation(root), "table_dir")
    testthat::expect_error(scaffold(root), "table_dir")
  }
  env$phase18_prepare_simple_grid_dirs <- prepare
  plan <- env$phase18_correlation_block_workflow_plan
  env$phase18_correlation_block_workflow_plan <- function(registry) data.frame(x = 1L)
  testthat::expect_error(correlation(root), "actions_task")
  env$phase18_correlation_block_workflow_plan <- function(registry) list()
  testthat::expect_error(correlation(root), "workflow plan")
  env$phase18_correlation_block_workflow_plan <- plan
  targets <- env$phase18_correlation_block_wrapper_target_plan
  env$phase18_correlation_block_wrapper_target_plan <- function(registry) NULL
  testthat::expect_error(correlation(root), "wrapper target plan")
  env$phase18_correlation_block_wrapper_target_plan <- targets
  env$phase18_structured_workflow_registry_summary <- function(registry, by) {
    data.frame(other = 1L)
  }
  testthat::expect_error(correlation(root), "workflow_lane")
  testthat::expect_length(list.files(file.path(root, "tables")), 0L)
  env$phase18_structured_re_ademp_calibration_gate <- function(replicates, policy) {
    NULL
  }
  testthat::expect_error(scaffold(root), "calibration_gate_csv")
  testthat::expect_length(list.files(file.path(root, "tables")), 0L)
  env$phase18_structured_re_ademp_calibration_gate <- function(replicates, policy) {
    stop("synthetic calibration failure", call. = FALSE)
  }
  testthat::expect_error(scaffold(root), "synthetic calibration failure")
  testthat::expect_length(list.files(file.path(root, "tables")), 0L)
})

testthat::test_that("wave17b malformed late CSV tables cannot modify earlier outputs", {
  env <- wave17b_env()
  root <- tempfile("wave17b-late-table-")
  withr::defer(unlink(root, recursive = TRUE))
  table_dir <- file.path(root, "tables")
  dir.create(table_dir, recursive = TRUE)
  correlation <- env$phase18_write_correlation_block_status_outputs
  scaffold <- env$phase18_write_structured_re_ademp_scaffold
  first <- file.path(table_dir, c(
    wave17b_correlation_names()[[1L]], wave17b_scaffold_names()[[1L]]
  ))
  for (path in first) writeLines("original", path)
  for (kind in c("duplicate", "list", "matrix")) {
    malformed <- data.frame(
      workflow_lane = "correlation_blocks", n = 1L,
      stringsAsFactors = FALSE
    )
    if (kind == "duplicate") {
      malformed$extra <- 2L
      names(malformed)[3L] <- "n"
    } else if (kind == "list") {
      malformed[["bad"]] <- list(list(x = 1L))
    } else {
      malformed[["bad"]] <- I(matrix(1:2, nrow = 1L))
    }
    env$phase18_structured_workflow_registry_summary <- function(registry, by) {
      malformed
    }
    env$phase18_structured_re_ademp_calibration_gate <- function(replicates, policy) {
      malformed
    }
    testthat::expect_error(
      correlation(root, overwrite = TRUE), "registry summary"
    )
    testthat::expect_error(
      scaffold(root, overwrite = TRUE), "calibration_gate_csv"
    )
    testthat::expect_identical(sort(list.files(table_dir)), sort(basename(first)))
    for (path in first) testthat::expect_identical(readLines(path), "original")
  }
})

testthat::test_that("wave17b scaffold rejects partially matched upstream fields", {
  env <- wave17b_env()
  root <- tempfile("wave17b-fields-")
  withr::defer(unlink(root, recursive = TRUE))
  write <- env$phase18_write_structured_re_ademp_scaffold
  env$phase18_structured_re_ademp_pilot_summary <- function(registry) {
    list(replicates_extra = data.frame(x = 1L), denominators = data.frame(n = 1L))
  }
  testthat::expect_error(write(root), "replicates.*denominators")
  testthat::expect_length(list.files(file.path(root, "tables")), 0L)
})

testthat::test_that("wave17b writers do not follow dangling CSV symlinks", {
  env <- wave17b_env()
  root <- tempfile("wave17b-symlink-")
  withr::defer(unlink(root, recursive = TRUE))
  writers <- list(
    env$phase18_write_correlation_block_status_outputs,
    env$phase18_write_structured_re_ademp_scaffold
  )
  filenames <- list(wave17b_correlation_names(), wave17b_scaffold_names())
  for (i in seq_along(writers)) {
    output_dir <- file.path(root, as.character(i))
    table_dir <- file.path(output_dir, "tables")
    dir.create(table_dir, recursive = TRUE)
    last <- filenames[[i]][[length(filenames[[i]])]]
    link <- file.path(table_dir, last)
    victim <- file.path(output_dir, "outside.csv")
    created <- suppressWarnings(file.symlink(victim, link))
    if (!isTRUE(created)) next
    destination <- Sys.readlink(link)
    if (is.na(destination) || !nzchar(destination)) next
    write <- writers[[i]]
    testthat::expect_error(write(output_dir), "already exists")
    testthat::expect_error(write(output_dir, overwrite = TRUE), "symbolic link")
    testthat::expect_false(file.exists(victim))
    testthat::expect_identical(Sys.readlink(link), destination)
    testthat::expect_identical(list.files(table_dir), last)
  }
})
