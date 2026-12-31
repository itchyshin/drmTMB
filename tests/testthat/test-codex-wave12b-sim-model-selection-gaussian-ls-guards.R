wave12b_sim_env <- function() {
  env <- new.env(parent = environment(wave12b_sim_env))
  files <- c(
    "sim/R/sim_registry.R",
    "sim/R/sim_utils.R",
    "sim/dgp/sim_dgp_model_selection.R",
    "sim/fit/sim_summarise_model_selection.R",
    "sim/dgp/sim_dgp_gaussian_ls.R",
    "sim/fit/sim_summarise_gaussian_ls.R"
  )
  for (file in files) {
    path <- system.file(file, package = "drmTMB")
    if (!nzchar(path)) path <- testthat::test_path("../../inst", file)
    sys.source(path, envir = env)
  }
  env
}

wave12b_record <- function(candidate = "Gaussian", aic = 12, bic = 14) {
  list(candidate = candidate, status = "ok", fit = NULL,
       aic = aic, bic = bic, logLik = -4, df = 2, nobs = 20L,
       converged = TRUE, pdHess = TRUE, elapsed = 0.01,
       warnings = character(), error = NA_character_)
}

wave12b_truth <- function() {
  list(surface = "model_selection", scenario = "normal_tail",
       candidate_set = "gaussian_student", selection_target = "Gaussian",
       response_family = "gaussian")
}

wave12b_gaussian_truth <- function() {
  list(surface = "gaussian_ls", beta_mu = c("(Intercept)" = 0.25, x = 0.6),
       beta_sigma = c("(Intercept)" = -0.3, z = 0.35), n = 8L,
       collinearity = 0)
}

wave12b_lm <- function() {
  dat <- data.frame(x = 1:8, z = c(0, 1, 0, 1, 0, 1, 0, 1),
                    y = c(1, 3, 2, 5, 4, 8, 7, 10))
  fit <- stats::lm(y ~ x + z, data = dat)
  fit$opt <- list(convergence = 0L)
  fit$sdr <- list(pdHess = TRUE)
  fit
}

wave12b_replace <- function(x, key, value) {
  x[[key]] <- value
  x
}

test_that("wave12b model-selection conditions preserve the complete design", {
  e <- wave12b_sim_env()
  conditions <- e$phase18_model_selection_conditions(12L, 15L)
  expect_equal(nrow(conditions), 6L)
  expect_identical(conditions$cell_id, sprintf("model_selection_%03d", 1:6))
  expect_identical(conditions$n, c(12L, 12L, 15L, 15L, 12L, 12L))
  expect_identical(conditions$selection_target,
                   c("Gaussian", "Student-t", "NB2", "ZINB2", "sigma ~ 1", "sigma ~ x"))
  expect_true(all(is.na(conditions$beta_mu_x[3:4])))
  expect_true(all(is.infinite(conditions$student_nu[c(1, 5, 6)])))
  expect_equal(conditions$zi_prob, c(0, 0, 0, 0.28, 0, 0))
  expect_equal(conditions$sigma_slope[6], 0.45)
  expect_identical(names(conditions)[1], "cell_id")
  for (i in seq_len(nrow(conditions))) {
    args <- as.list(conditions[i, -1L, drop = FALSE])
    row <- do.call(e$phase18_model_selection_condition_row, args)
    expect_equal(nrow(row), 1L)
    expect_identical(row$scenario, conditions$scenario[i])
  }
})

test_that("wave12b model-selection design rejects malformed scalars and domains", {
  e <- wave12b_sim_env()
  conditions <- e$phase18_model_selection_conditions
  for (bad in list(0, -1, 1.5, NA_real_, NaN, Inf, -Inf, TRUE, "2", 1:2,
                   numeric(), matrix(2), .Machine$integer.max + 1)) {
    expect_error(conditions(n_continuous = bad), "n_continuous")
    expect_error(conditions(n_count = bad), "n_count")
  }
  for (key in c("beta_mu_intercept", "beta_mu_x", "beta_sigma_intercept",
                "sigma_slope", "count_intercept", "count_slope")) {
    for (bad in list(TRUE, "0", Inf, NA_real_, c(1, 2))) {
      expect_error(do.call(conditions, setNames(list(bad), key)), key)
    }
  }
  for (bad in list(0, -1, Inf, NA_real_, TRUE, "1", 1:2)) {
    expect_error(conditions(count_sigma = bad), "count_sigma")
  }
  for (bad in list(2, -Inf, Inf, NA_real_, NaN, TRUE, c(3, 4))) {
    expect_error(conditions(student_nu = bad), "student_nu")
  }
  for (bad in list(-0.1, 1, Inf, NA_real_, TRUE, "0", c(0, 0.5))) {
    expect_error(conditions(zi_prob = bad), "zi_prob")
  }
  expect_equal(conditions(zi_prob = 0)$zi_prob[4], 0)
  args <- as.list(conditions()[1L, -1L, drop = FALSE])
  for (key in c("scenario", "candidate_set", "selection_target", "response_family")) {
    for (bad in list("unknown", NA_character_, "", TRUE, c("a", "b"))) {
      expect_error(do.call(e$phase18_model_selection_condition_row,
                           wave12b_replace(args, key, bad)), key)
    }
  }
  expect_error(do.call(e$phase18_model_selection_condition_row,
                       wave12b_replace(args, "selection_target", "Student-t")),
               "inconsistent")
  expect_error(do.call(e$phase18_model_selection_condition_row,
                       wave12b_replace(args, "count_sigma", NaN)), "count_sigma")
})

