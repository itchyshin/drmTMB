wave10b_uncertainty <- new.env(parent = baseenv())
sys.source(
  system.file("sim/R/sim_uncertainty.R", package = "drmTMB", mustWork = TRUE),
  envir = wave10b_uncertainty
)
# The simulation script normally runs with the standard stats package attached.
wave10b_uncertainty$setNames <- stats::setNames

wave10b_profile_data <- function() {
  x <- data.frame(
    parm = c("a", "a"), level = c(0.95, 0.95),
    profile_value = c(-1, 1), delta_deviance = c(1, 1),
    estimate = c(0, 0), conf.low = c(-2, -2), conf.high = c(2, 2),
    conf.status = c("profile", "profile"), stringsAsFactors = FALSE
  )
  class(x) <- c("profile.drmTMB", "data.frame")
  x
}

wave10b_summary <- function() {
  data.frame(
    parameter = c("a", "a", "b", "b"),
    estimate = c(0, 0.5, -0.5, 0.25),
    std.error = c(0.1, 0.2, 0, 0.15),
    truth = c(0, 0.5, -0.5, 0.25),
    stringsAsFactors = FALSE
  )
}

test_that("profile whole-number validators reject overflow without coercion warnings", {
  validators <- list(
    drmTMB:::validate_profile_maxit,
    drmTMB:::validate_profile_endpoint_max_eval,
    drmTMB:::validate_bootstrap_replicates,
    function(x) drmTMB:::resolve_parallel_workers(x, "cluster")
  )
  bad <- list(NA_real_, NaN, Inf, -Inf, -1, 0, 1.5, numeric(), c(1, 2),
              TRUE, "1", matrix(1), .Machine$integer.max + 1, 1e100)
  for (validate in validators) {
    expect_identical(validate(3), 3L)
    expect_identical(validate(.Machine$integer.max), .Machine$integer.max)
    for (x in bad) {
      expect_warning(expect_error(validate(x), "positive whole number"), NA)
    }
  }
  expect_null(drmTMB:::validate_profile_maxit(NULL))
  expect_null(drmTMB:::validate_profile_endpoint_max_eval(NULL))
  expect_error(drmTMB:::validate_bootstrap_replicates(NULL), "positive whole number")
  expect_identical(drmTMB:::resolve_parallel_workers(NULL, "none"), 1L)
})

test_that("profile precision controls retain defaults, overrides and duplicate detection", {
  args <- drmTMB:::profile_precision_args
  expect_identical(args(dots = list()), list())
  expect_identical(args("fast", list()), list(ystep = 0.5, ytol = 2))
  expect_identical(args("fast", list(ystep = 0.2, ytol = 4)), list(ystep = 0.2, ytol = 4))
  expect_identical(args("default", list(), 7L), list(maxit = 7L))
  expect_identical(args("default", list(), 200), list(maxit = 200))
  expect_identical(args("default", list(maxit = 200)), list(maxit = 200))
  expect_identical(args("default", list(), NULL), list())
  expect_identical(args("default", list(maxit = NULL)), list(maxit = NULL))
  expect_error(args("fast", list(maxit = 3L), 4L), "supplied twice")
  expect_error(args("fast", list(), Inf), "positive whole number")
  expect_error(args("default", list(maxit = -1)), "maxit|positive whole number")
})

test_that("profile transformations distinguish parameter guards and scalar transformation names", {
  guard <- drmTMB:::profile_correlation_guard
  transform <- drmTMB:::profile_transform_values
  expect_identical(guard(NULL), guard(NA_character_))
  expect_identical(guard(character()), guard("other"))
  expect_identical(guard(factor("eta_cor_phylo")), guard("eta_cor_phylo"))
  values <- c(-Inf, -2, 0, 2, Inf, NA_real_)
  target <- list(transformation = "tanh", tmb_parameter = "eta_cor_phylo")
  result <- transform(values, target)
  expect_equal(result, guard("eta_cor_phylo") * tanh(values))
  expect_true(all(abs(result[1:5]) <= 1))
  expect_true(is.na(result[6]))
  expect_identical(transform(values, list(transformation = "linear_predictor")), values)
  expect_identical(transform(values, list(transformation = "unknown")), values)
  expect_equal(transform(0:2, list(transformation = factor("exp"))), exp(0:2))
  expect_equal(transform(0:2, list(transformation = "plogis")), stats::plogis(0:2))
  for (bad in list(NULL, NA_character_, "", 1L, TRUE, c("exp", "tanh"),
                   matrix("exp"), structure(factor("exp"), dim = c(1L, 1L)))) {
    expect_error(transform(1, list(transformation = bad)), "transformation")
  }
})

