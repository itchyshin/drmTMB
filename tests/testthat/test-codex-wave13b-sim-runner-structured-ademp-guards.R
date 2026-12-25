# Source the installed simulation scripts in an isolated environment, not the package namespace.
w13b <- new.env(parent = environment())
for (script in c('sim_registry.R', 'sim_utils.R', 'sim_runner.R', 'sim_structured_re_ademp.R')) {
  path <- testthat::test_path('..', '..', 'inst', 'sim', 'R', script)
  if (!file.exists(path)) path <- system.file('sim', 'R', script, package = 'drmTMB', mustWork = TRUE)
  sys.source(path, envir = w13b)
}

w13b_bad_int <- list(NULL, numeric(), NA_integer_, NaN, Inf, -Inf, 0, -1, 1.1,
                     .Machine$integer.max + 1, TRUE, '1', 1:2, matrix(1), list(1),
                     structure(1, class = 'custom'))
w13b_bad_text <- list(NULL, character(), NA_character_, '', '  ', 1L, TRUE,
                      factor('x'), matrix('x'), list('x'), c('x', 'y'), structure('x', class = 'custom'))
w13b_bad_flag <- list(NULL, logical(), NA, 0L, 1, 'TRUE', c(TRUE, FALSE), matrix(TRUE),
                      list(FALSE), structure(TRUE, class = 'custom'))

w13b_fixture <- function() {
  list(cells = data.frame(cell_id = c('a', 'b'), dimension = c('q1', 'q4'),
                          structured_type = c('phylo', 'animal'), stringsAsFactors = FALSE),
       seeds = data.frame(cell_id = c('a', 'a', 'b', 'b'), cell_index = c(1L, 1L, 2L, 2L),
                          replicate = c(1L, 2L, 1L, 2L), seed = 101:104, stringsAsFactors = FALSE))
}

w13b_funs <- function() {
  list(dgp_fun = function(cell, seed, cell_id, replicate) seed,
       fit_fun = function(data, cell) data + 1L,
       summarise_fun = function(fit, truth, cell_id, replicate, elapsed, warnings) {
         data.frame(cell_id = cell_id, replicate = replicate, value = fit, stringsAsFactors = FALSE)
       })
}

w13b_one <- function() {
  x <- w13b_fixture()
  c(list(cell = x$cells[1L, , drop = FALSE], seed_row = x$seeds[1L, , drop = FALSE]), w13b_funs())
}

w13b_result <- function() {
  list(cell_id = 'a', replicate = 1L, seed = 101L, status = 'ok', summary = data.frame(value = 1),
       warnings = character(), error = NULL, elapsed = 0, skipped = FALSE)
}

w13b_duplicate <- function(x) {
  names(x)[2L] <- names(x)[1L]
  x
}

w13b_pilot <- function() {
  data.frame(cell = 'q4_phylo_all_four', target = 'sd:mu:mu1:phylo(1 | p | species)',
             fit_ok = TRUE, converged = TRUE, pdHess = TRUE, lower = 0.1, upper = 0.9,
             conf_status = 'ok', stringsAsFactors = FALSE)
}

testthat::test_that('runner plans validate whole numbers, backends and nested execution', {
  s <- w13b
  testthat::expect_identical(s$phase18_runner_parallel_plan(2, 20),
                             list(backend = 'none', requested_cores = 20L, cores = 1L))
  testthat::expect_identical(s$phase18_runner_parallel_plan(1, .Machine$integer.max)$cores, 1L)
  for (bad in w13b_bad_int) {
    testthat::expect_error(s$phase18_runner_parallel_plan(bad), 'n_task')
    testthat::expect_error(s$phase18_runner_parallel_plan(1, bad), 'cores')
    testthat::expect_error(s$phase18_assert_no_nested_parallel(list(cores = bad), list(cores = 1L)), 'cores')
  }
  for (bad in c(w13b_bad_text, list('other'))) {
    testthat::expect_error(s$phase18_runner_parallel_plan(1, backend = bad), 'backend')
  }
  if (.Platform$OS.type == 'windows') {
    testthat::expect_error(s$phase18_runner_parallel_plan(1, backend = 'multicore'), 'Windows')
  } else {
    testthat::expect_identical(s$phase18_runner_parallel_plan(20, 100, 'multicore')$cores, 10L)
    testthat::expect_identical(s$phase18_runner_parallel_plan(2, 4, 'multicore')$cores, 2L)
  }
  testthat::expect_true(s$phase18_assert_no_nested_parallel(NULL, list(cores = 2L)))
  testthat::expect_true(s$phase18_assert_no_nested_parallel(list(cores = 1L), list(cores = 2L)))
  testthat::expect_error(s$phase18_assert_no_nested_parallel(list(cores = 2L), list(cores = 2L)), 'Parallelize')
  plan <- s$phase18_runner_parallel_plan(2)
  testthat::expect_identical(s$phase18_runner_lapply(1:2, identity, plan), list(1L, 2L))
  testthat::expect_identical(s$phase18_runner_lapply(integer(), identity, plan), list())
  testthat::expect_error(s$phase18_runner_lapply(NA_integer_, identity, plan), 'indices')
  testthat::expect_error(s$phase18_runner_lapply(1, NULL, plan), 'worker')
  for (bad in list(NULL, list(), data.frame(cores = 1), list(cores = NA, backend = 'none'),
                   list(cores = 1, backend = 'unknown'), w13b_duplicate(plan))) {
    testthat::expect_error(s$phase18_runner_lapply(1, identity, bad))
  }
})