test_that("wave12b registry cells and repeatable draws retain inactive sentinels", {
  e <- wave12b_sim_env()
  conditions <- e$phase18_model_selection_conditions(10L, 11L)
  registry <- e$phase18_cell_registry("model_selection", conditions, 2L, 371L)
  expect_equal(sum(names(registry$cells) == "cell_id"), 2L)
  expect_equal(nrow(registry$seeds), 12L)
  for (i in 1:6) {
    cell <- registry$cells[i, , drop = FALSE]
    # Force the original duplicate spelling even on R versions that repair it.
    names(cell) <- names(registry$cells)
    d <- e$phase18_dgp_model_selection_cell(cell, 17L, conditions$cell_id[i], 1L)
    expect_identical(d, e$phase18_dgp_model_selection_cell(
      cell, 17L, conditions$cell_id[i], 1L))
    expect_equal(nrow(d), conditions$n[i])
    expect_true(all(d$replicate == 1L))
    expect_true(all(d$cell_id == conditions$cell_id[i]))
    expect_identical(attr(d, "truth")$scenario, conditions$scenario[i])
    expect_true(all(is.finite(d$mu)))
    expect_true(all(is.finite(d$sigma) & d$sigma > 0))
    if (i %in% 3:4) {
      expect_type(d$count, "integer")
      expect_true(all(d$count >= 0L))
      expect_true(all(d$count[d$structural_zero] == 0L))
      expect_true(all(is.na(attr(d, "truth")$beta_mu)))
      expect_true(is.na(attr(d, "truth")$student_nu))
    } else {
      expect_true(all(is.finite(d$y)))
      expect_true(all(is.na(attr(d, "truth")$count_beta)))
      expect_equal(attr(d, "truth")$zi_prob, 0)
    }
  }
})

test_that("wave12b malformed cells cannot be silently coerced or recycled", {
  e <- wave12b_sim_env()
  cells <- e$phase18_model_selection_conditions(8L, 8L)
  cell <- cells[1L, , drop = FALSE]
  draw <- function(x) e$phase18_dgp_model_selection_cell(x, 19L, "a", 1L)
  expect_error(draw(NULL), "cell")
  expect_error(draw(cells), "one-row")
  expect_error(draw(cells[FALSE, ]), "one-row")
  expect_error(draw(cell[setdiff(names(cell), "n")]), "n")
  duplicate <- data.frame(cell, n = 8L, check.names = FALSE)
  expect_error(draw(duplicate), "ambiguous")
  for (key in c("beta_mu_intercept", "beta_mu_x", "sigma_slope", "n")) {
    expect_error(draw(wave12b_replace(cell, key, TRUE)), key)
  }
  expect_error(draw(wave12b_replace(cell, "scenario", "heavy_tail")),
               "inconsistent")
  expect_error(draw(wave12b_replace(cell, "beta_mu_x", list(0.6))), "scalar")
  bad <- cell
  bad$beta_mu_x <- I(matrix(c(1, 2), nrow = 1L))
  expect_error(draw(bad), "scalar")
  expect_error(draw(wave12b_replace(cells[3L, ], "count_sigma", 0)), "count_sigma")
  expect_error(draw(wave12b_replace(cells[2L, ], "student_nu", Inf)), "student_nu")
})

