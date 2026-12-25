# Synthetic Phase-18 recovery tests. No runner, DGP or TMB fit is loaded.
wave18b_location_fixture <- function(q) {
  e <- new.env(parent = baseenv())
  stem <- paste0('biv_gaussian_', q, '_location')
  for (file in c(paste0('sim_summary_', stem, '_recovery.R'),
                 paste0('sim_write_', stem, '_recovery_grid.R'))) {
    path <- testthat::test_path('..', '..', 'inst', 'sim', 'run', file)
    if (!file.exists(path)) {
      path <- system.file('sim', 'run', file, package = 'drmTMB',
                          mustWork = TRUE)
    }
    sys.source(path, envir = e)
  }
  summary_name <- paste0('phase18_summarise_', stem, '_recovery')
  writer_name <- paste0('phase18_write_', stem, '_recovery_grid_outputs')
  guard_name <- paste0('phase18_assert_', stem, '_recovery_grid_overwrite')
  csv_name <- paste0('phase18_write_', stem, '_recovery_csv')
  runner_name <- paste0('phase18_run_', stem, '_smoke')
  condition_name <- paste0('phase18_', stem, '_conditions')
  e[[condition_name]] <- function(n_id, n_each) {
    data.frame(condition_id = paste0('c', seq_along(n_id)),
               n_id = n_id, n_each = n_each, stringsAsFactors = FALSE)
  }
  conditions <- e[[condition_name]](72L, 5L)
  x <- data.frame(
    condition_id = rep('c1', 4L),
    replicate = c(1L, 1L, 2L, 2L),
    parameter = rep(c('mu1:intercept', 'sd:location'), 2L),
    truth = c(1, 0.5, 1, 0.5),
    estimate = c(1.1, 0.6, NA_real_, NA_real_),
    std_error = c(0.1, NA_real_, NA_real_, NA_real_),
    stringsAsFactors = FALSE
  )
  state <- new.env(parent = emptyenv())
  state$calls <- 0L
  state$run <- list(
    summary = x,
    results = list(list(ok = TRUE, replicate = 1L),
                   list(ok = FALSE, replicate = 2L, error = 'failed fit'))
  )
  e[[runner_name]] <- function(...) {
    state$calls <- state$calls + 1L
    state$args <- list(...)
    state$run
  }
  e$phase18_default_summary_groups <- function(x) 'parameter'
  e$phase18_aggregate_parameters <- function(x, by) {
    z <- unique(x[by])
    z$n_replicate <- 2L
    z$bias <- 0.1
    z$rmse <- 0.1
    z$empirical_se <- NA_real_
    z
  }
  e$phase18_aggregate_error_mcse <- function(x, by) {
    z <- unique(x[by])
    z$n_replicate <- 2L
    z$bias_mcse <- NA_real_
    z$rmse_mcse <- NA_real_
    z
  }
  e$phase18_result_manifest <- function(results) {
    data.frame(replicate = 1:2, ok = c(TRUE, FALSE))
  }
  e$phase18_result_failures <- function(results) {
    data.frame(replicate = 2L, error = 'failed fit', stringsAsFactors = FALSE)
  }
  e$phase18_add_wald_intervals <- function(x, conf.level, interval_scale) {
    state$level <- conf.level
    state$scale <- interval_scale
    x$conf.low <- x$estimate - 2 * x$std_error
    x$conf.high <- x$estimate + 2 * x$std_error
    x$interval_method <- 'wald'
    x
  }
  e$phase18_summarise_interval_coverage <- function(x, by) {
    data.frame(coverage = 1, coverage_mcse = 0)
  }
  e$phase18_optional_intervals_from_columns <- function(x, prefix, parameters) {
    state$prefix <- prefix
    state$parameters <- parameters
    data.frame()
  }
  e$phase18_interval_evidence_table <- function(wald, profile, bootstrap) wald
  e$phase18_interval_failures <- function(x) x[FALSE, , drop = FALSE]
  e$phase18_optional_interval_diagnostics <- function(x, by) {
    state$diagnostic_by <- by
    data.frame(interval_method = 'wald', usable = 1L)
  }
  e$phase18_grid_artifact_manifest <- function(surface, paths) {
    values <- unlist(paths, use.names = FALSE)
    if (!all(file.exists(values))) stop('manifest saw missing outputs')
    data.frame(surface = surface, path = values, stringsAsFactors = FALSE)
  }
  list(e = e, state = state, conditions = conditions, summary = e[[summary_name]],
       write = e[[writer_name]], guard = e[[guard_name]], csv = e[[csv_name]],
       summary_name = summary_name, csv_name = csv_name, runner_name = runner_name,
       surface = paste0(stem, '_recovery'), q = q)
}