testthat::test_that('replicate runner captures errors, warnings and valid factory summaries', {
  s <- w13b
  a <- w13b_one()
  r <- do.call(s$phase18_run_replicate, a)
  testthat::expect_identical(r$status, 'ok')
  testthat::expect_identical(r$summary$value, 102L)
  testthat::expect_true(is.finite(r$elapsed) && r$elapsed >= 0)
  testthat::expect_false(r$skipped)
  a$fit_fun <- function(...) {
    warning('ordinary warning')
    warning(structure(list(message = 'informational', call = NULL),
                      class = c('drmTMB_convergence_warning', 'warning', 'condition')))
    stop('controlled failure')
  }
  r <- do.call(s$phase18_run_replicate, a)
  testthat::expect_identical(r$status, 'error')
  testthat::expect_identical(r$warnings, 'ordinary warning')
  testthat::expect_match(r$error, 'controlled failure')
  testthat::expect_null(r$summary)
  testthat::expect_identical(s$phase18_result_failures(list(r))$severity, c('error', 'warning'))
  a <- w13b_one()
  a$summarise_fun <- function(...) list(not = 'a frame')
  r <- do.call(s$phase18_run_replicate, a)
  testthat::expect_identical(r$status, 'error')
  testthat::expect_match(r$error, 'summary')
  a <- c(w13b_fixture(), w13b_funs())
  a$summarise_fun <- NULL
  a$summarise_fun_factory <- function(cell, seed_row) {
    seed <- seed_row$seed
    function(...) data.frame(seed = seed)
  }
  results <- do.call(s$phase18_run_replicates, a)
  testthat::expect_identical(names(results), c('a:rep0001', 'a:rep0002', 'b:rep0001', 'b:rep0002'))
  testthat::expect_identical(attr(results, 'phase18_parallel')$cores, 1L)
  testthat::expect_identical(s$phase18_result_summaries(results)$seed, 101:104)
  a$summarise_fun_factory <- function(...) 1L
  testthat::expect_error(do.call(s$phase18_run_replicates, a), 'summarise_fun_factory')
})

testthat::test_that('single replicate rejects malformed rows and non-scalar options before callbacks', {
  s <- w13b
  for (bad in w13b_bad_flag) {
    a <- w13b_one()
    a['overwrite'] <- list(bad)
    testthat::expect_error(do.call(s$phase18_run_replicate, a), 'overwrite')
  }
  for (key in c('cell', 'seed_row')) {
    for (bad in list(NULL, list(cell_id = 'a'), data.frame(), w13b_fixture()$cells,
                     w13b_duplicate(w13b_one()[[key]]))) {
      a <- w13b_one()
      a[key] <- list(bad)
      testthat::expect_error(do.call(s$phase18_run_replicate, a), key)
    }
  }
  for (key in names(w13b_funs())) {
    a <- w13b_one()
    a[[key]] <- 1L
    testthat::expect_error(do.call(s$phase18_run_replicate, a), key)
  }
  for (key in c('replicate', 'seed')) {
    for (bad in list(NULL, 0, NA_real_, NaN, Inf, 1.5, .Machine$integer.max + 1,
                     factor('1'), matrix(1), list(1))) {
      a <- w13b_one()
      a$seed_row[[key]] <- bad
      testthat::expect_error(do.call(s$phase18_run_replicate, a), key)
    }
  }
  a <- w13b_one()
  a$seed_row$cell_id <- 'wrong'
  testthat::expect_error(do.call(s$phase18_run_replicate, a), 'same.*cell_id')
  for (bad in list(NA_character_, ' ', factor('a'), list('a'), matrix('a'))) {
    a <- w13b_one()
    a$cell$cell_id <- bad
    testthat::expect_error(do.call(s$phase18_run_replicate, a), 'cell_id')
  }
})