test_that("wave12b direct model-selection draws validate parameters and metadata", {
  e <- wave12b_sim_env()
  args <- list(scenario = "normal_tail", candidate_set = "gaussian_student",
               selection_target = "Gaussian", response_family = "gaussian",
               n = 10L, seed = 91L)
  draw <- function(key, value) {
    do.call(e$phase18_dgp_model_selection, wave12b_replace(args, key, value))
  }
  for (key in c("seed", "n", "replicate")) {
    for (bad in list(FALSE, "2", 0, -1, 2.5, Inf, NaN, 1:2,
                     .Machine$integer.max + 1)) {
      expect_error(draw(key, bad), key)
    }
  }
  expect_error(draw("seed", NA_integer_), "seed")
  expect_error(draw("n", NA_integer_), "n")
  for (bad in list("", "  ", 1L, TRUE, c("a", "b"))) {
    expect_error(draw("cell_id", bad), "cell_id")
  }
  for (key in c("beta_mu", "beta_sigma", "count_beta")) {
    for (bad in list(TRUE, c(TRUE, FALSE), c("a", "b"), c(1, Inf),
                     matrix(1:2), c(x = 1, x = 2), c(a = 1, b = 2))) {
      expect_error(draw(key, bad), key)
    }
  }
  expect_error(draw("student_nu", -Inf), "student_nu")
  expect_error(draw("candidate_set", "bad"), "candidate set")
  expect_error(draw("response_family", "student"), "inconsistent")
  expect_error(draw("beta_sigma", c("(Intercept)" = 1000, x = 0)), "beta_sigma")
  expect_error(draw("beta_sigma", c("(Intercept)" = -1000, x = 0)), "beta_sigma")
  expect_error(draw("zi_prob", 1), "zi_prob")
  d <- do.call(e$phase18_dgp_model_selection, args)
  expect_true(all(is.na(d$cell_id)))
  expect_true(all(is.na(d$replicate)))
  expect_equal(d$mu, 0.25 + 0.6 * d$x)
  expect_equal(d$sigma, rep(exp(-0.35), 10L))
  args <- list(scenario = "nb2_counts", candidate_set = "nb2_zinb2",
               selection_target = "NB2", response_family = "nbinom2",
               n = 8L, seed = 91L)
  expect_error(draw("count_sigma", 1e-250), "count_sigma")
  expect_error(draw("count_beta", c("(Intercept)" = 1000, x = 0)), "count_beta")
  expect_error(draw("count_beta", c("(Intercept)" = -1000, x = 0)), "count_beta")
})

test_that("wave12b Gaussian design and draws retain formulas and RNG isolation", {
  e <- wave12b_sim_env()
  g <- e$phase18_gaussian_ls_conditions()
  expect_equal(nrow(g), 8L)
  expect_type(g$n, "integer")
  expect_identical(names(g), c("n", "sigma_slope", "collinearity",
                               "beta_mu_intercept", "beta_mu_x", "beta_sigma_intercept"))
  expect_equal(e$phase18_gaussian_ls_conditions(8L, -0.2, -0.4)$sigma_slope, -0.2)
  withr::local_seed(122L)
  old <- .Random.seed
  d <- e$phase18_dgp_gaussian_ls(20L, collinearity = 0.4, seed = 55L,
                               cell_id = "g", replicate = 2L)
  expect_identical(.Random.seed, old)
  expect_identical(d, e$phase18_dgp_gaussian_ls(20L, collinearity = 0.4,
                                               seed = 55L, cell_id = "g", replicate = 2L))
  expect_identical(names(d), c("y", "x", "z", "mu", "sigma", "log_sigma",
                              "cell_id", "replicate"))
  expect_equal(d$mu, 0.25 + 0.6 * d$x)
  expect_equal(d$log_sigma, -0.3 + 0.35 * d$z)
  expect_equal(d$sigma, exp(d$log_sigma))
  expect_true(all(is.finite(d$y)))
  expect_equal(attr(d, "truth")$surface, "gaussian_ls")
  expect_equal(attr(d, "truth")$collinearity, 0.4)
  expect_true(all(d$cell_id == "g" & d$replicate == 2L))
  unseeded <- e$phase18_dgp_gaussian_ls(3L)
  expect_equal(nrow(unseeded), 3L)
  expect_true(all(is.na(unseeded$replicate)))
})

