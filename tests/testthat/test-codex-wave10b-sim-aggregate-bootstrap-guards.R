wave10b_sim_env <- function() {
  env <- new.env(parent = baseenv())
  for (file in c("sim_utils.R", "sim_aggregate.R", "sim_bootstrap.R")) {
    path <- system.file(paste0("sim/R/", file), package = "drmTMB", mustWork = TRUE)
    sys.source(path, envir = env)
  }
  # Keep the mock method local to the sourced bootstrap's lookup environment.
  # The adapter retains the drmTMB class guard but simulates a plain lm.
  env$simulate.wave10b_fit <- function(object, ...) {
    class(object) <- "lm"
    stats::simulate(object, ...)
  }
  env
}

wave10b_summary <- function() {
  data.frame(
    surface = rep("normal", 4L),
    parameter = c("a", "a", "b", "b"),
    truth = c(2, 2, 3, 3),
    estimate = c(1, 3, 3, 3),
    error = c(-1, 1, 0, 0),
    converged = c(TRUE, FALSE, TRUE, TRUE),
    pdHess = c(TRUE, TRUE, FALSE, TRUE),
    elapsed = c(1, 3, 2, 2),
    warning_count = c(0L, 2L, 0L, 0L),
    stringsAsFactors = FALSE
  )
}

wave10b_preserve_rng <- function(code) {
  had <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had) old <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  on.exit({
    if (had) {
      assign(".Random.seed", old, envir = .GlobalEnv)
    } else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
      rm(list = ".Random.seed", envir = .GlobalEnv)
    }
  }, add = TRUE)
  code()
}

wave10b_fit <- function() {
  fit <- stats::lm(y ~ x, data = data.frame(x = 1:6, y = c(1, 3, 2, 5, 4, 8)))
  class(fit) <- c("wave10b_fit", "drmTMB", "lm")
  fit
}

wave10b_refit <- function(fit, simulations, index) {
  simulations[[index]]
}

wave10b_interval_env <- function() {
  env <- wave10b_sim_env()
  # Isolate the bootstrap adapter from the separately sourced interval helpers.
  env$phase18_assert_summary_columns <- function(summary, required) {
    if (!is.data.frame(summary) || !all(required %in% names(summary))) {
      stop("invalid summary")
    }
  }
  env$phase18_initialise_interval_columns <- function(summary, prefix, conf.level,
                                                      method, interval_scale,
                                                      default_status) {
    summary$bootstrap.conf.low <- NA_real_
    summary$bootstrap.conf.high <- NA_real_
    summary$bootstrap.conf.level <- conf.level
    summary$bootstrap.method <- method
    summary$bootstrap.scale <- interval_scale
    summary$bootstrap.status <- default_status
    summary$bootstrap.message <- ""
    summary
  }
  env
}

test_that("wave10b scalar and named-pair guards reject ambiguous inputs", {
  e <- wave10b_sim_env()
  expect_identical(e$assert_phase18_correlation(0, "rho"), 0)
  expect_identical(e$assert_phase18_correlation(-0.999, "rho"), -0.999)
  expect_identical(e$assert_phase18_positive_number(1L, "sd"), 1L)
  expect_equal(e$assert_phase18_positive_number(1e-200, "sd"), 1e-200)
  invalid <- list(NULL, numeric(), c(1, 2), NA_real_, NaN, Inf, -Inf,
                  "1", TRUE, list(1), matrix(0.5, 1L, 1L))
  for (x in invalid) {
    expect_error(e$assert_phase18_correlation(x, "rho"), "rho")
    expect_error(e$assert_phase18_positive_number(x, "sd"), "sd")
  }
  for (x in c(-2, -1, 1, 2)) {
    expect_error(e$assert_phase18_correlation(x, "rho"), "rho")
  }
  for (x in c(-1, 0)) {
    expect_error(e$assert_phase18_positive_number(x, "sd"), "sd")
  }
  pair <- function(x, expected = c("a", "b")) e$phase18_named_pair(x, expected, "pair")
  expect_identical(pair(c(1, 2)), c(a = 1, b = 2))
  expect_identical(pair(c(b = 2, a = 1)), c(a = 1, b = 2))
  expect_identical(pair(structure(1:2, names = c("", ""))), c(a = 1L, b = 2L))
  for (x in list(1, numeric(), 1:3, c(1, NA), c(Inf, 2), c(1, NaN),
                 c("1", "2"), matrix(1:2), c(a = 1, a = 2), c(a = 1, 2),
                 c(a = 1, c = 2), structure(1:2, names = c("a", NA_character_)))) {
    expect_error(pair(x), "pair")
  }
  for (expected in list(NULL, "a", c("a", "a"), c("", "b"), c(NA, "b"), 1:2)) {
    expect_error(pair(1:2, expected), "expected")
  }
})