testthat::test_that('task grids are completely checked before any execution', {
  s <- w13b
  calls <- 0L
  args <- c(w13b_fixture(), w13b_funs())
  args$dgp_fun <- function(...) { calls <<- calls + 1L; 0L }
  for (key in c('cells', 'seeds')) {
    for (bad in list(NULL, list(), data.frame(), w13b_duplicate(args[[key]]))) {
      a <- args
      a[key] <- list(bad)
      testthat::expect_error(do.call(s$phase18_run_replicates, a), key)
    }
  }
  for (key in names(args$seeds)) {
    a <- args
    a$seeds[[key]] <- NULL
    testthat::expect_error(do.call(s$phase18_run_replicates, a), key)
  }
  for (key in c('cell_index', 'replicate', 'seed')) {
    for (bad in list(NA_real_, NaN, Inf, -Inf, 0, 1.25, .Machine$integer.max + 1)) {
      a <- args
      a$seeds[[key]][4L] <- bad
      testthat::expect_error(do.call(s$phase18_run_replicates, a), key)
    }
  }
  a <- args
  a$seeds$cell_index[4L] <- 3L
  testthat::expect_error(do.call(s$phase18_run_replicates, a), 'cell_index')
  a <- args
  a$seeds$cell_id[4L] <- 'a'
  testthat::expect_error(do.call(s$phase18_run_replicates, a), 'cell_id')
  a <- args
  a$seeds[4L, ] <- a$seeds[3L, ]
  testthat::expect_error(do.call(s$phase18_run_replicates, a), 'uplicate')
  a <- args
  a$cells$cell_id <- c('a b', 'a/b')
  a$seeds$cell_id <- a$cells$cell_id[a$seeds$cell_index]
  a$result_dir <- tempfile()
  testthat::expect_error(do.call(s$phase18_run_replicates, a), 'paths')
  testthat::expect_false(file.exists(a$result_dir))
  testthat::expect_identical(calls, 0L)
})

testthat::test_that('result paths, cache identity, RDS validation and overwrite are safe', {
  s <- w13b
  root <- tempfile('w13b-cache-')
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  testthat::expect_identical(s$phase18_result_path(root, 'a/b c', 1), file.path(root, 'a_b_c', 'replicate_0001.rds'))
  for (bad in w13b_bad_text) {
    testthat::expect_error(s$phase18_result_path(bad, 'a', 1), 'result_dir')
    testthat::expect_error(s$phase18_result_path(root, bad, 1), 'cell_id')
    testthat::expect_error(s$phase18_read_result_file(bad), 'path')
  }
  for (bad in c('.', '..')) testthat::expect_error(s$phase18_result_path(root, bad, 1), 'cell_id')
  for (bad in w13b_bad_int) testthat::expect_error(s$phase18_result_path(root, 'a', bad), 'replicate')
  testthat::expect_error(s$phase18_read_result_dir(root), 'existing directory')
  dir.create(root)
  testthat::expect_error(s$phase18_read_result_dir(root), 'does not contain')
  for (bad in w13b_bad_text) testthat::expect_error(s$phase18_read_result_dir(root, bad), 'pattern')
  a <- c(w13b_one(), list(result_dir = root))
  first <- do.call(s$phase18_run_replicate, a)
  cached <- do.call(s$phase18_run_replicate, a)
  testthat::expect_true(cached$skipped)
  testthat::expect_identical(names(cached), names(first))
  read <- s$phase18_read_result_dir(root)
  testthat::expect_length(read, 1L)
  testthat::expect_identical(read[[1L]]$source_path, names(read)[1L])
  path <- names(read)[1L]
  x <- first
  x$replicate <- 1
  x$seed <- 101
  saveRDS(x, path)
  testthat::expect_true(do.call(s$phase18_run_replicate, a)$skipped)
  for (key in c('cell_id', 'replicate', 'seed')) {
    x <- first
    x[[key]] <- if (key == 'cell_id') 'b' else 2
    saveRDS(x, path)
    testthat::expect_error(do.call(s$phase18_run_replicate, a), 'Cached result does not match')
  }

  # Exercise cache identity independently of RDS schema validation.
  run <- s$phase18_run_replicate
  cache <- new.env(parent = environment(run))
  cache$phase18_read_result_file <- function(...) cached
  environment(run) <- cache
  for (key in c('cell_id', 'replicate', 'seed')) {
    value <- first[[key]]
    for (bad in list(value[NA_integer_], value[0L], rep(value, 2L))) {
      cached <- first
      cached[[key]] <- bad
      testthat::expect_error(do.call(run, a), 'Cached result does not match')
    }
  }

  saveRDS(first, path)
  a$seed_row$seed <- 999L
  testthat::expect_error(do.call(s$phase18_run_replicate, a), 'seed')
  a$overwrite <- TRUE
  testthat::expect_identical(do.call(s$phase18_run_replicate, a)$seed, 999L)
  saveRDS(list(invalid = TRUE), path)
  testthat::expect_error(s$phase18_read_result_file(path), 'not a valid Phase 18')
  writeLines('not RDS', path)
  testthat::expect_error(s$phase18_read_result_file(path), 'could not be read')
  testthat::expect_error(s$phase18_read_result_file(root), 'could not be read')
})