test_that("wave12b Gaussian design and draw guards reject invalid values", {
  e <- wave12b_sim_env()
  grid <- e$phase18_gaussian_ls_conditions
  for (bad in list(numeric(), 0, -1, 2.5, TRUE, "3", NA_integer_, NaN, Inf,
                   c(1, -2), matrix(1:2), .Machine$integer.max + 1)) {
    expect_error(grid(n = bad), "n")
  }
  for (bad in list(TRUE, "0", numeric(), c(0, Inf), NA_real_, matrix(1))) {
    expect_error(grid(sigma_slope = bad), "sigma_slope")
  }
  for (bad in list(-1.1, 1.1, NA_real_, Inf, TRUE, "0", numeric())) {
    expect_error(grid(collinearity = bad), "collinearity")
  }
  for (key in c("beta_mu_intercept", "beta_mu_x", "beta_sigma_intercept")) {
    for (bad in list(1:2, NA_real_, -Inf, TRUE, "0")) {
      expect_error(do.call(grid, setNames(list(bad), key)), key)
    }
  }
  draw <- function(key, value) {
    args <- wave12b_replace(list(n = 9L, seed = 9L), key, value)
    do.call(e$phase18_dgp_gaussian_ls, args)
  }
  for (key in c("seed", "replicate", "n")) {
    for (bad in list(TRUE, "3", 0, -1, 0.5, Inf, NaN, 1:2,
                     .Machine$integer.max + 1)) {
      expect_error(draw(key, bad), key)
    }
  }
  expect_error(draw("seed", NA_real_), "seed")
  expect_error(draw("n", NA_real_), "n")
  for (bad in list(1L, FALSE, "", "  ", c("a", "b"))) {
    expect_error(draw("cell_id", bad), "cell_id")
  }
  for (bad in list(1.2, -1.1, NA_real_, Inf, TRUE, c(0, 0.5))) {
    expect_error(draw("collinearity", bad), "collinearity")
  }
  for (key in c("beta_mu", "beta_sigma")) {
    for (bad in list(TRUE, "a", numeric(), 1:3, c(1, NA), c(1, Inf),
                     c(a = 1, b = 2), c(x = 1, x = 2), matrix(1:2))) {
      expect_error(draw(key, bad), key)
    }
  }
  for (intercept in c(-1000, 1000)) {
    expect_error(draw("beta_sigma", c("(Intercept)" = intercept, z = 0)),
                 "beta_sigma")
  }
  expect_error(grid(n = rep(1L, 50000L), sigma_slope = rep(0, 50000L),
                    collinearity = 0), "too large")
})

test_that("wave12b model fitting validates inputs before dispatching any models", {
  e <- wave12b_sim_env()
  cells <- e$phase18_model_selection_conditions(6L, 6L)
  cell <- cells[1L, ]
  data <- data.frame(x = 1:3, y = 2:4)
  fit <- e$phase18_fit_model_selection
  expect_error(fit(data, NULL), "cell")
  expect_error(fit(data, cells), "one-row")
  expect_error(fit(data, data.frame(a = 1)), "candidate_set")
  expect_error(fit(data, data.frame(candidate_set = "other")), "candidate set")
  expect_error(fit(data, wave12b_replace(cell, "scenario", "nb2_counts")), "scenario")
  expect_error(fit(NULL, cell), "data")
  expect_error(fit(data[FALSE, ], cell), "non-empty")
  expect_error(fit(data["x"], cell), "y")
  expect_error(fit(data.frame(x = TRUE, y = 1), cell), "data\\$x")
  expect_error(fit(data.frame(x = 1, y = Inf), cell), "data\\$y")
  expect_error(fit(data.frame(x = 1, count = -1), cells[3L, ]), "count")
  expect_error(fit(data.frame(x = 1, count = 1.5), cells[3L, ]), "count")
  expect_error(fit(data.frame(x = 1, count = TRUE), cells[3L, ]), "count")
  expect_error(fit(data.frame(data, x = 1:3, check.names = FALSE), cell),
               "ambiguous")
  e$phase18_fit_model_selection_candidate <- function(candidate, expr) {
    list(candidate = candidate, expression = expr)
  }
  for (i in c(1L, 3L, 5L)) {
    d <- if (i == 3L) data.frame(x = 1:3, count = 0:2) else data
    registry_cell <- data.frame(cell_id = "external", cells[i, ], check.names = FALSE)
    result <- fit(d, registry_cell)
    expect_equal(length(result), 2L)
    expect_identical(vapply(result, `[[`, character(1), "candidate"),
                     cells$selection_target[i + 0:1])
    expect_true(all(vapply(result, function(x) is.call(x$expression), logical(1))))
  }
})