test_that("profile plotting validates scalar flags, numeric columns and levels", {
  check <- drmTMB:::validate_profile_plot_data
  x <- wave10b_profile_data()
  expect_identical(check(x), x)
  x$conf.low[1] <- NA_real_
  x$conf.high[1] <- Inf
  expect_identical(check(x), x)
  expect_error(check(data.frame()), "profile.drmTMB")
  bad <- x
  bad$estimate <- NULL
  expect_error(check(bad), "missing profile column")
  bad <- x
  bad$estimate <- as.character(bad$estimate)
  expect_error(check(bad), "numeric")
  bad <- x
  bad$estimate <- matrix(c(0, 0), ncol = 1)
  expect_error(check(bad), "numeric")
  for (level in c(NA_real_, NaN, Inf, -Inf, 0, 1, 1.1)) {
    bad <- x
    bad$level[1] <- level
    expect_error(check(bad), "level")
  }
  flag <- drmTMB:::validate_profile_plot_flag
  expect_identical(flag(TRUE, "show"), TRUE)
  expect_identical(flag(FALSE, "show"), FALSE)
  for (bad in list(NA, 1, NULL, logical(), c(TRUE, FALSE), matrix(TRUE))) {
    expect_error(flag(bad, "show"), "single")
  }
})

test_that("interval method validation preserves defaults and partial matching", {
  method <- function(x) drmTMB:::validate_interval_method(x, c("wald", "profile"), "confint")
  expect_identical(method("WALD"), "wald")
  expect_identical(method("prof"), "profile")
  expect_identical(method(c("wald", "profile")), "wald")
  expect_error(method("bootstrap"), "not implemented")
  expect_error(method("other"), "must be one of")
  expect_error(method(c("wald", "other")), "single character")
  for (bad in list(NA_character_, NULL, character(), 1L, "", matrix("wald"))) {
    expect_error(method(bad), "non-missing character")
  }
})

test_that("bootstrap plans validate tasks and workers without starting workers", {
  plan <- drmTMB:::bootstrap_parallel_plan
  expect_identical(plan(5L, "none", 4L), list(backend = "none", workers = 1L))
  expect_identical(plan(200, "none", NULL), list(backend = "none", workers = 1L))
  expect_identical(plan(200, "cluster", 2), plan(200L, "cluster", 2L))
  expect_identical(plan(3L, "cluster", 9L), list(backend = "cluster", workers = 3L))
  expect_identical(plan(100L, "cluster", 15L)$workers, 10L)
  expect_identical(plan(4L, c(named = "none"), 3L)$workers, 1L)
  expect_identical(drmTMB:::profile_parallel_plan(2L, "cluster", 4L)$workers, 2L)
  for (bad in list(0, -1, NA_real_, Inf, 1.1, c(1, 2), 1e50)) {
    expect_error(plan(bad, "cluster", 2L), "positive whole number")
    expect_error(plan(2L, "none", bad), "workers")
  }
  for (bad in list(NULL, NA_character_, TRUE, "other", c("none", "cluster"), matrix("none"))) {
    expect_error(plan(2L, bad, 1L), "parallel")
  }
  if (.Platform$OS.type == "windows") {
    expect_error(plan(3L, "multicore", 2L), "Windows")
  } else {
    expect_identical(plan(3L, "multicore", 2L)$workers, 2L)
  }
  expect_identical(drmTMB:::bootstrap_seed_label(NULL), NA_character_)
  expect_identical(drmTMB:::bootstrap_seed_label(12L), "12")
  expect_identical(drmTMB:::bootstrap_seed_label(c(1L, 2L)), "1,2")
})