testthat::test_that('result schemas preserve zero rows, warning deduplication and typed failures', {
  s <- w13b
  r <- w13b_result()
  testthat::expect_identical(s$phase18_manifest_row(r)$elapsed, 0)
  testthat::expect_identical(s$phase18_result_failures(list(r))$severity, character())
  testthat::expect_identical(s$phase18_result_summaries(list(r))$artifact_grain, 'replicate')
  r$warnings <- c('one', 'one', 'two')
  testthat::expect_identical(s$phase18_manifest_row(r)$warning_count, 3L)
  testthat::expect_identical(s$phase18_result_failures(list(r))$message, c('one', 'two'))
  r$summary <- data.frame()
  testthat::expect_identical(s$phase18_result_summaries(list(r)), data.frame())
  testthat::expect_identical(s$phase18_result_summaries(list(list(summary = NULL))), data.frame())
  for (bad in list(NULL, list(), data.frame(x = 1), matrix(list(r)), list(1), list(list()))) {
    testthat::expect_error(s$phase18_result_manifest(bad))
    testthat::expect_error(s$phase18_result_summaries(bad))
  }
  for (key in c('cell_id', 'replicate', 'seed', 'status', 'warnings', 'elapsed')) {
    x <- r
    x[[key]] <- NULL
    testthat::expect_error(s$phase18_manifest_row(x), key)
  }
  for (key in c('seed', 'replicate')) {
    for (bad in w13b_bad_int) {
      x <- r
      x[key] <- list(bad)
      testthat::expect_error(s$phase18_manifest_row(x), key)
    }
  }
  for (bad in list(NA_real_, NaN, Inf, -Inf, -1, 1:2, TRUE, matrix(0), '0', structure(0, class = 'foo'))) {
    x <- r
    x$elapsed <- bad
    testthat::expect_error(s$phase18_manifest_row(x), 'elapsed')
  }
  for (bad in c(w13b_bad_text, list('unknown'))) {
    x <- r
    x['status'] <- list(bad)
    testthat::expect_error(s$phase18_manifest_row(x), 'status')
  }
  for (bad in w13b_bad_flag) {
    x <- r
    x['skipped'] <- list(bad)
    testthat::expect_error(s$phase18_manifest_row(x), 'skipped')
  }
  for (bad in list(NA_character_, matrix('warning'), factor('warning'), list('warning'), 1)) {
    x <- r
    x$warnings <- bad
    testthat::expect_error(s$phase18_manifest_row(x), 'warnings')
    x <- r
    x$error <- bad
    testthat::expect_error(s$phase18_manifest_row(x), 'error')
  }
  for (bad in list(1, list(a = 1), matrix(1), w13b_duplicate(data.frame(a = 1, b = 2)))) {
    x <- r
    x$summary <- bad
    testthat::expect_error(s$phase18_result_summaries(list(x)), 'summary')
  }
  testthat::expect_error(s$phase18_result_summaries(list(list(summary = data.frame(a = 1)), list(summary = data.frame(b = 1)))), 'schema')
  testthat::expect_error(s$phase18_result_manifest(list(a = r, a = r)), 'unique')
  testthat::expect_error(s$phase18_failure_row(r, 'invalid', 'message'), 'severity')
  testthat::expect_error(s$phase18_failure_row(r, 'warning', NA_character_), 'message')
})

testthat::test_that('grid directory and table validation is performed before writing', {
  s <- w13b
  root <- tempfile('w13b-grid-')
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  for (bad in w13b_bad_text) {
    testthat::expect_error(s$phase18_assert_simple_grid_output_dir(bad), 'output_dir')
    testthat::expect_error(s$phase18_prepare_simple_grid_dirs(bad), 'output_dir')
    testthat::expect_error(s$phase18_simple_grid_paths(root, bad), 'prefix')
  }
  for (bad in c('../escape', 'a/b', 'a\\b', '.', '..')) testthat::expect_error(s$phase18_simple_grid_paths(root, bad), 'prefix')
  dirs <- s$phase18_prepare_simple_grid_dirs(root)
  testthat::expect_true(all(dir.exists(unlist(dirs))))
  paths <- s$phase18_simple_grid_paths(dirs$table_dir, 'demo')
  testthat::expect_length(paths, 4L)
  for (bad in w13b_bad_flag) testthat::expect_error(s$phase18_assert_simple_grid_overwrite(paths, bad, 'grid'), 'overwrite')
  for (bad in list(NULL, list(), list('x'), list(a = list('x')), list(a = root),
                   list(a = NA_character_), list(a = 'x', a = 'y'), list(a = 'x', b = 'x'))) {
    testthat::expect_error(s$phase18_assert_simple_grid_overwrite(bad, FALSE, 'grid'))
    testthat::expect_error(s$phase18_grid_artifact_manifest('demo', bad))
  }
  summary <- list(aggregate = data.frame(x = 1), replicates = data.frame(x = 1:2),
                  manifest = data.frame(x = 1:2), failures = data.frame(x = integer()))
  broken <- summary
  broken$failures <- list(x = 1)
  testthat::expect_error(s$phase18_write_simple_grid_tables(broken, paths), 'failures')
  testthat::expect_false(any(file.exists(unlist(paths))))
  testthat::expect_identical(s$phase18_write_simple_grid_tables(summary, paths), paths)
  testthat::expect_true(all(file.exists(unlist(paths))))
  testthat::expect_error(s$phase18_assert_simple_grid_overwrite(paths, FALSE, 'grid'), 'already exists')
  testthat::expect_identical(s$phase18_assert_simple_grid_overwrite(paths, TRUE, 'grid'), paths)
  testthat::expect_error(s$phase18_prepare_simple_grid_dirs(paths$aggregate_csv), 'output_dir')
  manifest <- s$phase18_grid_artifact_manifest('demo', paths)
  testthat::expect_identical(manifest$n_row, c(1L, 2L, 2L, 0L))
  combined <- s$phase18_bind_grid_artifact_manifests(list(artifact_manifest = manifest, paths = paths))
  testthat::expect_identical(combined$artifact_grain, rep('grid_artifact_manifest', 4L))
  status <- s$phase18_summarise_grid_artifact_manifests(combined)
  testthat::expect_equal(status$n_present, 4)
  testthat::expect_equal(status$n_empty_csv, 1)
  testthat::expect_equal(status$n_total_csv_rows, 5)
})