test_that("wave12b candidate wrapper captures warnings and metric failures", {
  e <- wave12b_sim_env()
  candidate <- e$phase18_fit_model_selection_candidate
  expect_error(candidate("unknown", quote(stop("unused"))), "candidate")
  expect_error(candidate(NA_character_, quote(NULL)), "candidate")
  expect_error(candidate("Gaussian", 1L), "expr")
  expect_error(candidate("Gaussian"), "expr")
  bad <- candidate("Gaussian", quote({
    warning("first")
    warning("first")
    stop("intentional failure")
  }))
  expect_identical(bad$status, "error")
  expect_identical(bad$warnings, "first")
  expect_match(bad$error, "intentional failure")
  expect_false(bad$converged)
  expect_true(is.na(bad$aic))
  expect_true(is.na(bad$nobs))
  expect_identical(candidate("Gaussian", quote(list()))$status, "error")
  expect_identical(candidate("Gaussian", quote(list(a = 1)))$status, "error")
  model <- wave12b_lm()
  ok <- candidate("Gaussian", quote(model))
  expect_identical(ok$status, "ok")
  expect_equal(ok$aic, stats::AIC(model))
  expect_equal(ok$bic, stats::BIC(model))
  expect_equal(ok$logLik, as.numeric(stats::logLik(model)))
  expect_true(ok$converged)
  expect_true(ok$pdHess)
  expect_identical(ok$nobs, stats::nobs(model))
  model$residuals[] <- 0
  broken <- candidate("Gaussian", quote(model))
  expect_identical(broken$status, "error")
  expect_true(is.na(broken$bic))
})

test_that("wave12b candidate records and summary metadata are checked", {
  e <- wave12b_sim_env()
  row <- e$phase18_model_selection_candidate_row
  record <- wave12b_record()
  expect_equal(nrow(row(record)), 1L)
  expect_equal(row(record)$warning_count, 0L)
  expect_error(row(NULL), "record")
  expect_error(row(list()), "record")
  for (key in setdiff(names(record), "fit")) {
    expect_error(row(record[setdiff(names(record), key)]), "record")
  }
  for (key in c("aic", "bic", "logLik", "df", "nobs", "elapsed")) {
    for (bad in list(TRUE, "2", 1:2, matrix(1))) {
      expect_error(row(wave12b_replace(record, key, bad)), key)
    }
  }
  expect_error(row(wave12b_replace(record, "candidate", "bad")), "candidate")
  expect_error(row(wave12b_replace(record, "status", "bad")), "status")
  expect_error(row(wave12b_replace(record, "nobs", 2.5)), "nobs")
  expect_error(row(wave12b_replace(record, "nobs", 0)), "nobs")
  expect_error(row(wave12b_replace(record, "df", -1)), "df")
  expect_error(row(wave12b_replace(record, "elapsed", -1)), "elapsed")
  expect_error(row(wave12b_replace(record, "warnings", NA_character_)), "warnings")
  expect_error(row(wave12b_replace(record, "error", 1L)), "error")
  for (key in c("converged", "pdHess")) {
    expect_error(row(wave12b_replace(record, key, NA)), key)
    expect_error(row(wave12b_replace(record, key, 1)), key)
  }
  for (key in c("aic", "bic", "logLik")) {
    for (bad in c(Inf, -Inf, NaN, NA_real_)) {
      expect_identical(row(wave12b_replace(record, key, bad))[[key]], NA_real_)
    }
  }
  truth <- wave12b_truth()
  summary_fit <- e$phase18_summarise_model_selection_fit
  expect_error(summary_fit(list(), truth), "non-empty")
  expect_error(summary_fit(NULL, truth), "fit")
  expect_error(summary_fit(data.frame(x = 1), truth), "fit")
  expect_error(summary_fit(list(record), list()), "truth")
  expect_error(summary_fit(list(record), data.frame(x = 1)), "truth")
  expect_error(summary_fit(list(record), wave12b_replace(truth, "scenario", "bad")),
               "scenario")
  expect_error(summary_fit(list(record), wave12b_replace(truth, "response_family", "student")),
               "inconsistent")
  expect_error(summary_fit(list(record, record), truth), "distinct")
  expect_error(summary_fit(list(wave12b_record("NB2")), truth), "candidate")
  for (key in c("cell_id", "replicate", "elapsed", "warnings")) {
    args <- list(fit = list(record), truth = truth)
    args[[key]] <- TRUE
    expect_error(do.call(summary_fit, args), key)
  }
  expect_error(summary_fit(list(record), truth, replicate = 1.5), "replicate")
  expect_error(summary_fit(list(record), truth, elapsed = -1), "elapsed")
  expect_error(summary_fit(list(record), truth, cell_id = ""), "cell_id")
  dat <- e$phase18_dgp_model_selection_cell(
    e$phase18_model_selection_conditions(8L, 8L)[1L, ], 7L, "a", 1L)
  out <- summary_fit(list(record, wave12b_record("Student-t", 11, 16)), dat,
                     cell_id = "a", replicate = 1L, warnings = c("a", "b"))
  expect_equal(nrow(out), 2L)
  expect_equal(ncol(out), 30L)
  expect_identical(out$selected_aic, c(FALSE, TRUE))
  expect_identical(out$selected_bic, c(TRUE, FALSE))
  expect_identical(out$outer_warning_count, c(2L, 2L))
  expect_true(all(out$outer_warnings == "a | b"))
})