test_that("wave10b seeded execution restores existing and absent RNG state", {
  e <- wave10b_sim_env()
  wave10b_preserve_rng(function() {
    set.seed(812L)
    before <- get(".Random.seed", envir = .GlobalEnv)
    a <- e$phase18_with_seed(42L, function() stats::runif(4L))
    b <- e$phase18_with_seed(42L, function() stats::runif(4L))
    expect_identical(a, b)
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    expect_error(e$phase18_with_seed(42L, function() {
      stats::runif(2L)
      stop("seeded failure")
    }), "seeded failure")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    for (seed in list(NULL, 0, -1, 1.5, Inf, -Inf, NaN, NA_real_, numeric(),
                      1:2, "1", TRUE, matrix(1), .Machine$integer.max + 1)) {
      expect_error(e$phase18_with_seed(seed, function() 1), "seed")
    }
    expect_error(e$phase18_with_seed(1L, 42), "code")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    expect_error(e$phase18_with_seed(42L, {
      stats::runif(1L)
      stop("callback construction failed")
    }), "callback construction failed")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    interrupted <- tryCatch(
      e$phase18_with_seed(42L, function() {
        stats::runif(1L)
        signalCondition(structure(list(message = "mock interrupt", call = NULL),
                                  class = c("interrupt", "condition")))
      }),
      interrupt = function(cnd) TRUE
    )
    expect_true(interrupted)
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    rm(list = ".Random.seed", envir = .GlobalEnv)
    value <- e$phase18_with_seed(9L, function() stats::rnorm(2L))
    absent <- !exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_true(absent)
    expect_length(value, 2L)
    result <- tryCatch(e$phase18_with_seed(9L, function() stop("absent failure")),
                       error = identity)
    absent <- !exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_true(absent)
    expect_match(conditionMessage(result), "absent failure")
    expect_silent(e$phase18_with_seed(9L, function() {
      rm(list = ".Random.seed", envir = .GlobalEnv)
      invisible(NULL)
    }))
  })
})

test_that("wave10b aggregation preserves normal metrics and replicate counts", {
  e <- wave10b_sim_env()
  x <- wave10b_summary()
  out <- e$phase18_aggregate_parameters(x)
  expect_identical(out$parameter, c("a", "b"))
  expect_identical(out$n_replicate, c(2L, 2L))
  expect_identical(out$artifact_grain, rep("aggregate", 2L))
  expect_equal(out$mean_truth, c(2, 3))
  expect_equal(out$mean_estimate, c(2, 3))
  expect_equal(out$bias, c(0, 0))
  expect_equal(out$rmse, c(1, 0))
  expect_equal(out$mean_abs_error, c(1, 0))
  expect_equal(out$empirical_se, c(sqrt(2), 0))
  expect_equal(out$convergence_rate, c(0.5, 1))
  expect_equal(out$pdHess_rate, c(1, 0.5))
  expect_equal(out$warning_rate, c(0.5, 0))
  expect_equal(out$mean_elapsed, c(2, 2))
  one <- e$phase18_aggregate_parameters(x[1L, ], by = "parameter")
  expect_identical(one$n_replicate, 1L)
  expect_identical(one$empirical_se, NA_real_)
  expect_equal(one$bias, -1)
  expect_equal(one$rmse, 1)
})