testthat::test_that('artifact manifest schema and missing artifacts are handled explicitly', {
  s <- w13b
  m <- s$phase18_grid_artifact_manifest('demo', list(missing = tempfile()))
  testthat::expect_false(m$exists)
  testthat::expect_true(is.na(m$n_row))
  testthat::expect_equal(s$phase18_summarise_grid_artifact_manifests(m)$n_missing, 1L)
  testthat::expect_identical(s$phase18_bind_grid_artifact_manifests(), data.frame())
  testthat::expect_identical(s$phase18_bind_grid_artifact_manifests(list()), data.frame())
  testthat::expect_identical(s$phase18_summarise_grid_artifact_manifests(m[0, ]), data.frame())
  testthat::expect_equal(nrow(s$phase18_bind_grid_artifact_manifests(list(m, list(artifact_manifest = m)))), 2L)
  for (key in names(m)) {
    x <- m
    x[[key]] <- NULL
    testthat::expect_error(s$phase18_bind_grid_artifact_manifests(x), key)
  }
  for (bad in list(NA, 1L, 'TRUE', matrix(TRUE), list(TRUE))) {
    x <- m
    x$exists <- bad
    testthat::expect_error(s$phase18_summarise_grid_artifact_manifests(x), 'exists')
  }
  for (bad in list(NaN, Inf, -Inf, -1, 0.5, '1', TRUE, matrix(1), .Machine$integer.max + 1)) {
    x <- m
    x$n_row <- bad
    testthat::expect_error(s$phase18_summarise_grid_artifact_manifests(x), 'n_row')
  }
  for (key in c('surface', 'artifact', 'path')) {
    x <- m
    x[[key]] <- NA_character_
    testthat::expect_error(s$phase18_bind_grid_artifact_manifests(x), key)
  }
  testthat::expect_error(s$phase18_bind_grid_artifact_manifests(w13b_duplicate(m)), 'unique')
  testthat::expect_error(s$phase18_extract_grid_artifact_manifest(list(artifact_manifest = 1)), 'artifact manifest')
})

testthat::test_that('ADEMP grid choices are canonical and registry inputs are bounded', {
  s <- w13b
  grid <- s$phase18_structured_re_ademp_conditions()
  testthat::expect_equal(nrow(grid), 96L)
  testthat::expect_identical(unique(grid$dimension), c('q1', 'q2', 'q4'))
  testthat::expect_true(all(grid$coverage_claim == 'none'))
  small <- s$phase18_structured_re_ademp_conditions(c('q4', 'q1', 'q4'), 'phylo', 'stress', 'weak', 'interior')
  testthat::expect_identical(small$dimension, c('q1', 'q4'))
  testthat::expect_identical(small$endpoint_axes[2L], 'mu1;mu2;sigma1;sigma2')
  registry <- s$phase18_structured_re_ademp_registry(small, n_rep = 2L, master_seed = 101L)
  testthat::expect_equal(nrow(registry$cells), 2L)
  testthat::expect_equal(nrow(registry$seeds), 4L)
  testthat::expect_equal(nrow(s$phase18_structured_re_ademp_mock_replicates(registry)), 4L)
  for (key in names(formals(s$phase18_structured_re_ademp_conditions))) {
    for (bad in list(NULL, character(), NA_character_, ' ', 'unknown', factor('q1'), matrix('q1'), list('q1'))) {
      args <- setNames(list(bad), key)
      testthat::expect_error(do.call(s$phase18_structured_re_ademp_conditions, args), key)
    }
  }
  for (bad in w13b_bad_int) {
    testthat::expect_error(s$phase18_structured_re_ademp_registry(small, n_rep = bad), 'n_rep')
    testthat::expect_error(s$phase18_structured_re_ademp_registry(small, master_seed = bad), 'master_seed')
  }
  for (bad in list(data.frame(), list(x = 1), small['dimension'], w13b_duplicate(small), rbind(small, small))) {
    testthat::expect_error(s$phase18_structured_re_ademp_registry(bad, 1L), 'conditions')
  }
  testthat::expect_error(s$phase18_structured_re_ademp_registry(small, .Machine$integer.max), 'n_rep')
  testthat::expect_error(s$phase18_structured_re_ademp_match_choices('q1', c('q1', 'q1'), 'x'), 'choices')
})