test_that("wave12b criterion helpers exclude unavailable scores and break ties first", {
  e <- wave12b_sim_env()
  delta <- e$phase18_model_selection_delta
  select <- e$phase18_model_selection_selected
  values <- c(Inf, 2, 2, 4, NA_real_, -Inf, NaN)
  expect_identical(delta(values), c(NA_real_, 0, 0, 2, NA_real_, NA_real_, NA_real_))
  expect_identical(select(values), c(FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE))
  expect_true(all(is.na(delta(c(Inf, NA_real_)))))
  expect_false(any(select(c(Inf, NA_real_))))
  expect_equal(delta(c(-2147483647L, 2147483647L)), c(0, 4294967294))
  expect_error(delta(c(-1e308, 1e308)), "finite numeric range")
  for (bad in list(TRUE, "2", numeric(), list(1), matrix(1))) {
    expect_error(delta(bad), "value")
    expect_error(select(bad), "value")
  }
  rows <- data.frame(candidate = c("Gaussian", "Student-t"),
                     selection_target = "Gaussian", aic = c(1, 1), bic = c(Inf, 2))
  add <- e$phase18_model_selection_add_choices
  expect_identical(add(rows)$selected_aic, c(TRUE, FALSE))
  expect_identical(add(rows)$selected_bic, c(FALSE, TRUE))
  expect_error(add(rows[FALSE, ]), "non-empty")
  expect_error(add(rows[setdiff(names(rows), "aic")]), "aic")
  expect_error(add(wave12b_replace(rows, "bic", TRUE)), "bic")
  expect_error(add(wave12b_replace(rows, "candidate", c("Gaussian", "NB2"))),
               "same candidate set")
  expect_error(add(wave12b_replace(rows, "candidate", "Gaussian")), "distinct")
  expect_error(add(wave12b_replace(rows, "selection_target", c("Gaussian", "Student-t"))),
               "one selection target")
  rows$status <- c("error", "ok")
  expect_identical(add(rows)$selected_aic, c(FALSE, TRUE))
  expect_error(add(wave12b_replace(rows, "status", "broken")), "status")
  mcse <- e$phase18_model_selection_binomial_mcse
  expect_equal(mcse(0.5, 4L), 0.25)
  expect_equal(mcse(0, 4L), 0)
  expect_equal(mcse(1, 4L), 0)
  for (bad in list(-0.1, 1.1, TRUE, "0", NA_real_, Inf, NaN, 1:2)) {
    expect_error(mcse(bad, 2L), "p")
  }
  for (bad in list(0, -1, 1.5, TRUE, "2", NA_real_, Inf, 1:2)) {
    expect_error(mcse(0.5, bad), "n")
  }
})