test_that("wave10b aggregation keeps missing groups and disambiguates labels", {
  e <- wave10b_sim_env()
  x <- wave10b_summary()
  x$surface <- c("a.b", "a", NA, NA)
  x$parameter <- c("c", "b.c", "z", "z")
  out <- e$phase18_aggregate_parameters(x)
  expect_equal(nrow(out), 3L)
  expect_identical(sum(out$n_replicate), 4L)
  expect_identical(out$n_replicate[is.na(out$surface)], 2L)
  expect_equal(out$bias[which(out$surface == "a.b")], -1)
  expect_equal(out$bias[which(out$surface == "a")], 1)
  x$surface <- factor(rep(NA_character_, 4L), levels = c("unused", "other"))
  x$parameter <- NA_character_
  out <- e$phase18_aggregate_parameters(x)
  expect_equal(nrow(out), 1L)
  expect_true(is.na(out$surface))
  expect_true(is.na(out$parameter))
  expect_identical(out$n_replicate, 4L)
})

test_that("wave10b aggregation retains factor levels and exact numeric groups", {
  e <- wave10b_sim_env()
  x <- wave10b_summary()
  x$surface <- factor(c("b", "a", "b", NA), levels = c("b", "unused", "a"))
  x$optional <- NA_character_
  out <- e$phase18_aggregate_parameters(x, by = "surface")
  expect_identical(as.character(out$surface), c("b", "a", NA_character_))
  expect_identical(levels(out$surface), levels(x$surface))
  expect_identical(out$n_replicate, c(2L, 1L, 1L))
  expect_true(all(is.na(out$empirical_se[2:3])))
  x$key <- c(1, 1 + .Machine$double.eps, Inf, -Inf)
  out <- e$phase18_aggregate_parameters(x, by = "key")
  expect_identical(out$key, sort(x$key))
  expect_identical(out$n_replicate, rep(1L, 4L))
  x$key <- c(1, 1, NA_real_, NA_real_)
  out <- e$phase18_aggregate_parameters(x, by = "key")
  expect_identical(out$n_replicate, c(2L, 2L))
  expect_true(is.na(out$key[2L]))
})

test_that("wave10b aggregation excludes non-finite observations per metric", {
  e <- wave10b_sim_env()
  x <- wave10b_summary()
  x$estimate <- c(1, Inf, NA, NaN)
  x$truth <- c(-Inf, 2, NA, Inf)
  x$error <- c(-1, NaN, Inf, NA)
  x$elapsed <- c(Inf, 3, NA, NaN)
  x$warning_count <- c(NA, 1, NA, Inf)
  x$converged <- c(TRUE, NA, NA, NA)
  x$pdHess <- c(NA, FALSE, NA, NA)
  out <- e$phase18_aggregate_parameters(x)
  expect_identical(out$n_replicate, c(2L, 2L))
  expect_equal(out$mean_estimate, c(1, NA_real_))
  expect_equal(out$mean_truth, c(2, NA_real_))
  expect_equal(out$bias, c(-1, NA_real_))
  expect_equal(out$rmse, c(1, NA_real_))
  expect_equal(out$mean_abs_error, c(1, NA_real_))
  expect_equal(out$mean_elapsed, c(3, NA_real_))
  expect_equal(out$warning_rate, c(1, NA_real_))
  expect_equal(out$convergence_rate, c(1, NA_real_))
  expect_equal(out$pdHess_rate, c(0, NA_real_))
  expect_identical(out$empirical_se, rep(NA_real_, 2L))
  expect_false(any(vapply(out, function(z) any(is.numeric(z) && any(is.nan(z))), logical(1))))
  x$error <- NA
  expect_identical(e$phase18_aggregate_parameters(x)$rmse, rep(NA_real_, 2L))
})

test_that("wave10b aggregation avoids unnecessary square overflow and underflow", {
  e <- wave10b_sim_env()
  x <- wave10b_summary()
  x$error <- x$estimate <- c(-1e200, 1e200, -1e-200, 1e-200)
  out <- e$phase18_aggregate_parameters(x)
  scales <- c(1e200, 1e-200)
  expect_equal(out$rmse / scales, c(1, 1))
  expect_equal(out$empirical_se / scales, rep(sqrt(2), 2L))
  expect_true(all(is.finite(out$rmse)))
})