testthat::test_that('MCSE policy checks scalar classes, finite bounds and integer overflow', {
  s <- w13b
  testthat::expect_identical(s$phase18_structured_re_ademp_mcse_n(), 475L)
  testthat::expect_identical(s$phase18_structured_re_ademp_mcse_n(0.5, 0.5), 1L)
  testthat::expect_identical(s$phase18_structured_re_ademp_mcse_n(0.5, 1e200), 1L)
  testthat::expect_error(s$phase18_structured_re_ademp_mcse_n(target_mcse = 1e-200), 'target_mcse')
  policy <- s$phase18_structured_re_ademp_mcse_policy()
  testthat::expect_identical(policy$planned_n_rep, 500L)
  testthat::expect_equal(policy$planned_mcse, sqrt(0.95 * 0.05 / 500))
  testthat::expect_identical(s$phase18_structured_re_ademp_mcse_policy(planned_n_rep = 1)$planned_n_rep, 1L)
  for (bad in list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, 0, -1, TRUE, '0.5', c(0.1, 0.2),
                   matrix(0.1), structure(0.1, class = 'foo'), list(0.1))) {
    testthat::expect_error(s$phase18_structured_re_ademp_mcse_n(level = bad), 'level')
    testthat::expect_error(s$phase18_structured_re_ademp_mcse_n(target_mcse = bad), 'target_mcse')
  }
  for (bad in c(1, 2)) testthat::expect_error(s$phase18_structured_re_ademp_mcse_n(bad), 'level')
  for (bad in w13b_bad_int[-1L]) {
    testthat::expect_error(s$phase18_structured_re_ademp_mcse_policy(planned_n_rep = bad), 'planned_n_rep')
  }
})

testthat::test_that('mock registry validates exact keys, seed alignment and status vectors', {
  s <- w13b
  reg <- w13b_fixture()
  out <- s$phase18_structured_re_ademp_mock_replicates(reg, c('ok', 'error'), c('finite', 'unavailable'))
  testthat::expect_identical(names(out), names(s$phase18_structured_re_ademp_accounting_template()))
  testthat::expect_identical(out$fit_status, rep(c('ok', 'error'), 2))
  testthat::expect_identical(out$dimension, c('q1', 'q1', 'q4', 'q4'))
  testthat::expect_true(all(is.na(out$covered)))
  for (bad in list(NULL, list(), data.frame(cells = 1, seeds = 2), list(cells = reg$cells),
                   w13b_duplicate(reg), list(cells = reg$cells, seeds = data.frame()))) {
    testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(bad), 'registry')
  }
  for (key in c('cell_id', 'dimension', 'structured_type')) {
    x <- reg
    x$cells[[key]] <- NULL
    testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(x), key)
  }
  for (key in c('cell_id', 'replicate')) {
    x <- reg
    x$seeds[[key]] <- NULL
    testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(x), key)
  }
  for (key in c('seed', 'replicate', 'cell_index')) {
    for (bad in list(0, 1.5, NA_real_, NaN, Inf, .Machine$integer.max + 1)) {
      x <- reg
      x$seeds[[key]][1L] <- bad
      testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(x), key)
    }
  }
  x <- reg
  x$seeds$cell_id[1L] <- 'absent'
  testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(x), 'match')
  x <- reg
  x$seeds$cell_index[1L] <- 2L
  testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(x), 'cell_index')
  x <- reg
  x$cells$cell_id[2L] <- 'a'
  testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(x), 'unique')
  x <- reg
  x$seeds[2L, ] <- x$seeds[1L, ]
  testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(x), 'uplicate')
  for (bad in list(NULL, character(), NA_character_, ' ', 'bad', 1, factor('ok'), list('ok'), matrix('ok'))) {
    testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(reg, fit_status = bad), 'fit_status')
    testthat::expect_error(s$phase18_structured_re_ademp_mock_replicates(reg, interval_status = bad), 'interval_status')
  }
})