test_that("wave12b aggregate handles all-failed fits and validates replicate grain", {
  e <- wave12b_sim_env()
  aggregate <- e$phase18_summarise_model_selection_choices
  summarise <- e$phase18_summarise_model_selection_fit
  truth <- wave12b_truth()
  records <- list(wave12b_record(), wave12b_record("Student-t", 16, 18))
  one <- summarise(records, truth, replicate = 1L)
  records[[1L]]$aic <- 20
  records[[1L]]$bic <- 22
  records[[2L]]$warnings <- "warning"
  records[[2L]]$pdHess <- FALSE
  two <- summarise(records, truth, replicate = 2L)
  replicates <- rbind(one, two)
  result <- aggregate(replicates)
  expect_equal(nrow(result), 1L)
  expect_equal(result$n_replicate, 2L)
  expect_equal(result$aic_truth_selection_rate, 0.5)
  expect_equal(result$bic_truth_selection_rate, 0.5)
  expect_equal(result$aic_truth_selection_mcse, sqrt(0.5 * 0.5 / 2))
  expect_equal(result$candidate_warning_rate, 0.25)
  expect_equal(result$candidate_pdHess_rate, 0.75)
  expect_equal(result$mean_delta_aic_truth, 2)
  failed <- lapply(c("Gaussian", "Student-t"), function(candidate) {
    e$phase18_fit_model_selection_candidate(candidate, quote(stop("failed")))
  })
  failed_rows <- summarise(failed, truth, replicate = 3L)
  expect_false(any(failed_rows$selected_aic))
  expect_false(any(failed_rows$selected_bic))
  expect_true(all(is.na(failed_rows$delta_aic)))
  failed_summary <- aggregate(failed_rows)
  expect_identical(failed_summary$mean_delta_aic_truth, NA_real_)
  expect_identical(failed_summary$mean_delta_bic_truth, NA_real_)
  expect_equal(failed_summary$aic_truth_selection_rate, 0)
  expect_equal(failed_summary$candidate_convergence_rate, 0)
  expect_equal(aggregate(rbind(replicates, failed_rows))$n_replicate, 3L)
  expect_error(aggregate(NULL), "non-empty")
  expect_error(aggregate(replicates[FALSE, ]), "non-empty")
  for (key in c("scenario", "candidate_set", "selection_target", "candidate",
                "replicate", "selected_aic", "selected_bic", "truth_selected_aic",
                "truth_selected_bic", "delta_aic", "delta_bic", "converged",
                "pdHess", "warning_count")) {
    expect_error(aggregate(replicates[setdiff(names(replicates), key)]), key)
  }
  for (key in c("scenario", "candidate_set", "selection_target", "candidate")) {
    expect_error(aggregate(wave12b_replace(replicates, key, "unknown")), key)
  }
  for (key in c("selected_aic", "selected_bic", "truth_selected_aic",
                "truth_selected_bic", "converged", "pdHess")) {
    expect_error(aggregate(wave12b_replace(replicates, key, NA)), key)
    expect_error(aggregate(wave12b_replace(replicates, key, 1L)), key)
  }
  for (key in c("replicate", "warning_count")) {
    for (bad in list(-1, 1.5, TRUE, NA_real_, Inf)) {
      expect_error(aggregate(wave12b_replace(replicates, key, bad)), key)
    }
  }
  for (key in c("delta_aic", "delta_bic")) {
    for (bad in list(-1, Inf, NaN, TRUE)) {
      expect_error(aggregate(wave12b_replace(replicates, key, bad)), key)
    }
  }
  expect_error(aggregate(rbind(one, one)), "duplicate")
  expect_error(aggregate(one[2L, , drop = FALSE]), "selection-target")
  expect_error(aggregate(wave12b_replace(one, "truth_selected_aic", FALSE)),
               "truth_selected_aic")
  expect_error(aggregate(wave12b_replace(one, "delta_aic", 1)), "zero")
  bad <- one
  bad$selected_aic <- FALSE
  bad$truth_selected_aic <- FALSE
  expect_error(aggregate(bad), "exactly one")
  bad <- data.frame(one, candidate = one$candidate, check.names = FALSE)
  expect_error(aggregate(bad), "ambiguous")
  duplicate_ids <- data.frame(one, cell_id = "external", check.names = FALSE)
  expect_equal(aggregate(duplicate_ids)$n_replicate, 1L)
})

test_that("wave12b Gaussian fit summary preserves parameter order and missing estimates", {
  e <- wave12b_sim_env()
  fit <- wave12b_lm()
  truth <- wave12b_gaussian_truth()
  summarise <- e$phase18_summarise_gaussian_ls_fit
  out <- summarise(fit, truth, "g", 1L, 0.1, c("a", "b"))
  expect_identical(names(out), c("surface", "cell_id", "replicate", "parameter",
                                "truth", "estimate", "std.error", "error",
                                "converged", "pdHess", "nobs", "elapsed",
                                "warning_count", "warnings"))
  expect_identical(out$parameter, c("mu:(Intercept)", "mu:x",
                                    "sigma:(Intercept)", "sigma:z"))
  expect_equal(out$truth, c(0.25, 0.6, -0.3, 0.35))
  expect_equal(out$estimate, unname(stats::coef(fit)[c(1L, 2L, 1L, 3L)]))
  expect_equal(out$error, out$estimate - out$truth)
  expect_true(all(out$converged & out$pdHess))
  expect_true(all(out$nobs == 8L))
  expect_true(all(out$warning_count == 2L))
  expect_true(all(out$warnings == "a | b"))
  expect_true(all(is.na(out$std.error)))
  data <- e$phase18_dgp_gaussian_ls(8L, seed = 12L)
  expect_equal(summarise(fit, data)$truth, out$truth)
  fit$coefficients["x"] <- Inf
  fit$coefficients["z"] <- NaN
  unavailable <- summarise(fit, truth)
  expect_true(all(is.na(unavailable$estimate[c(2L, 4L)])))
  expect_true(all(is.na(unavailable$error[c(2L, 4L)])))
  fit$coefficients <- fit$coefficients[1L]
  missing <- summarise(fit, truth)
  expect_identical(missing$parameter, out$parameter)
  expect_true(all(is.na(missing$estimate[c(2L, 4L)])))
  fit$opt <- NULL
  fit$sdr <- NULL
  unavailable <- summarise(fit, truth)
  expect_false(any(unavailable$converged))
  expect_false(any(unavailable$pdHess))
})