test_that("wave10b aggregation validates columns, groups and empty inputs", {
  e <- wave10b_sim_env()
  x <- wave10b_summary()
  expect_error(e$phase18_aggregate_parameters(x[0, ]), "non-empty")
  expect_error(e$phase18_aggregate_parameter_group(x[0, ], "parameter"), "non-empty")
  expect_error(e$phase18_aggregate_parameters(x[, names(x) != "truth"]), "truth")
  for (by in list(character(), NA_character_, "", c("parameter", "parameter"),
                  "unknown", 1, matrix("parameter"))) {
    expect_error(e$phase18_aggregate_parameters(x, by), "by")
  }
  duplicate <- x
  duplicate$extra <- duplicate$estimate
  names(duplicate)[ncol(duplicate)] <- "estimate"
  expect_error(e$phase18_aggregate_parameters(duplicate), "unique")
  expect_error(e$phase18_aggregate_parameter_group(duplicate, "parameter"), "unique")
  x$estimate <- factor(x$estimate)
  expect_error(e$phase18_aggregate_parameters(x), "estimate")
  x <- wave10b_summary()
  x$error <- I(matrix(1:8, nrow = 4L))
  expect_error(e$phase18_aggregate_parameters(x), "error")
  x <- wave10b_summary()
  x$surface <- I(as.list(x$surface))
  expect_error(e$phase18_aggregate_parameters(x), "atomic")
})

test_that("wave10b bootstrap plans validate safe integer counts and backend", {
  e <- wave10b_sim_env()
  plan <- e$phase18_bootstrap_parallel_plan
  expect_identical(plan(5L, 3L), list(backend = "none", requested_cores = 3L, cores = 1L))
  expect_identical(plan(3L, 2L, c(mode = "none"))$cores, 1L)
  bad <- list(numeric(), 0, -1, 0.5, Inf, -Inf, NaN, NA_real_, 1:2,
              "1", TRUE, matrix(1), .Machine$integer.max + 1)
  for (x in bad) {
    expect_error(plan(x), "nsim")
    expect_error(plan(2L, x), "cores")
  }
  for (backend in list(NULL, "", NA_character_, c("none", "multicore"),
                       1, matrix("none"), "unknown")) {
    expect_error(plan(2L, backend = backend), "backend")
  }
  if (.Platform$OS.type == "windows") {
    expect_error(plan(2L, 2L, "multicore"), "Windows")
  } else {
    expect_identical(plan(30L, 99L, "multicore")$cores, 10L)
    expect_identical(plan(2L, 99L, "multicore")$cores, 2L)
    expect_identical(plan(9L, 1L, "multicore")$cores, 1L)
  }
})

test_that("wave10b statistic rows reject malformed output without losing other replicates", {
  e <- wave10b_sim_env()
  rows <- function(z) e$phase18_bootstrap_statistic_rows(z, 1L, "ok", NA_character_)
  expect_identical(rows(c(2, 4))$parameter, c("statistic_1", "statistic_2"))
  expect_identical(rows(c(a = 2, b = 4))$parameter, c("a", "b"))
  expect_equal(rows(c(a = 2, b = 4))$estimate, c(2, 4))
  for (z in list(NULL, numeric(), "2", list(1), matrix(1:2), c(a = 1, a = 2),
                 c(a = 1, 2), structure(1:2, names = c(NA_character_, "b")))) {
    expect_error(rows(z), "statistic_fun")
  }
  expect_error(e$phase18_bootstrap_statistic_rows(1, 1:2, "ok", NA_character_), "index")
  expect_error(e$phase18_bootstrap_statistic_rows(1, 1L, NA_character_, NA_character_), "status")
  expect_error(e$phase18_bootstrap_statistic_rows(1, 1L, "ok", c("a", "b")), "error")
  failed <- e$phase18_parametric_bootstrap_one(NULL, list(1), 1L,
    function(x) c(a = 1, a = 2), wave10b_refit)
  expect_identical(failed$status, "error")
  expect_true(is.na(failed$estimate))
  expect_match(failed$error, "unique")
  good <- e$phase18_parametric_bootstrap_one(NULL, list(3), 1L,
    function(x) c(a = x), wave10b_refit)
  expect_identical(good$status, "ok")
  expect_equal(good$estimate, 3)
})