test_that("finite MCSE inputs retain ordinary formulas and stable extreme scales", {
  u <- wave10b_uncertainty
  x <- c(-2, 0, 1, 3)
  expected <- stats::sd(x^2) / sqrt(length(x)) / (2 * sqrt(mean(x^2)))
  expect_equal(u$phase18_mcse_mean(x), stats::sd(x) / sqrt(length(x)))
  expect_equal(u$phase18_mcse_rmse(x), expected)
  expect_identical(u$phase18_mcse_mean(1), NA_real_)
  expect_identical(u$phase18_mcse_rmse(1), NA_real_)
  expect_identical(u$phase18_mcse_rmse(c(0, 0)), 0)
  expect_equal(u$phase18_mcse_mean(c(-1e300, 1e300)) / 1e300, 1)
  for (scale in c(1e-200, 1e200)) {
    expect_equal(u$phase18_mcse_rmse(x * scale) / scale, expected)
    expect_equal(u$phase18_mcse_mean(x * scale) / scale, stats::sd(x) / 2)
  }
  for (bad in list(numeric(), NA_real_, Inf, NaN, c(1, -Inf), "1", TRUE, matrix(1:4, 2))) {
    expect_error(u$phase18_mcse_mean(bad), "finite numeric vector")
    expect_error(u$phase18_mcse_rmse(bad), "finite numeric vector")
  }
  expect_equal(u$phase18_mcse_proportion(c(TRUE, FALSE)), sqrt(0.25 / 2))
  expect_equal(u$phase18_mcse_proportion(TRUE), 0)
  for (bad in list(logical(), c(TRUE, NA), 1, matrix(TRUE))) {
    expect_error(u$phase18_mcse_proportion(bad), "logical vector")
  }
})

test_that("aggregate MCSE retains missing grouping keys and separates dotted labels", {
  u <- wave10b_uncertainty
  x <- data.frame(surface = c("a.b", "a", NA, "NA", "a.b"),
                  parameter = c("c", "b.c", "c", "c", "c"),
                  error = c(1, 2, 3, 4, -1), stringsAsFactors = FALSE)
  out <- u$phase18_aggregate_error_mcse(x)
  expect_equal(nrow(out), 4L)
  expect_equal(sum(out$n_replicate), nrow(x))
  expect_equal(sum(is.na(out$surface)), 1L)
  expect_equal(out$bias_mcse[out$n_replicate == 2L], 1)
  expect_true(all(is.na(out$rmse_mcse[out$n_replicate == 1L])))
  expect_error(u$phase18_aggregate_error_mcse(x, c("surface", "surface")), "by")
  expect_error(u$phase18_aggregate_error_mcse(x, NA_character_), "by")
  expect_error(u$phase18_aggregate_error_mcse(x, "missing"), "must exist")
  expect_error(u$phase18_aggregate_error_mcse(x[0, ]), "non-empty")
  x$error <- factor(x$error)
  expect_error(u$phase18_aggregate_error_mcse(x), "finite numeric vector")
})

test_that("Wald intervals reject malformed controls and flag invalid rows", {
  u <- wave10b_uncertainty
  x <- wave10b_summary()
  wald <- u$phase18_add_wald_intervals
  fisher <- u$phase18_add_correlation_fisher_z_intervals
  out <- wald(x)
  expect_equal(out$conf.low, x$estimate - stats::qnorm(0.975) * x$std.error)
  expect_equal(out$conf.high, x$estimate + stats::qnorm(0.975) * x$std.error)
  expect_true(all(out$interval_status == "ok"))
  expect_equal(out$conf.low[3], out$conf.high[3])
  for (fun in list(wald, fisher)) {
    for (level in list(0, 1, -1, NA_real_, NaN, Inf, numeric(), c(0.8, 0.9), matrix(0.95))) {
      expect_error(fun(x, conf.level = level), "conf.level")
    }
    expect_error(fun(x, lower = "a", upper = "a"), "distinct")
    expect_error(fun(x, lower = NA_character_), "column names")
    expect_error(fun(x, upper = "estimate"), "overwrite")
    expect_error(fun(x, estimate = c("estimate", "truth")), "column names")
    expect_error(fun(x, std.error = "missing"), "must contain")
    malformed <- x
    malformed$std.error <- factor(malformed$std.error)
    expect_error(fun(malformed), "numeric vector")
    expect_error(fun(x[0, ]), "non-empty")
  }
  expect_error(wald(x, interval_scale = NA_character_), "interval_scale")
  expect_error(wald(x, interval_scale = c("public", NA, "a", "b")), "interval_scale")
  x$estimate <- c(Inf, NA, 1, 1)
  x$std.error <- c(1, 1, -1, Inf)
  failed <- wald(x)
  expect_true(all(failed$interval_status == "failed"))
  expect_true(all(is.na(failed$conf.low) & is.na(failed$conf.high)))
  x <- wave10b_summary()
  x$std.error[1] <- .Machine$double.xmax
  extreme <- wald(x)
  expect_identical(extreme$interval_status[1], "failed")
  expect_true(is.na(extreme$conf.low[1]) && is.na(extreme$conf.high[1]))
  near_one <- wald(wave10b_summary(), conf.level = 1 - .Machine$double.eps / 2)
  expect_true(all(is.finite(near_one$conf.low)))
  expect_true(all(is.finite(near_one$conf.high)))
})