test_that("wave12b Gaussian fit summary checks truth, fit and outer metadata", {
  e <- wave12b_sim_env()
  fit <- wave12b_lm()
  truth <- wave12b_gaussian_truth()
  summarise <- e$phase18_summarise_gaussian_ls_fit
  for (bad in list(NULL, list(), 1, data.frame(a = 1))) {
    expect_error(summarise(bad, truth), "fit")
  }
  for (bad in list(NULL, list(), data.frame(x = 1), wave12b_truth())) {
    expect_error(summarise(fit, bad), "truth")
  }
  for (key in c("beta_mu", "beta_sigma")) {
    for (bad in list(c(1, 2), c(a = 1, b = 2), c(x = 1, x = 2),
                     c("(Intercept)" = 1, x = Inf), TRUE, matrix(1:2))) {
      expect_error(summarise(fit, wave12b_replace(truth, key, bad)), key)
    }
  }
  expect_error(summarise(fit, wave12b_replace(truth, "n", 2.5)), "truth\\$n")
  expect_error(summarise(fit, wave12b_replace(truth, "collinearity", 1.1)),
               "collinearity")
  for (bad in list(TRUE, "", "  ", 1:2, c("a", "b"))) {
    expect_error(summarise(fit, truth, cell_id = bad), "cell_id")
  }
  for (bad in list(TRUE, "2", 0, -1, 1.5, Inf, NaN, 1:2)) {
    expect_error(summarise(fit, truth, replicate = bad), "replicate")
  }
  for (bad in list(TRUE, "2", -1, Inf, NaN, 1:2)) {
    expect_error(summarise(fit, truth, elapsed = bad), "elapsed")
  }
  for (bad in list(TRUE, 1L, NA_character_, list("warning"), matrix("a"))) {
    expect_error(summarise(fit, truth, warnings = bad), "warnings")
  }
  expect_error(summarise(list(a = 1), truth), "coefficients")
  fit$coefficients <- c("(Intercept)" = "0", x = "1")
  expect_error(summarise(fit, truth), "numeric vector")
  fit <- wave12b_lm()
  fit$residuals <- numeric()
  expect_error(summarise(fit, truth), "nobs")
  expect_error(e$phase18_gls_estimates(fit, "nu", "x"), "dpar")
  expect_error(e$phase18_gls_estimates(fit, "mu", c("x", "x")), "expected")
})

test_that("wave12b Gaussian SE extraction matches rows and normalizes invalid SEs", {
  e <- wave12b_sim_env()
  se <- e$phase18_gaussian_ls_fixed_effect_se
  fit <- list(mock = TRUE)
  parameters <- c("mu:(Intercept)", "mu:x", "sigma:(Intercept)", "sigma:z")
  for (bad in list(NULL, list(), TRUE, data.frame(x = 1))) {
    expect_error(se(bad, parameters), "fit")
  }
  for (bad in list(character(), NA_character_, "", "  ", c("x", "x"),
                   TRUE, 1L, matrix("x"))) {
    expect_error(se(fit, bad), "parameter")
  }
  e$summary <- function(object) stop("Hessian unavailable")
  missing <- se(fit, parameters)
  expect_identical(names(missing), parameters)
  expect_type(missing, "double")
  expect_true(all(is.na(missing)))
  e$summary <- function(object) list(coefficients = data.frame(estimate = 1))
  expect_true(all(is.na(se(fit, parameters))))
  e$summary <- function(object) list(coefficients = data.frame(std_error = numeric()))
  expect_true(all(is.na(se(fit, parameters))))
  table <- data.frame(std_error = c(0.4, 0.1, 0.2),
                      row.names = parameters[c(4L, 1L, 2L)])
  e$summary <- function(object) list(coefficients = table)
  expect_equal(unname(se(fit, parameters)), c(0.1, 0.2, NA_real_, 0.4))
  table <- data.frame(std_error = c(-1, Inf, NaN, 0), row.names = parameters)
  expect_identical(unname(se(fit, parameters)), c(NA_real_, NA_real_, NA_real_, 0))
  table$std_error <- rep("0.1", 4L)
  expect_error(se(fit, parameters), "std_error")
  table <- data.frame(std_error = 1:4, std_error = 1:4,
                      row.names = parameters, check.names = FALSE)
  expect_error(se(fit, parameters), "ambiguous")
})