test_that("wave10b bootstrap intervals filter estimates and retain degenerate draws", {
  e <- wave10b_sim_env()
  draws <- data.frame(
    parameter = c(rep("a", 6L), rep("b", 3L), "c", "c", NA, "", "d"),
    estimate = c(1, 3, Inf, -Inf, NaN, 100, 5, 5, NA, 7, Inf, 99, 99, 8),
    status = c(rep("ok", 5L), "error", rep("ok", 7L), NA_character_),
    stringsAsFactors = FALSE
  )
  out <- e$phase18_bootstrap_percentile_intervals(draws, conf.level = 0.8)
  expect_identical(out$parameter, c("a", "b", "c"))
  expect_identical(out$n_bootstrap, c(2L, 2L, 1L))
  expect_identical(out$interval_status, c("ok", "ok", "failed"))
  expected <- stats::quantile(c(1, 3), c(0.1, 0.9), names = FALSE, type = 8)
  expect_equal(c(out$conf.low[1L], out$conf.high[1L]), expected)
  expect_equal(c(out$conf.low[2L], out$conf.high[2L]), c(5, 5))
  expect_true(is.na(out$conf.low[3L]))
  expect_true(is.na(out$conf.high[3L]))
  expect_match(out$interval_message[3L], "fewer than two")
  custom <- data.frame(term = c("p", "p"), value = c(2, 6))
  custom_out <- e$phase18_bootstrap_percentile_intervals(custom,
    parameter = "term", estimate = "value", status = NULL)
  expect_identical(custom_out$parameter, "p")
  expect_identical(custom_out$n_bootstrap, 2L)
  custom$term <- "deparse.level"
  expect_identical(e$phase18_bootstrap_percentile_intervals(custom,
    parameter = "term", estimate = "value", status = NULL)$parameter, "deparse.level")
})

test_that("wave10b bootstrap intervals ignore missing and unused parameter groups", {
  e <- wave10b_sim_env()
  intervals <- e$phase18_bootstrap_percentile_intervals
  x <- data.frame(
    parameter = factor(c("mu", "mu", "failed", NA, ""),
                       levels = c("unused", "failed", "mu", "")),
    estimate = c(2, 4, 99, 99, 99),
    status = factor(c("ok", "ok", "error", "ok", "ok")),
    optional = NA_real_
  )
  out <- intervals(x)
  expect_identical(as.character(out$parameter), "mu")
  expect_identical(out$n_bootstrap, 2L)
  expect_identical(out$interval_status, "ok")
  x$parameter <- c(1, 1, 2, NaN, NA_real_)
  out <- intervals(x)
  expect_identical(as.character(out$parameter), "1")
  expect_identical(out$n_bootstrap, 2L)
})

test_that("wave10b bootstrap interval failures are typed and validation is strict", {
  e <- wave10b_sim_env()
  intervals <- e$phase18_bootstrap_percentile_intervals
  x <- data.frame(parameter = c("a", "a"), estimate = c(NA_real_, Inf),
                  status = c("error", NA_character_))
  empty <- intervals(x)
  expect_identical(empty, e$phase18_empty_bootstrap_intervals("parameter"))
  x$status <- "ok"
  out <- intervals(x)
  expect_identical(out$n_bootstrap, 0L)
  expect_identical(out$interval_status, "failed")
  expect_identical(out$conf.low, NA_real_)
  x$estimate <- NA
  expect_identical(intervals(x)$n_bootstrap, 0L)
  for (level in list(0, 1, -1, 2, Inf, NaN, NA_real_, numeric(),
                     c(0.5, 0.9), "0.5", matrix(0.5))) {
    expect_error(intervals(x, conf.level = level), "conf.level")
  }
  for (column in list("", NA_character_, character(), 1, c("a", "b"))) {
    expect_error(intervals(x, parameter = column), "parameter")
    expect_error(intervals(x, estimate = column), "estimate")
    expect_error(intervals(x, status = column), "status")
  }
  expect_error(intervals(x[0, ]), "non-empty")
  expect_error(intervals(x[, -2L]), "estimate")
  expect_error(intervals(x, estimate = "parameter"), "distinct")
  duplicate <- x
  duplicate$extra <- 1
  names(duplicate)[4L] <- "estimate"
  expect_error(intervals(duplicate), "distinct")
  x$estimate <- factor(c("10", "20"))
  expect_error(intervals(x), "numeric")
  x$estimate <- I(matrix(1:4, nrow = 2L))
  expect_error(intervals(x), "atomic")
})