wave18b_location_temp <- function() {
  path <- tempfile('wave18b-location-')
  if (!dir.create(path)) stop('Cannot create test directory')
  withr::defer(unlink(path, recursive = TRUE, expand = FALSE),
               envir = parent.frame())
  path
}

wave18b_location_files <- function(path) {
  list.files(path, all.files = TRUE, no.. = TRUE, full.names = TRUE)
}

wave18b_location_bytes <- function(paths) {
  lapply(unlist(paths, use.names = FALSE), function(path) {
    readBin(path, what = 'raw', n = file.size(path))
  })
}

wave18b_location_invalid <- function(fun, args, name, values, pattern = name) {
  for (value in values) {
    attempt <- args
    attempt[name] <- list(value)
    testthat::expect_error(do.call(fun, attempt), pattern)
  }
}

for (wave18b_q in c('q4', 'q6')) {
  local({
    q <- wave18b_q

    test_that(paste(q, 'validates scalar controls before running or creating files'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      dest <- file.path(root, 'not-created')
      integers <- list(NULL, numeric(), NA_integer_, NaN, Inf, -Inf, 0, -1,
                       1.5, c(1, 2), '1', TRUE, 2^31, matrix(1), list(1))
      flags <- list(NULL, logical(), NA, NA_integer_, 0, 1, 'TRUE',
                    c(TRUE, FALSE), matrix(TRUE), list(FALSE))
      levels <- list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, 0, 1, -0.1,
                     1.1, c(0.8, 0.9), '0.95', TRUE, matrix(0.9))
      strings <- list(NULL, character(), NA_character_, '', '   ', 1L,
                      c('a', 'b'), matrix('none'), list('none'))
      for (fun in list(f$summary, f$write)) {
        args <- list(conditions = f$conditions)
        if (identical(fun, f$write)) args$output_dir <- dest
        for (name in c('n_rep', 'master_seed', 'cores')) {
          wave18b_location_invalid(fun, args, name, integers)
        }
        wave18b_location_invalid(fun, args, 'overwrite', flags)
        wave18b_location_invalid(fun, args, 'wald_level', levels)
        wave18b_location_invalid(fun, args, 'backend', strings)
      }
      wave18b_location_invalid(f$summary, list(conditions = f$conditions),
        'by', list(character(), NA_character_, '', ' ', 1L, TRUE,
                   c('parameter', 'parameter'), c('parameter', NA_character_),
                   matrix('parameter')))
      expect_identical(f$state$calls, 0L)
      expect_false(file.exists(dest))
    })

    test_that(paste(q, 'rejects empty, malformed and out-of-domain conditions'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      dest <- file.path(root, 'new')
      good <- f$conditions
      duplicate <- good
      names(duplicate)[1L] <- 'n_id'
      blank <- good
      names(blank)[1L] <- ' '
      unnamed <- good
      names(unnamed)[1L] <- NA_character_
      bad <- list(NULL, list(), list(n_id = 1, n_each = 1), TRUE, 1,
                  matrix(1), data.frame(), good[FALSE, , drop = FALSE],
                  good['n_id'], good['n_each'], duplicate, blank, unnamed)
      for (name in c('n_id', 'n_each')) {
        for (value in list(NA_integer_, NaN, Inf, -Inf, 0, -2, 1.2, 2^31,
                           '5', FALSE, factor('5'), I(matrix(5)), I(list(5)))) {
          x <- good
          x[[name]] <- value
          bad[[length(bad) + 1L]] <- x
        }
        x <- rbind(good, good)
        x$condition_id <- c('a', 'b')
        x[[name]][2L] <- NA_real_
        bad[[length(bad) + 1L]] <- x
      }
      for (id in list(NA_character_, '', ' ', Inf, NaN, I(list('c1')))) {
        x <- good
        x$condition_id <- id
        bad[[length(bad) + 1L]] <- x
      }
      bad[[length(bad) + 1L]] <- rbind(good, good)
      wave18b_location_invalid(f$summary, list(), 'conditions', bad)
      wave18b_location_invalid(f$write, list(output_dir = dest), 'conditions', bad)
      expect_identical(f$state$calls, 0L)
      expect_false(file.exists(dest))
    })

    test_that(paste(q, 'validates directory and individual output paths'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      regular <- file.path(root, 'regular')
      writeLines('untouched', regular)
      bad <- list(character(), NA_character_, '', '  ', 1L, FALSE,
                  c('a', 'b'), matrix('a'), list('a'), regular)
      wave18b_location_invalid(f$summary, list(conditions = f$conditions),
                               'result_dir', bad)
      wave18b_location_invalid(f$write, list(conditions = f$conditions),
                               'output_dir', c(list(NULL), bad))
      expect_error(f$write(file.path(regular, 'child'), f$conditions),
                   'output_dir')
      for (child in c('results', 'tables')) {
        dest <- file.path(root, paste0('bad-', child))
        dir.create(dest)
        writeLines('blocked', file.path(dest, child))
        expect_error(f$write(dest, f$conditions), 'directory')
        expect_identical(readLines(file.path(dest, child)), 'blocked')
      }
      expect_identical(readLines(regular), 'untouched')
      expect_identical(f$state$calls, 0L)
      bad_paths <- list(NULL, character(), list(), 1, NA_character_, '', ' ',
                        list(NULL), list(NA_character_), list(c('a', 'b')),
                        list(list('a')), list('a', 2), matrix('a'),
                        data.frame(path = 'a'), c('a', 'a'))
      for (paths in bad_paths) {
        expect_error(f$guard(paths, FALSE), 'paths')
        expect_error(f$guard(paths, TRUE), 'paths')
      }
      for (flag in list(NULL, NA, 1L, 'FALSE', logical(), c(FALSE, TRUE),
                        matrix(TRUE))) {
        expect_error(f$guard(list(regular), flag), 'overwrite')
      }
      expect_error(f$guard(list(regular), FALSE), 'already exists')
      expect_error(f$guard(list(root), FALSE), 'already exists')
      expect_error(f$guard(list(root), TRUE), 'directory')
      expect_identical(f$guard(list(regular), TRUE), list(regular))
      fresh <- c(file.path(root, 'a'), file.path(root, 'b'))
      expect_identical(f$guard(fresh, FALSE), fresh)
    })

    test_that(paste(q, 'rejects malformed runs, missing columns and invalid numeric data'), {
      f <- wave18b_location_fixture(q)
      run <- f$state$run
      x <- run$summary
      for (bad in list(NULL, 1, data.frame(a = 1), list(),
                       list(summary = x), list(results = run$results),
                       c(run, list(summary = x)))) {
        f$state$run <- bad
        expect_error(f$summary(f$conditions), 'summary.*results')
      }
      f$state$run <- run
      for (bad in list(NULL, 1, list(), matrix(1))) {
        f$state$run['summary'] <- list(bad)
        expect_error(f$summary(f$conditions), 'data frame')
      }
      f$state$run$summary <- x[FALSE, , drop = FALSE]
      expect_error(f$summary(f$conditions), 'produced no summaries')
      for (name in c('parameter', 'truth', 'estimate')) {
        f$state$run$summary <- x[setdiff(names(x), name)]
        expect_error(f$summary(f$conditions), paste0('missing.*', name))
      }
      for (name in c('parameter', '', NA_character_)) {
        z <- x
        names(z)[1L] <- name
        f$state$run$summary <- z
        expect_error(f$summary(f$conditions), 'column names')
      }
      for (value in list(NA_character_, '', ' ', 1, FALSE)) {
        z <- x
        z$parameter <- value
        f$state$run$summary <- z
        expect_error(f$summary(f$conditions), 'parameter')
      }
      for (name in c('truth', 'estimate', 'std_error', 'std.error', 'se')) {
        values <- list(Inf, -Inf, 'bad', TRUE, I(matrix(1, nrow = nrow(x))))
        if (name == 'truth') values <- c(values, list(NA_real_, NaN))
        if (name %in% c('std_error', 'std.error', 'se')) {
          values <- c(values, list(-0.01))
        }
        for (value in values) {
          z <- x
          z[[name]] <- value
          f$state$run$summary <- z
          expect_error(f$summary(f$conditions), 'Invalid numeric')
        }
      }
      f$state$run <- run
      malformed <- data.frame(a = 1, b = 2)
      names(malformed) <- c('a', 'a')
      for (bad in list(NULL, list(), 'bad', 1, data.frame(),
                       data.frame(a = integer()), malformed)) {
        f$state$run['results'] <- list(bad)
        expect_error(f$summary(f$conditions), 'results')
      }
      f$state$run <- run
      expect_error(f$summary(f$conditions, by = 'not_a_column'), 'by')
      for (bad in list(NULL, NA_character_, 'absent', c('parameter', 'parameter'))) {
        f$e$phase18_default_summary_groups <- function(x) bad
        expect_error(f$summary(f$conditions), 'by')
      }
    })

    test_that(paste(q, 'retains failed fits, unavailable intervals and original schemas'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      out <- f$summary(f$conditions, n_rep = 2, master_seed = 123,
                       result_dir = root, overwrite = TRUE,
                       by = 'parameter', wald_level = 0.9,
                       cores = 2, backend = 'none')
      expect_identical(names(out), c('surface', 'run', 'aggregate', 'replicates',
        'manifest', 'failures', 'wald_intervals', 'wald_coverage',
        'interval_evidence', 'interval_diagnostics', 'interval_failures'))
      expect_identical(out$surface, f$surface)
      expect_identical(out$run, f$state$run)
      expect_identical(out$replicates, f$state$run$summary)
      expect_identical(f$state$args, list(conditions = f$conditions, n_rep = 2,
        master_seed = 123, result_dir = root, overwrite = TRUE, cores = 2,
        backend = 'none'))
      expect_identical(f$state$level, 0.9)
      expect_identical(f$state$scale, 'formula_coefficient')
      expect_identical(f$state$prefix, 'profile')
      expect_identical(f$state$parameters, character())
      expect_identical(f$state$diagnostic_by, c('parameter', 'interval_method'))
      expect_identical(out$failures$error, 'failed fit')
      expect_identical(nrow(out$aggregate), 2L)
      expect_identical(names(out$aggregate), c('parameter', 'n_replicate',
        'bias', 'rmse', 'empirical_se', 'bias_mcse', 'rmse_mcse'))
      expect_true(all(is.na(out$wald_intervals$conf.low[c(2L, 3L, 4L)])))
      expect_true(is.finite(out$wald_intervals$conf.high[1L]))
      expect_identical(nrow(out$interval_failures), 0L)
      f$state$run$summary$estimate <- NA_real_
      f$state$run$summary$std_error <- NA_real_
      f$state$run$results <- data.frame(ok = c(FALSE, FALSE))
      out <- f$summary(f$conditions)
      expect_true(all(is.na(out$wald_intervals$conf.low)))
      expect_identical(nrow(out$replicates), 4L)
      expect_identical(f$state$args$master_seed,
                       if (q == 'q4') 20260629L else 20260630L)
      expect_identical(f$state$args$n_rep, 50L)
      expect_identical(f$state$args$cores, 1L)
      expect_false(f$state$args$overwrite)
      expect_null(f$state$args$result_dir)
      expect_identical(f$state$level, 0.95)
      out <- f$summary()
      expect_identical(f$state$args$conditions$n_id,
                       if (q == 'q4') 36L else 72L)
    })

    test_that(paste(q, 'checks aggregate and MCSE merge contracts'), {
      f <- wave18b_location_fixture(q)
      original <- f$e$phase18_aggregate_parameters
      for (bad in list(NULL, data.frame(), data.frame(parameter = 'x'),
                       data.frame(n_replicate = 1L))) {
        f$e$phase18_aggregate_parameters <- function(x, by) bad
        expect_error(f$summary(f$conditions), 'aggregate or MCSE')
      }
      f$e$phase18_aggregate_parameters <- original
      for (bad in list(NULL, data.frame(), data.frame(parameter = 'x'),
                       data.frame(parameter = c('x', 'x'), n_replicate = 2L))) {
        f$e$phase18_aggregate_error_mcse <- function(x, by) bad
        expect_error(f$summary(f$conditions), 'aggregate or MCSE')
      }
      f$e$phase18_aggregate_error_mcse <- function(x, by) {
        data.frame(parameter = character(), n_replicate = integer(),
                   bias_mcse = numeric(), rmse_mcse = numeric())
      }
      out <- f$summary(f$conditions)
      expect_identical(nrow(out$aggregate), 2L)
      expect_true(all(is.na(out$aggregate$bias_mcse)))
    })

    test_that(paste(q, 'publishes all nine named CSVs and refuses existing outputs'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      dest <- file.path(root, 'nested', 'grid')
      out <- f$write(dest, n_rep = 2L, master_seed = 42L)
      expect_identical(names(out), c('surface', 'output_dir', 'result_dir',
        'table_dir', 'paths', 'artifact_manifest', 'summary'))
      expect_identical(out$surface, paste0(f$surface, '_grid'))
      expect_identical(out$output_dir, normalizePath(dest))
      expect_identical(out$result_dir, file.path(out$output_dir, 'results'))
      expect_identical(out$table_dir, file.path(out$output_dir, 'tables'))
      expect_identical(f$state$args$result_dir, out$result_dir)
      expect_identical(f$state$args$conditions$n_id,
        if (q == 'q4') c(36L, 72L) else c(72L, 144L))
      expect_identical(names(out$paths), c('aggregate_csv', 'replicate_csv',
        'manifest_csv', 'failures_csv', 'wald_intervals_csv', 'wald_coverage_csv',
        'interval_evidence_csv', 'interval_diagnostics_csv', 'interval_failures_csv'))
      values <- unlist(out$paths, use.names = FALSE)
      suffix <- c('aggregate', 'replicates', 'manifest', 'failures',
                  'wald-intervals', 'wald-coverage', 'interval-evidence',
                  'interval-diagnostics', 'interval-failures')
      expect_identical(basename(values), paste0('biv-gaussian-', q,
                                               '-location-recovery-', suffix, '.csv'))
      expect_true(all(file.exists(values)))
      expect_true(all(file.size(values) > 0))
      expect_identical(out$artifact_manifest$path, values)
      expect_identical(length(wave18b_location_files(out$table_dir)), 9L)
      expect_identical(names(utils::read.csv(out$paths$aggregate_csv)),
                       names(out$summary$aggregate))
      expect_equal(nrow(utils::read.csv(out$paths$replicate_csv)), 4L)
      expect_equal(nrow(utils::read.csv(out$paths$interval_failures_csv)), 0L)
      before <- wave18b_location_bytes(out$paths)
      expect_error(f$write(dest, f$conditions), 'already exists')
      expect_identical(f$state$calls, 1L)
      expect_identical(wave18b_location_bytes(out$paths), before)
      # A single late-position conflict must also prevent any smoke work.
      unlink(values[-9L])
      expect_error(f$write(dest, f$conditions), 'already exists')
      expect_identical(f$state$calls, 1L)
      expect_false(any(file.exists(values[-9L])))
      f$state$run$summary$estimate[1L] <- 123
      replaced <- f$write(dest, f$conditions, overwrite = TRUE)
      expect_identical(replaced$paths, out$paths)
      expect_true(all(file.exists(values)))
      expect_equal(utils::read.csv(out$paths$replicate_csv)$estimate[1L], 123)
      expect_identical(length(wave18b_location_files(out$table_dir)), 9L)
      expect_true(f$state$args$overwrite)
    })

    test_that(paste(q, 'rejects malformed output before publishing and permits empty diagnostics'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      original <- f$summary(f$conditions)
      f$e[[f$summary_name]] <- function(...) replacement
      tables <- setdiff(names(original), c('surface', 'run'))
      for (field in tables) {
        replacement <- original
        replacement[[field]] <- NULL
        expect_error(f$write(root, f$conditions), 'missing required output')
        replacement <- original
        replacement[[field]] <- 1
        expect_error(f$write(root, f$conditions), 'output table')
      }
      for (field in c('aggregate', 'replicates', 'manifest', 'wald_intervals')) {
        replacement <- original
        replacement[[field]] <- original[[field]][FALSE, , drop = FALSE]
        expect_error(f$write(root, f$conditions), 'empty')
      }
      replacement <- original
      names(replacement$aggregate)[2L] <- names(replacement$aggregate)[1L]
      expect_error(f$write(root, f$conditions), 'output table')
      expect_length(wave18b_location_files(file.path(root, 'tables')), 0L)
      replacement <- original
      for (field in c('failures', 'wald_coverage', 'interval_evidence',
                      'interval_diagnostics', 'interval_failures')) {
        replacement[[field]] <- replacement[[field]][FALSE, , drop = FALSE]
      }
      out <- f$write(root, f$conditions)
      expect_true(all(file.exists(unlist(out$paths))))
      expect_identical(nrow(utils::read.csv(out$paths$failures_csv)), 0L)
    })

    test_that(paste(q, 'rejects directory destinations and dangling symlinks'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      table_dir <- file.path(root, 'tables')
      dir.create(table_dir)
      path <- file.path(table_dir, paste0('biv-gaussian-', q,
                                         '-location-recovery-aggregate.csv'))
      dir.create(path)
      expect_error(f$write(root, f$conditions, overwrite = TRUE), 'directory')
      expect_true(dir.exists(path))
      expect_identical(f$state$calls, 0L)
      unlink(path, recursive = TRUE)
      missing <- file.path(root, 'missing-target')
      linked <- tryCatch(suppressWarnings(file.symlink(missing, path)),
                         error = function(e) FALSE)
      if (isTRUE(linked) && !is.na(Sys.readlink(path)) &&
          nzchar(Sys.readlink(path))) {
        expect_false(file.exists(path))
        expect_error(f$guard(list(path), FALSE), 'already exists')
        expect_error(f$write(root, f$conditions), 'already exists')
        expect_error(f$summary(f$conditions, result_dir = path), 'result_dir')
        expect_error(f$write(path, f$conditions), 'output_dir')
        expect_identical(f$state$calls, 0L)
        expect_identical(Sys.readlink(path), missing)
        out <- f$write(root, f$conditions, overwrite = TRUE)
        expect_true(file.exists(out$paths$aggregate_csv))
        expect_false(file.exists(missing))
        expect_false(nzchar(Sys.readlink(path)))
        external <- file.path(root, 'external')
        writeLines('external data', external)
        unlink(path)
        expect_true(file.symlink(external, path))
        expect_error(f$write(root, f$conditions), 'already exists')
        f$write(root, f$conditions, overwrite = TRUE)
        expect_identical(readLines(external), 'external data')
      }
    })

    test_that(paste(q, 'cleans staging after write errors and zero-byte artifacts'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      table_dir <- file.path(root, 'tables')
      count <- 0L
      f$e[[f$csv_name]] <- function(x, path) {
        count <<- count + 1L
        if (count == 5L) stop('injected staging failure')
        f$csv(x, path)
      }
      expect_error(f$write(root, f$conditions), 'injected staging failure')
      expect_length(wave18b_location_files(table_dir), 0L)
      f$e[[f$csv_name]] <- function(x, path) invisible(NULL)
      expect_error(f$write(root, f$conditions), 'Failed to stage')
      expect_length(wave18b_location_files(table_dir), 0L)
      f$e[[f$csv_name]] <- function(x, path) file.create(path)
      expect_error(f$write(root, f$conditions), 'Failed to stage')
      expect_length(wave18b_location_files(table_dir), 0L)
      f$e[[f$csv_name]] <- f$csv
      out <- f$write(root, f$conditions)
      before <- wave18b_location_bytes(out$paths)
      f$e[[f$csv_name]] <- function(x, path) {
        if (grepl('interval-diagnostics', path, fixed = TRUE)) {
          stop('late staging failure')
        }
        f$csv(x, path)
      }
      expect_error(f$write(root, f$conditions, overwrite = TRUE),
                   'late staging failure')
      expect_identical(wave18b_location_bytes(out$paths), before)
      expect_identical(length(wave18b_location_files(table_dir)), 9L)
    })

    test_that(paste(q, 'rolls back partial publication and manifest failures'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      table_dir <- file.path(root, 'tables')
      count <- 0L
      f$e$file.link <- function(from, to) {
        count <<- count + 1L
        if (count == 4L) return(FALSE)
        base::file.link(from, to)
      }
      expect_error(f$write(root, f$conditions), 'Cannot publish')
      expect_identical(count, 4L)
      expect_length(wave18b_location_files(table_dir), 0L)
      rm('file.link', envir = f$e)
      manifest <- f$e$phase18_grid_artifact_manifest
      f$e$phase18_grid_artifact_manifest <- function(...) stop('manifest failure')
      expect_error(f$write(root, f$conditions), 'manifest failure')
      expect_length(wave18b_location_files(table_dir), 0L)
      f$e$phase18_grid_artifact_manifest <- manifest
      out <- f$write(root, f$conditions)
      paths <- unlist(out$paths, use.names = FALSE)
      for (i in seq_along(paths)) writeLines(paste('old', i), paths[i])
      before <- wave18b_location_bytes(paths)
      f$e$file.rename <- function(from, to) {
        if (identical(to, paths[5L]) && !startsWith(basename(from), 'backup-')) {
          return(FALSE)
        }
        base::file.rename(from, to)
      }
      expect_error(f$write(root, f$conditions, overwrite = TRUE), 'Cannot publish')
      expect_identical(wave18b_location_bytes(paths), before)
      expect_identical(length(wave18b_location_files(table_dir)), 9L)
      f$e$file.rename <- function(from, to) {
        if (identical(from, paths[4L]) && startsWith(basename(to), 'backup-')) {
          return(FALSE)
        }
        base::file.rename(from, to)
      }
      expect_error(f$write(root, f$conditions, overwrite = TRUE), 'Cannot back up')
      expect_identical(wave18b_location_bytes(paths), before)
      rm('file.rename', envir = f$e)
      f$e$phase18_grid_artifact_manifest <- function(...) stop('manifest failure')
      expect_error(f$write(root, f$conditions, overwrite = TRUE), 'manifest failure')
      expect_identical(wave18b_location_bytes(paths), before)
      expect_identical(length(wave18b_location_files(table_dir)), 9L)
      # Mixed pre-existing and new destinations must restore only old files.
      unlink(paths[c(2L, 7L)])
      expect_error(f$write(root, f$conditions, overwrite = TRUE), 'manifest failure')
      expect_false(any(file.exists(paths[c(2L, 7L)])))
      expect_identical(wave18b_location_bytes(paths[-c(2L, 7L)]),
                       before[-c(2L, 7L)])
      expect_identical(length(wave18b_location_files(table_dir)), 7L)
    })

    test_that(paste(q, 'rechecks conflicts appearing during staging and publication'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      table_dir <- file.path(root, 'tables')
      conflict <- file.path(table_dir, paste0('biv-gaussian-', q,
                                              '-location-recovery-manifest.csv'))
      f$e[[f$csv_name]] <- function(x, path) {
        f$csv(x, path)
        if (!file.exists(conflict)) writeLines('other writer', conflict)
      }
      expect_error(f$write(root, f$conditions), 'already exists')
      expect_identical(readLines(conflict), 'other writer')
      expect_identical(length(wave18b_location_files(table_dir)), 1L)
      unlink(conflict)
      f$e[[f$csv_name]] <- f$csv
      f$e$file.link <- function(from, to) {
        if (identical(to, conflict)) writeLines('late writer', conflict)
        base::file.link(from, to)
      }
      expect_error(f$write(root, f$conditions), 'Cannot publish')
      expect_identical(readLines(conflict), 'late writer')
      expect_identical(length(wave18b_location_files(table_dir)), 1L)
    })

    test_that(paste(q, 'keeps recoverable backups if rollback itself fails'), {
      f <- wave18b_location_fixture(q)
      root <- wave18b_location_temp()
      out <- f$write(root, f$conditions)
      target <- out$paths$aggregate_csv
      writeLines('preserve this original', target)
      f$e$phase18_grid_artifact_manifest <- function(...) stop('manifest failure')
      f$e$file.rename <- function(from, to) {
        if (identical(to, target) && startsWith(basename(from), 'backup-')) {
          return(FALSE)
        }
        base::file.rename(from, to)
      }
      expect_warning(
        expect_error(f$write(root, f$conditions, overwrite = TRUE), 'manifest failure'),
        'Incomplete.*rollback'
      )
      entries <- wave18b_location_files(out$table_dir)
      stages <- entries[dir.exists(entries)]
      expect_length(stages, 1L)
      expect_identical(readLines(file.path(stages[1L], 'backup-1')),
                       'preserve this original')
    })
  })
}