testthat::test_that('denominators retain unavailable rows and distinguish grouping keys', {
  s <- w13b
  reg <- w13b_fixture()
  pilot <- s$phase18_structured_re_ademp_pilot_summary(reg)
  testthat::expect_true(all(is.na(pilot$denominators$coverage_rate)))
  testthat::expect_true(all(pilot$denominators$n_failed_fit == 2L))
  testthat::expect_match(pilot$claim_boundary, 'no coverage claim')
  x <- s$phase18_structured_re_ademp_mock_replicates(reg, c('ok', 'error'), c('finite', 'unavailable'))
  x$covered <- c(TRUE, NA, FALSE, NA)
  d <- s$phase18_structured_re_ademp_denominators(x)
  testthat::expect_equal(d$coverage_rate, c(0.5, 0))
  testthat::expect_equal(d$coverage_mcse, c(sqrt(0.25 / 2), 0))
  testthat::expect_equal(d$n_interval_unavailable, c(1L, 1L))
  testthat::expect_equal(d$coverage_denominator, c(2L, 2L))
  x$group1 <- c('a.b', 'a.b', 'a', 'a')
  x$group2 <- c('c', 'c', 'b.c', 'b.c')
  grouped <- s$phase18_structured_re_ademp_denominators(x, c('group1', 'group2'))
  testthat::expect_equal(nrow(grouped), 2L)
  testthat::expect_equal(grouped$n_total, c(2L, 2L))
  x$covered <- NULL
  testthat::expect_true(all(is.na(s$phase18_structured_re_ademp_denominators(x)$coverage_numerator)))
})

testthat::test_that('replicate accounting rejects invalid schemas, grouping and non-finite metrics', {
  s <- w13b
  x <- s$phase18_structured_re_ademp_mock_replicates(w13b_fixture())
  for (bad in list(NULL, list(), data.frame(), x[0, ], w13b_duplicate(x))) {
    testthat::expect_error(s$phase18_structured_re_ademp_denominators(bad), 'replicates')
  }
  for (key in c('cell_id', 'replicate', 'fit_status', 'interval_status')) {
    y <- x
    y[[key]] <- NULL
    testthat::expect_error(s$phase18_structured_re_ademp_denominators(y), key)
  }
  for (bad in list(NULL, character(), NA_character_, '', 'unknown', c('cell_id', 'cell_id'),
                   matrix('cell_id'), list('cell_id'), 'artifact_grain')) {
    testthat::expect_error(s$phase18_structured_re_ademp_denominators(x, bad), 'by')
  }
  for (bad in list(c(1, 2, 3, Inf), c(1, 2, 3, NA), rep('', 4), I(matrix(1:4)), as.list(1:4))) {
    y <- x
    y$group <- bad
    testthat::expect_error(s$phase18_structured_re_ademp_denominators(y, 'group'), 'group')
  }
  for (key in c('elapsed', 'estimate', 'truth')) {
    for (bad in list(Inf, -Inf, NaN, 'bad', TRUE, structure(1:4, class = 'custom'), matrix(1:4))) {
      y <- x
      y[[key]] <- bad
      testthat::expect_error(s$phase18_structured_re_ademp_denominators(y), key)
    }
  }
  y <- x
  y$elapsed <- -1
  testthat::expect_error(s$phase18_structured_re_ademp_denominators(y), 'elapsed')
  y <- x
  y$covered <- 1L
  testthat::expect_error(s$phase18_structured_re_ademp_denominators(y), 'covered')
  y <- x
  y$artifact_grain <- 'aggregate'
  testthat::expect_error(s$phase18_structured_re_ademp_denominators(y), 'artifact_grain')
  y <- x
  y$replicate[2L] <- 1L
  testthat::expect_error(s$phase18_structured_re_ademp_denominators(y), 'uplicate')
  for (key in c('fit_status', 'interval_status', 'dimension', 'structured_type')) {
    y <- x
    y[[key]][1L] <- 'unsupported'
    testthat::expect_error(s$phase18_structured_re_ademp_denominators(y), key)
  }
})