test_that("wave10b mock simulation delegates to plain lm without global S3 changes", {
  e <- wave10b_sim_env()
  fit <- wave10b_fit()
  plain <- fit
  class(plain) <- "lm"
  wave10b_preserve_rng(function() {
    actual <- eval(quote(stats::simulate(fit, nsim = 2L, seed = 81L)),
                   envir = list(fit = fit), enclos = e)
    expected <- stats::simulate(plain, nsim = 2L, seed = 81L)
    expect_identical(actual, expected)
    expect_identical(dim(actual), c(6L, 2L))
  })
})

test_that("wave10b serial parametric bootstrap restores RNG and reports refit errors", {
  e <- wave10b_sim_env()
  fit <- wave10b_fit()
  bootstrap <- e$phase18_parametric_bootstrap
  statistic <- function(x) c(mu = mean(x), jitter = stats::runif(1L))
  wave10b_preserve_rng(function() {
    set.seed(371L)
    before <- get(".Random.seed", envir = .GlobalEnv)
    a <- bootstrap(fit, statistic, wave10b_refit, nsim = 3L, seed = 123L, cores = 4L)
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    set.seed(372L)
    b <- bootstrap(fit, statistic, wave10b_refit, nsim = 3L, seed = 123L, cores = 4L)
    expect_identical(a, b)
    expect_equal(nrow(a), 6L)
    expect_identical(a$bootstrap, rep(1:3, each = 2L))
    expect_true(all(a$status == "ok"))
    expect_true(all(a$bootstrap_backend == "none"))
    expect_true(all(a$bootstrap_cores == 1L))
    expect_true(all(a$bootstrap_requested_cores == 4L))
    before <- get(".Random.seed", envir = .GlobalEnv)
    failed <- bootstrap(fit, statistic, function(...) {
      stats::runif(1L)
      stop("refit failed")
    }, nsim = 2L, seed = 42L)
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    expect_identical(failed$status, rep("error", 2L))
    expect_true(all(is.na(failed$estimate)))
    expect_equal(nrow(e$phase18_bootstrap_percentile_intervals(failed)), 0L)
    rm(list = ".Random.seed", envir = .GlobalEnv)
    result <- bootstrap(fit, statistic, wave10b_refit, nsim = 2L, seed = 123L)
    absent <- !exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_true(absent)
    expect_equal(nrow(result), 4L)
  })
  for (value in list(0, -1, 1.5, Inf, NA_real_, NaN, 1:2, "2", matrix(1),
                     .Machine$integer.max + 1)) {
    expect_error(bootstrap(fit, statistic, wave10b_refit, nsim = value), "nsim")
    expect_error(bootstrap(fit, statistic, wave10b_refit, nsim = 2L, seed = value), "seed")
  }
  expect_error(bootstrap(list(), statistic, wave10b_refit), "fit")
  expect_error(bootstrap(fit, 1, wave10b_refit), "statistic_fun")
  expect_error(bootstrap(fit, statistic, NULL), "refit_fun")
})