test_that("interval critical values retain precision at both confidence boundaries", {
  u <- wave10b_uncertainty
  x <- data.frame(parameter = "rho", estimate = 0, std.error = 1)
  for (level in c(1e-20, 1e-12, 1e-6)) {
    expected <- sqrt(pi / 2) * level
    w <- u$phase18_add_wald_intervals(x, conf.level = level)
    f <- u$phase18_add_correlation_fisher_z_intervals(x, conf.level = level)
    expect_true(w$conf.low < 0 && w$conf.high > 0)
    expect_true(f$conf.low < 0 && f$conf.high > 0)
    expect_equal(w$conf.high / expected, 1, tolerance = 1e-10)
    expect_equal(f$conf.high / expected, 1, tolerance = 1e-10)
    expect_equal(w$conf.low / expected, -1, tolerance = 1e-10)
    expect_equal(f$conf.low / expected, -1, tolerance = 1e-10)
  }
  for (level in c(0.5, 0.95, 1 - .Machine$double.eps / 2)) {
    expected <- stats::qnorm((1 - level) / 2, lower.tail = FALSE)
    w <- u$phase18_add_wald_intervals(x, conf.level = level)
    f <- u$phase18_add_correlation_fisher_z_intervals(x, conf.level = level)
    expect_equal(w$conf.high, expected)
    expect_equal(f$conf.high, tanh(expected))
    expect_identical(w$interval_status, "ok")
    expect_identical(f$interval_status, "ok")
  }
})

test_that("interval metadata cannot silently replace selected numeric inputs", {
  u <- wave10b_uncertainty
  x <- wave10b_summary()
  x$conf.level <- x$estimate
  x$interval_scale <- x$std.error
  for (fun in list(u$phase18_add_wald_intervals,
                   u$phase18_add_correlation_fisher_z_intervals)) {
    expect_error(fun(x, estimate = "conf.level"), "overwrite")
    expect_error(fun(x, std.error = "interval_scale"), "overwrite")
    out <- fun(x)
    expect_equal(out$estimate, x$estimate)
    expect_equal(out$std.error, x$std.error)
    expect_true(all(out$interval_status == "ok"))
    missing <- x
    missing$std.error <- NA
    out <- fun(missing)
    expect_true(all(out$interval_status == "failed"))
    expect_true(all(is.na(out$conf.low) & is.na(out$conf.high)))
  }
  x$std.error.scale <- x$std.error
  expect_error(u$phase18_add_correlation_fisher_z_intervals(
    x, std.error = "std.error.scale"
  ), "overwrite")
})

test_that("Fisher-z intervals guard correlation boundaries without evaluating invalid atanh", {
  u <- wave10b_uncertainty
  x <- data.frame(parameter = "rho", estimate = c(-1, 1, -1.1, 1.1, NA, Inf, 0, 0.5, -0.5),
                  std.error = c(rep(0.1, 7), 0, -0.2))
  expect_warning(out <- u$phase18_add_correlation_fisher_z_intervals(x), NA)
  expect_identical(which(out$interval_status == "ok"), c(7L, 8L))
  expect_true(all(is.na(out$conf.low[c(1:6, 9)])))
  expect_equal(out$conf.low[7], tanh(-stats::qnorm(0.975) * 0.1))
  expect_equal(out$conf.low[8], 0.5)
  expect_equal(out$conf.high[8], 0.5)
  x <- wave10b_summary()
  z <- u$phase18_add_correlation_fisher_z_intervals(x, std.error.scale = "fisher_z")
  expect_equal(z$conf.high, tanh(atanh(x$estimate) + stats::qnorm(0.975) * x$std.error))
  rho <- u$phase18_add_correlation_fisher_z_intervals(x)
  expect_equal(rho$conf.low, tanh(atanh(x$estimate) - stats::qnorm(0.975) * x$std.error / (1 - x$estimate^2)))
  expect_true(all(rho$conf.low >= -1 & rho$conf.high <= 1))
})