testthat::test_that('calibration gate exposes blockers, eligibility and malformed policy fields', {
  s <- w13b
  x <- s$phase18_structured_re_ademp_mock_replicates(w13b_fixture())
  gate <- s$phase18_structured_re_ademp_calibration_gate(x)
  testthat::expect_true(all(gate$gate_status == 'blocked'))
  for (reason in c('planned_n_rep_not_met', 'fit_rows_not_run', 'interval_rows_not_evaluated',
                   'no_finite_intervals', 'coverage_mcse_unavailable_or_above_target')) {
    testthat::expect_true(all(grepl(reason, gate$blocked_reasons, fixed = TRUE)))
  }
  x$fit_status <- 'ok'
  x$interval_status <- 'finite'
  x$covered <- TRUE
  policy <- s$phase18_structured_re_ademp_mcse_policy(planned_n_rep = 2L)
  gate <- s$phase18_structured_re_ademp_calibration_gate(x, policy)
  testthat::expect_true(all(gate$gate_status == 'eligible_for_review'))
  testthat::expect_true(all(gate$blocked_reasons == 'none'))
  testthat::expect_true(all(gate$mcse_met))
  minimal <- policy[c('target_mcse', 'planned_n_rep')]
  testthat::expect_identical(s$phase18_structured_re_ademp_calibration_gate(x, minimal), gate)
  for (bad in list(NULL, list(), policy[0, ], rbind(policy, policy), w13b_duplicate(policy),
                   policy['planned_n_rep'], policy['target_mcse'])) {
    testthat::expect_error(s$phase18_structured_re_ademp_calibration_gate(x, bad), 'policy')
  }
  for (key in c('target_mcse', 'planned_n_rep', 'required_n_rep', 'planned_mcse', 'level')) {
    for (bad in list(NA_real_, NaN, Inf, 0, -1, matrix(1), list(1), '1')) {
      p <- policy
      p[[key]] <- bad
      testthat::expect_error(s$phase18_structured_re_ademp_calibration_gate(x, p), key)
    }
  }
  for (key in c('failed_fit_policy', 'interval_policy', 'claim_boundary')) {
    p <- policy
    p[[key]] <- NA_character_
    testthat::expect_error(s$phase18_structured_re_ademp_calibration_gate(x, p), key)
  }
})

testthat::test_that('Q4 diagnostic status preserves missing evidence and checks source and pilot schemas', {
  s <- w13b
  plan <- s$phase18_structured_re_q4_interval_diagnostic_plan(planned_n_rep = 3L)
  testthat::expect_equal(nrow(plan), 10L)
  testthat::expect_equal(sum(plan$target_kind == 'direct_sd'), 4L)
  testthat::expect_true(all(grepl('>=3', plan$required_fit_evidence, fixed = TRUE)))
  x <- w13b_pilot()
  out <- s$phase18_structured_re_q4_interval_diagnostic_status(x, 'pilot.csv')
  testthat::expect_equal(nrow(out), 10L)
  testthat::expect_identical(out$n_finite_intervals[1L], 1L)
  testthat::expect_identical(out$interval_status[1L], 'finite_wald_observed')
  testthat::expect_true(all(out$interval_claim_status == 'blocked'))
  testthat::expect_true(all(out$observed_target_rows[-1L] == 0L))
  empty <- s$phase18_structured_re_q4_interval_diagnostic_status(x[0, ])
  testthat::expect_true(all(empty$observed_target_rows == 0L))
  y <- x
  y$lower <- y$upper <- NA_real_
  y$converged <- NA
  y$conf_status <- 'unavailable'
  missing <- s$phase18_structured_re_q4_interval_diagnostic_status(y)
  testthat::expect_identical(missing$interval_status[1L], 'unavailable')
  testthat::expect_identical(missing$n_converged[1L], 0L)
  for (bad in w13b_bad_text) testthat::expect_error(s$phase18_structured_re_q4_interval_diagnostic_status(x, bad), 'source_artifact')
  for (key in names(x)) {
    y <- x
    y[[key]] <- NULL
    testthat::expect_error(s$phase18_structured_re_q4_interval_diagnostic_status(y), key)
  }
  testthat::expect_error(s$phase18_structured_re_q4_interval_diagnostic_status(w13b_duplicate(x)), 'unique')
  for (key in c('fit_ok', 'converged', 'pdHess')) {
    for (bad in list('yes', 2, factor('TRUE'), matrix(TRUE), list(TRUE))) {
      y <- x
      y[[key]] <- bad
      testthat::expect_error(s$phase18_structured_re_q4_interval_diagnostic_status(y), key)
    }
  }
  for (key in c('lower', 'upper')) {
    y <- x
    y[[key]] <- if (key == 'lower') -Inf else Inf
    nonfinite <- s$phase18_structured_re_q4_interval_diagnostic_status(y)
    testthat::expect_identical(nonfinite$observed_target_rows[1L], 1L)
    testthat::expect_identical(nonfinite$n_finite_intervals[1L], 0L)
    testthat::expect_true(nonfinite$interval_status[1L] != 'finite_wald_observed')
    for (bad in list(NaN, '0.5', matrix(0.5), list(0.5))) {
      y <- x
      y[[key]] <- bad
      testthat::expect_error(s$phase18_structured_re_q4_interval_diagnostic_status(y), key)
    }
  }
  y <- x
  y$lower <- 2
  testthat::expect_error(s$phase18_structured_re_q4_interval_diagnostic_status(y), 'lower')
  for (key in c('cell', 'target', 'conf_status')) {
    y <- x
    y[[key]] <- list('bad')
    testthat::expect_error(s$phase18_structured_re_q4_interval_diagnostic_status(y), key)
  }
})