test_that("wave10b bootstrap interval columns handle disabled and all-failed runs", {
  e <- wave10b_interval_env()
  columns <- e$phase18_bootstrap_interval_columns
  summary <- data.frame(parameter = c("mu", "unmatched"), stringsAsFactors = FALSE)
  fit <- wave10b_fit()
  statistic <- function(x) c(mu = mean(x))
  disabled <- columns(summary, NULL, NULL, NULL, nsim = 0L)
  expect_identical(disabled$bootstrap.status, rep("not_requested", 2L))
  expect_identical(disabled$bootstrap.n, c(0L, 0L))
  expect_true(all(is.na(disabled$bootstrap.backend)))
  wave10b_preserve_rng(function() {
    out <- columns(summary, fit, statistic, wave10b_refit, nsim = 3L, seed = 19L)
    expect_identical(out$bootstrap.status, c("ok", "failed"))
    expect_identical(out$bootstrap.n, c(3L, 0L))
    expect_true(is.finite(out$bootstrap.conf.low[1L]))
    expect_true(is.finite(out$bootstrap.conf.high[1L]))
    expect_true(is.na(out$bootstrap.conf.low[2L]))
    expect_identical(out$bootstrap.backend, rep("none", 2L))
    failed <- columns(summary, fit, statistic, function(...) stop("failed"),
                      nsim = 2L, seed = 19L)
    expect_identical(failed$bootstrap.status, rep("failed", 2L))
    expect_identical(failed$bootstrap.n, c(0L, 0L))
    expect_true(all(is.na(failed$bootstrap.conf.low)))
    expect_true(all(failed$bootstrap.message == "no finite bootstrap estimates"))
    single <- columns(summary, fit, statistic, wave10b_refit, nsim = 1L, seed = 19L)
    expect_identical(single$bootstrap.status[1L], "failed")
    expect_identical(single$bootstrap.n[1L], 1L)
    expect_match(single$bootstrap.message[1L], "fewer than two")
  })
  for (value in list(-1, 0.5, Inf, NA_real_, NaN, 1:2, "2", matrix(1),
                     .Machine$integer.max + 1)) {
    expect_error(columns(summary, NULL, NULL, NULL, nsim = value), "nsim")
  }
  for (level in list(0, 1, Inf, NA_real_, c(0.5, 0.9), matrix(0.5))) {
    expect_error(columns(summary, NULL, NULL, NULL, conf.level = level), "conf.level")
  }
  expect_error(columns(summary, NULL, NULL, NULL, seed = Inf), "seed")
  expect_error(columns(summary, NULL, NULL, NULL, cores = 0), "cores")
  expect_error(columns(summary, NULL, NULL, NULL, interval_scale = NA_character_), "interval_scale")
  expect_error(columns(summary[0, , drop = FALSE], NULL, NULL, NULL), "non-empty")
})

test_that("seeded serial refits draw after the responses instead of replaying them", {
  e <- wave10b_sim_env()
  fit <- wave10b_fit()
  refit <- function(fit, simulations, index) {
    c(response = simulations[[index]][1], jitter = stats::runif(1))
  }
  wave10b_preserve_rng(function() {
    model <- fit
    class(model) <- "lm"
    set.seed(72L)
    simulated <- stats::simulate(model, nsim = 3L)
    expected <- as.vector(rbind(as.numeric(simulated[1, ]), stats::runif(3)))
    before <- .Random.seed
    out <- e$phase18_parametric_bootstrap(fit, identity, refit, nsim = 3L, seed = 72L)
    expect_identical(.Random.seed, before)
    expect_identical(out$estimate, expected)
  })
})

test_that("seeded multicore callbacks use a separate stream for each replicate", {
  e <- wave10b_sim_env()
  fit <- wave10b_fit()
  # Simulate workers entering with different RNG states, without forking in CI.
  e$phase18_bootstrap_parallel_plan <- function(...) {
    list(backend = "multicore", requested_cores = 2L, cores = 2L)
  }
  run <- function(arrival_seed) {
    e$phase18_bootstrap_lapply <- function(indices, worker, plan) {
      lapply(indices, function(i) {
        set.seed(arrival_seed)
        worker(i)
      })
    }
    e$phase18_parametric_bootstrap(
      fit, function(x) c(draw = stats::runif(1)), wave10b_refit, nsim = 3L, seed = 81L
    )
  }
  wave10b_preserve_rng(function() {
    a <- run(111L)
    b <- run(222L)
    expect_true(all(a$status == "ok"))
    expect_identical(a$estimate, b$estimate)
    expect_length(unique(a$estimate), 3L)
  })
})