test_that("interval coverage keeps failed rows in denominators without NA propagation", {
  u <- wave10b_uncertainty
  x <- data.frame(parameter = "a", truth = c(0, 0, 0, NA, Inf, 0, 0, 0),
                  conf.low = c(-1, 1, -1, -1, -1, 2, NA, -Inf),
                  conf.high = c(1, 2, 1, 1, 1, -2, 1, Inf),
                  interval_status = c("ok", "ok", NA, "ok", "ok", "ok", "failed", "ok"),
                  stringsAsFactors = FALSE)
  out <- u$phase18_summarise_interval_coverage(x)
  expect_equal(out$n_replicate, 8)
  expect_equal(out$n_interval, 2)
  expect_equal(out$n_covered, 1)
  expect_equal(out$coverage, 1 / 8)
  expect_equal(out$coverage_mcse, sqrt((1 / 8) * (7 / 8) / 8))
  expect_equal(out$mean_interval_width, 1.5)
  expect_equal(out$interval_width_mcse, 0.5)
  empty <- u$phase18_summarise_interval_coverage(x[3:8, ])
  expect_equal(empty$n_interval, 0)
  expect_equal(empty$coverage, 0)
  expect_true(is.na(empty$mean_interval_width))
  expect_true(is.na(empty$interval_width_mcse))
  one <- u$phase18_summarise_interval_coverage(x[1, ])
  expect_true(is.na(one$interval_width_mcse))
  expect_equal(one$coverage_mcse, 0)
  expect_error(u$phase18_summarise_interval_coverage(x[0, ]), "non-empty")
  x$truth <- factor(x$truth)
  expect_error(u$phase18_summarise_interval_coverage(x), "numeric vector")
})

test_that("status, evidence and failure diagnostics handle missing and colliding group labels", {
  u <- wave10b_uncertainty
  x <- data.frame(surface = c("a.b", "a", NA, "NA", "a\rb", "a"),
                  parameter = c("c", "b.c", "c", "c", "c", "b\rc"),
                  truth = 0, conf.low = -1, conf.high = 1,
                  interval_status = c("ok", "failed", NA, "not_requested", "other", "ok"),
                  stringsAsFactors = FALSE)
  status <- u$phase18_summarise_interval_status(x)
  evidence <- u$phase18_summarise_interval_evidence(x)
  expect_equal(nrow(status), 6L)
  expect_equal(nrow(evidence), 6L)
  expect_equal(sum(status$n_ok), 2)
  expect_equal(sum(status$n_failed), 2)
  expect_equal(sum(status$n_not_requested), 1)
  expect_equal(sum(status$n_other_status), 1)
  expect_equal(sum(evidence$n_replicate), 6)
  expect_equal(sum(evidence$n_interval), 2)
  expect_equal(sum(evidence$n_interval_unusable), 4)
  expect_equal(sum(evidence$n_interval_missed), 0)
  expect_true(all(evidence$artifact_grain == "interval_diagnostics"))
  failures <- u$phase18_interval_failures(x)
  expect_equal(nrow(failures), 4L)
  expect_equal(sum(is.na(failures$interval_failure_status)), 1L)
  expect_true(all(failures$artifact_grain == "interval_failure"))
  expect_error(u$phase18_interval_failures(x, ok_status = c("ok", NA)), "ok_status")
  expect_error(u$phase18_interval_failures(x, status = NA_character_), "status")
  expect_error(u$phase18_summarise_interval_status(x, status = NA_character_), "status")
  expect_identical(u$phase18_summarise_interval_status(x[0, ]), data.frame())
  expect_identical(u$phase18_summarise_interval_evidence(x[0, ]), data.frame())
  expect_equal(nrow(u$phase18_interval_failures(x[0, ])), 0L)
  expect_equal(nrow(u$phase18_interval_failures(x[1, ])), 0L)
  fallback <- data.frame(conf.status = c("wald", "profile", "failed", NA))
  expect_equal(nrow(u$phase18_interval_failures(fallback)), 2L)
})

test_that("factor and character interval groups preserve missing keys and status counts", {
  u <- wave10b_uncertainty
  x <- data.frame(
    surface = factor(c("b", "a", NA, "NA", "b"),
                     levels = c("b", "a", "NA", "unused")),
    parameter = c("rho", "rho", "rho", "rho", "rho"),
    truth = c(0, 0, 0, 0, 0),
    conf.low = c(-1, -1, -1, -1, -1),
    conf.high = c(1, 1, 1, 1, 1),
    interval_status = factor(c("ok", "failed", NA, "not_requested", "ok")),
    stringsAsFactors = FALSE
  )
  by <- c("surface", "parameter")
  coverage <- u$phase18_summarise_interval_coverage(x, by = by)
  status <- u$phase18_summarise_interval_status(x, by = by)
  evidence <- u$phase18_summarise_interval_evidence(x, by = by)
  expect_identical(coverage[by], status[by])
  expect_identical(evidence[by], coverage[by])
  expect_true(is.factor(evidence$surface))
  expect_equal(nrow(evidence), 4L)
  expect_equal(sum(evidence$n_replicate), 5)
  expect_equal(sum(evidence$n_interval), 2)
  expect_equal(sum(evidence$n_failed), 2)
  expect_equal(sum(evidence$n_not_requested), 1)
  expect_equal(sum(is.na(evidence$surface)), 1L)
  expect_equal(sum(as.character(evidence$surface) %in% "NA"), 1L)
  x$surface <- as.character(x$surface)
  x$interval_status <- NA
  evidence <- u$phase18_summarise_interval_evidence(x, by = by)
  expect_equal(nrow(evidence), 4L)
  expect_equal(sum(evidence$n_failed), 5)
  expect_equal(sum(evidence$n_interval), 0)
  expect_true(all(is.na(evidence$mean_interval_width)))
  expect_error(u$phase18_summarise_interval_coverage(x, by = "absent"), "must exist")
  x$truth <- NULL
  expect_error(u$phase18_summarise_interval_coverage(x, by = by), "must contain")
})

test_that("prefixed interval extraction validates levels, bounds, names and empty selections", {
  u <- wave10b_uncertainty
  x <- data.frame(parameter = letters[1:8], bootstrap.conf.low = c(-1, 2, -1, -1, -1, NA, -1, -1),
                  bootstrap.conf.high = 1, bootstrap.conf.level = c(0.9, 0.9, 0, 1, NA, NA, 0.9, 0.9),
                  bootstrap.method = "bootstrap", bootstrap.interval_scale = "public",
                  bootstrap.status = c("ok", "ok", "ok", "ok", "ok", "not_requested", NA, "wald"),
                  bootstrap.message = "", bootstrap.n = 10L, stringsAsFactors = FALSE)
  extract <- u$phase18_intervals_from_columns
  out <- extract(x, "bootstrap")
  expect_identical(out$interval_status, c("ok", rep("failed", 4), "not_requested", "failed", "ok"))
  expect_identical(out$n_bootstrap, x$bootstrap.n)
  expect_identical(out$conf.low, x$bootstrap.conf.low)
  expect_identical(out$interval_message, x$bootstrap.message)
  selected <- extract(x, "bootstrap", interval_scale = "custom", parameters = "a")
  expect_identical(selected$interval_scale, "custom")
  expect_equal(nrow(selected), 1L)
  empty <- extract(x, "bootstrap", interval_scale = "custom", parameters = "absent")
  expect_equal(nrow(empty), 0L)
  expect_identical(empty$interval_status, character())
  expect_identical(names(empty), names(out))
  for (bad in list(NA_character_, "", c("a", "b"), 1L)) {
    expect_error(extract(x, bad), "prefix")
  }
  expect_error(extract(x, "bootstrap", interval_scale = NA_character_), "interval_scale")
  expect_error(extract(x, "bootstrap", parameters = NA_character_), "parameters")
  expect_error(extract(x, "profile"), "must contain")
  malformed <- x
  malformed$bootstrap.conf.low <- factor(malformed$bootstrap.conf.low)
  expect_error(extract(malformed, "bootstrap"), "numeric vector")
  malformed <- x
  names(malformed)[2] <- "parameter"
  expect_error(extract(malformed, "bootstrap"), "unique column names")
})
