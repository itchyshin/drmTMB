wave10b_sim <- local({
  e <- new.env(parent = asNamespace("drmTMB"))
  for (file in c("sim_uncertainty.R", "sim_power.R", "sim_correlation_targets.R", "sim_plot_data.R")) {
    sys.source(system.file(paste0("sim/R/", file), package = "drmTMB", mustWork = TRUE), envir = e)
  }
  e
})

wave10b_pairs <- function() {
  data.frame(
    level = c("residual", "group", "phylogenetic"), group = "g", block = "b",
    from_dpar = "mu", to_dpar = "sigma", class = "correlation",
    parameter = c("rho12", "a", "a"), estimate = c(.1, .2, .3),
    min = -.5, max = .5, n_values = 1L, modelled = FALSE,
    stringsAsFactors = FALSE
  )
}

wave10b_targets <- function() {
  data.frame(
    parm = c("rho12", "cor:g:a", "cor:phylo:a"),
    target_class = c("residual", rep("random-effect-correlation", 2L)),
    term = c("rho12", "a", "a"), profile_ready = c(TRUE, FALSE, TRUE),
    target_type = c("direct", "derived", "direct"), profile_note = "note",
    stringsAsFactors = FALSE
  )
}

wave10b_pilot <- function() {
  keys <- data.frame(surface = c("poisson_mu_random_effect", "nbinom2_mu_random_effect"),
    cell_id = c("a", "b"), parameter = c("mu:x", "sd:mu:g"), stringsAsFactors = FALSE)
  coverage <- data.frame(keys, coverage = c(.9, .8), n_interval = c(10L, 5L))
  list(
    aggregate = data.frame(keys, bias = c(-.2, .1), rmse = c(.3, .2)),
    replicates = data.frame(keys, replicate = 1L, truth = 1, estimate = c(.8, 1.1), error = c(-.2, .1)),
    wald_coverage = coverage, profile_coverage = coverage,
    manifest = data.frame(id = 1L), failures = data.frame()
  )
}

test_that("threshold interpolation handles boundaries, sorting, ties and close crossings", {
  f <- wave10b_sim$phase18_interpolate_threshold
  r <- f(c(30, 10, 20), c(.9, .1, .5), .7)
  expect_equal(r$n_target, 25)
  expect_identical(r$status, "interpolated")
  expect_equal(c(r$n_grid_min, r$n_grid_max), c(10, 30))
  expect_identical(f(1:3, c(.1, .1, .3), 0)$status, "achieved_at_min")
  expect_equal(f(1:3, c(.1, .1, 1), 1)$n_target, 3)
  expect_identical(f(1:3, rep(.4, 3), .5)$status, "below_grid")
  expect_equal(f(1:4, c(.1, .5, .5, .9), .5)$n_target, 2)
  expect_equal(f(c(10, 20), c(.5 - 1e-10, .5 + 1e-10), .5)$n_target, 15, tolerance = 1e-6)
  n <- c(20, 10, 20, 30)
  p <- c(.6, .2, .6, 1)
  expect_equal(f(n, p, .8), f(rev(n), rev(p), .8))
  expect_equal(f(n, p, .8)$n_target, 25)
  expect_equal(f(c(10, 10, 10), rep(.4, 3), .3)$n_target, 10)
  expect_equal(f(factor(c("100", "20")), factor(c("0.9", "0.1")), .5)$n_target, 60)
  expect_identical(f(10, .5, .5)$status, "achieved_at_min")
  expect_identical(f(10, .5, .6)$status, "below_grid")
  expect_equal(f(1:5, c(.1, .4, .4, .4, .9), .4)$n_target, 2)
  expect_equal(f(1:5, c(.1, .4, .4, .4, .9), .65)$n_target, 4.5)
  expect_equal(f(1:4, c(.1, .9, .2, .95), .5)$n_target, 1.5)
  expect_equal(f(c(10, 20), c(0, 1), 0)$n_target, 10)
  expect_equal(f(c(10, 20), c(0, 1), 1)$n_target, 20)
  expect_equal(f(c(-1e308, 1e308), c(0, 1), .5)$n_target, 0)
  expect_error(f(c(10, 10, 20, 20), c(.2, .4, .6, .8), .5), "conflicting power")
})

test_that("distinct designs at the same sample size need separate curves", {
  solve <- wave10b_sim$phase18_power_target_sample_size
  cells <- data.frame(n = c(10, 10, 20, 20), design = c("A", "B", "A", "B"),
                      power = c(1, 0, 1, 1), n_interval = c(1, 99, 10, 10))
  expect_error(solve(cells, .5), "conflicting power")
  expect_error(solve(cells[4:1, ], .5), "conflicting power")
  split_result <- solve(cells, .5, by = "design")
  expect_equal(split_result$n_target[match(c("A", "B"), split_result$design)], c(10, 15))
})

test_that("threshold interpolation rejects malformed targets and filters unusable pairs", {
  f <- wave10b_sim$phase18_interpolate_threshold
  for (bad in list(NA_real_, NaN, Inf, -Inf, -.01, 1.1, numeric(), c(.1, .2), "0.5")) {
    expect_error(f(1:2, c(.2, .8), bad), "target")
  }
  expect_error(f(1:2, .5, .5), "equal lengths")
  expect_error(f(1:2, c("bad", ".5"), .5), "numeric")
  expect_identical(f(numeric(), numeric(), .8)$status, "no_data")
  expect_identical(f(c(NA, 2, 3), c(.2, Inf, NaN), .5)$status, "no_data")
  expect_identical(f(1:2, c(-.1, 1.1), .5)$status, "no_data")
  expect_equal(f(c(10, Inf, 20, 30), c(.2, .9, NA, .8), .5)$n_target, 20)
})

test_that("power grids preserve conditions and reject ambiguous effect names", {
  e <- wave10b_sim
  base <- data.frame(n = c(20, 40), beta = 0)
  grid <- e$phase18_power_grid_conditions(base, "beta", c(0, .5), null_value = c(null = 0))
  expect_equal(grid$beta, c(0, 0, .5, .5))
  expect_identical(grid$is_null, c(TRUE, TRUE, FALSE, FALSE))
  expect_equal(grid$n, rep(base$n, 2))
  named_grid <- e$phase18_power_grid_conditions(base, "beta", c(deparse.level = 0, other = .5))
  expect_equal(named_grid$beta, grid$beta)
  expect_error(e$phase18_power_grid_conditions(base, matrix("beta"), 1), "effect_name")
  expect_error(e$phase18_power_grid_conditions(base, NA_character_, 1), "effect_name")
  expect_error(e$phase18_power_grid_conditions(base, "absent", 1), "effect_name")
  expect_error(e$phase18_power_grid_conditions(base, "beta", numeric()))
  expect_error(e$phase18_power_grid_conditions(base, "beta", c(0, Inf)))
  expect_error(e$phase18_power_grid_conditions(base, "beta", 1, NaN), "null_value")
  expect_error(e$phase18_power_grid_conditions(base[0, ], "beta", 1), "base")
  base$effect_size <- 0
  expect_error(e$phase18_power_grid_conditions(base, "effect_size", 1), "bookkeeping")
})

test_that("power summaries count only finite ordered intervals with usable statuses", {
  e <- wave10b_sim
  x <- data.frame(parameter = factor(rep("b", 7)), truth = 0,
    conf.low = factor(c("-1", "1", "1", "2", "-1", "-1", "0")),
    conf.high = c(1, 2, 2, 1, Inf, 1, 0),
    interval_status = factor(c("ok", "ok", NA, "ok", "ok", "failed", "ok")))
  r <- e$phase18_summarise_power(x, by = "parameter")
  expect_equal(r$n_replicate, 7)
  expect_equal(r$n_interval, 3)
  expect_equal(r$n_reject, 1)
  expect_equal(r$power, 1 / 3)
  expect_identical(r$inference, "type_i_error")
  x$truth[1] <- NA_real_
  expect_true(is.na(e$phase18_summarise_power(x, by = "parameter")$inference))
  x$interval_status <- NA_character_
  r <- e$phase18_summarise_power(x, by = "parameter")
  expect_equal(r$n_interval, 0)
  expect_true(is.na(r$power) && is.na(r$power_mcse))
  expect_error(e$phase18_summarise_power(x[0, ], by = "parameter"))
  expect_error(e$phase18_summarise_power(x, by = "absent"))
  expect_error(e$phase18_summarise_power(x, by = "parameter", lower = "missing"))
  expect_error(e$phase18_summarise_power(x, by = "parameter", upper = "conf.low"))
  expect_error(e$phase18_summarise_power(x, by = "parameter",
    lower = c(left = "conf.low"), upper = c(right = "conf.low")), "different columns")
})

test_that("power grouping retains missing groups and does not conflate dotted labels", {
  e <- wave10b_sim
  x <- data.frame(a = c("x.y", "x", NA, "x.y"), b = c("z", "y.z", "z", "z"),
    parameter = "b", truth = 1, conf.low = c(-1, 1, 1, 1), conf.high = 2)
  r <- e$phase18_summarise_power(x, by = c("a", "b"))
  expect_equal(nrow(r), 3)
  expect_equal(sum(r$n_replicate), 4)
  expect_equal(r$power[which(r$a == "x.y")], .5)
  expect_equal(r$power[is.na(r$a)], 1)
  x$parameter <- c("other", "b", "b", "b")
  r <- e$phase18_summarise_power(x, by = "parameter", null_value = c(b = 0))
  expect_equal(r$n_interval[r$parameter == "other"], 0)
  expect_equal(r$n_interval[r$parameter == "b"], 3)
  expect_error(e$phase18_summarise_power(x, by = "parameter", null_value = c(b = 0, b = 1)), "unique")
  expect_error(e$phase18_summarise_power(x, by = "parameter", null_value = c(b = Inf)), "finite")
})

test_that("target sample sizes preserve explicit groups and handle no-data curves", {
  e <- wave10b_sim
  x <- data.frame(n = factor(c(100, 20, 100, 20)), power = c(.9, .1, NA, Inf),
    .power_group = c("a", "a", "b", "b"))
  r <- e$phase18_power_target_sample_size(x, .5, by = ".power_group")
  expect_equal(r$n_target[r$.power_group == "a"], 60)
  expect_equal(r$status[r$.power_group == "b"], "no_data")
  r <- e$phase18_power_target_sample_size(x[1:2, ], .5, by = character())
  expect_equal(r$n_target, 60)
  expect_false(".power_group" %in% names(r))
  for (bad in list(0, 1, Inf, NaN, c(.2, .3))) {
    expect_error(e$phase18_power_target_sample_size(x, bad), "target_power")
  }
  expect_error(e$phase18_power_target_sample_size(x[0, ]))
  expect_error(e$phase18_power_target_sample_size(x, power_col = "absent"))
})

test_that("power metadata joins are stable, unambiguous and left preserving", {
  f <- wave10b_sim$phase18_join_power_conditions
  p <- data.frame(cell_id = factor(c("b", "a", "b", "c")), power = c(.1, .2, .3, .4))
  cond <- data.frame(cell_id = c("a", "b", "a"), n = c(10, 20, 10), power = 0)
  out <- f(p, cond)
  expect_identical(out$cell_id, p$cell_id)
  expect_equal(out$power, p$power)
  expect_equal(out$n, c(20, 10, 20, NA))
  cond$n[3] <- 11
  expect_error(f(p, cond), "duplicate")
  cond$cell_id[3] <- NA_character_
  expect_error(f(p, cond), "join_key")
  expect_error(f(p, cond, "bad"), "join_key")
  expect_error(f(p, cond, c("cell_id", "power")), "join_key")
  expect_error(f(p[0, ], cond), "power")
})

test_that("power curves and calibration do not turn invalid uncertainty into evidence", {
  e <- wave10b_sim
  x <- data.frame(n = factor(c(100, 20, 50, 80)), power = c(.95, .05, Inf, .4),
    power_mcse = c(.1, .1, .02, -.01), is_null = TRUE)
  out <- e$phase18_power_curve_data(x)
  expect_equal(as.character(out$n), c("20", "50", "80", "100"))
  expect_equal(out$power_low[1], 0)
  expect_equal(out$power_high[4], 1)
  expect_true(all(is.na(out$power_low[2:3])))
  r <- e$phase18_summarise_type_i_error(x)
  expect_identical(r$within_tolerance, c(FALSE, TRUE, FALSE, FALSE))
  expect_true(is.na(r$type_i_rate[3]))
  x$power_mcse <- NULL
  expect_true(all(is.na(e$phase18_power_curve_data(x)$power_high)))
  expect_false(any(e$phase18_summarise_type_i_error(x)$within_tolerance))
  expect_error(e$phase18_power_curve_data(x, by = "missing"))
  expect_error(e$phase18_power_curve_data(x, conf.level = Inf), "conf.level")
  expect_error(e$phase18_power_curve_data(x[0, ]))
  for (a in list(0, 1, Inf, NA_real_, c(.1, .2))) {
    expect_error(e$phase18_summarise_type_i_error(x, alpha = a), "alpha")
  }
  expect_error(e$phase18_summarise_type_i_error(x, tolerance_mcse = -1), "tolerance_mcse")
  x$is_null <- FALSE
  expect_error(e$phase18_summarise_type_i_error(x), "no null")
  x$is_null <- NULL
  expect_error(e$phase18_summarise_type_i_error(x), "inference")
})

test_that("correlation matching distinguishes residual, group and phylogenetic targets", {
  f <- wave10b_sim$phase18_match_correlation_profile_targets
  p <- wave10b_pairs()
  t <- wave10b_targets()
  expect_identical(f(p, t), 1:3)
  p$level <- factor(p$level)
  p$parameter <- factor(p$parameter)
  t$parm <- factor(t$parm)
  t$term <- factor(t$term)
  expect_identical(f(p, t), 1:3)
  expect_identical(f(p, rbind(t, t[2, ])), c(1L, NA_integer_, 3L))
  expect_true(is.na(f(p, rbind(t, t[1, ]))[1]))
  p$modelled[1] <- TRUE
  expect_true(is.na(f(p, t)[1]))
  p$modelled[1] <- NA
  expect_true(is.na(f(p, t)[1]))
  t$parm[2] <- NA
  expect_true(is.na(f(p, t)[2]))
  expect_identical(f(data.frame(), data.frame()), integer())
  expect_identical(f(p, data.frame()), rep(NA_integer_, 3))
  expect_identical(f(data.frame(id = 1:2), data.frame()), rep(NA_integer_, 2))
  expect_identical(f(p[0, ], t), integer())
  residual <- wave10b_pairs()
  residual$parameter[2] <- "  "
  residual$modelled[3] <- NA
  expect_identical(f(residual, data.frame(parm = "rho12")),
    c(1L, NA_integer_, NA_integer_))
  residual$level[1] <- NA_character_
  expect_identical(f(residual, data.frame(parm = "rho12")), rep(NA_integer_, 3))
  duplicate <- wave10b_targets()
  duplicate <- rbind(duplicate, duplicate[3, ])
  expect_identical(f(wave10b_pairs(), duplicate), c(1L, 2L, NA_integer_))
  expect_error(f(NULL, t), "pairs")
  expect_error(f(p, list()), "targets")
  expect_error(f(p[setdiff(names(p), "level")], t), "level")
  expect_error(f(p, t[setdiff(names(t), "term")]), "term")
})

test_that("correlation status and route helpers have safe fallback paths", {
  e <- wave10b_sim
  p <- wave10b_pairs()[1, ]
  status <- e$phase18_correlation_interval_status
  route <- e$phase18_correlation_interval_route
  expect_identical(status(p, TRUE, TRUE, "direct"), "profile_ready")
  expect_identical(status(p, TRUE, FALSE, factor("derived")), "derived_interval_unavailable")
  expect_identical(status(p, TRUE, NA, NA_character_), "profile_unavailable")
  expect_identical(status(p, FALSE, FALSE, NA_character_), "target_unavailable")
  p$modelled <- TRUE
  expect_identical(status(p, FALSE, FALSE, NA_character_), "newdata_required")
  p$level <- factor("residual")
  expect_identical(route(p, "newdata_required"), "response_scale_profile_newdata")
  expect_identical(route(p, factor("profile_ready")), "direct_profile")
  expect_identical(route(p, "unknown"), "not_available")
  expect_identical(route(p, NA_character_), "not_available")
  p$level <- "group"
  expect_identical(route(p, "newdata_required"), "corpair_profile_newdata")
  p$level <- NA_character_
  expect_identical(route(p, "newdata_required"), "not_available")
  expect_error(route(p[0, ], "profile_ready"), "one row")
  expect_error(status(data.frame(x = 1), FALSE, FALSE, NA_character_), "modelled")
})

test_that("correlation inventory validates schemas and preserves typed empty results", {
  e <- new.env(parent = wave10b_sim)
  inventory <- wave10b_sim$phase18_correlation_target_inventory
  environment(inventory) <- e
  p <- wave10b_pairs()
  t <- wave10b_targets()
  e$corpairs <- function(fit) p
  e$profile_targets <- function(fit) t
  fit <- structure(list(), class = "drmTMB")
  expect_error(inventory(list()), "drmTMB")
  t$parm <- factor(t$parm)
  t$target_type <- factor(t$target_type)
  t$profile_note <- factor(t$profile_note)
  t$profile_ready[3] <- NA
  p$estimate[1] <- Inf
  p$min[2] <- -Inf
  out <- inventory(fit)
  expect_equal(out$profile_target, as.character(t$parm))
  expect_equal(out$profile_note, rep("note", 3))
  expect_identical(out$profile_ready, c(TRUE, FALSE, FALSE))
  expect_true(is.na(out$estimate[1]) && is.na(out$min[2]))
  expect_equal(out$interval_status[2], "derived_interval_unavailable")
  empty_inventory <- wave10b_sim$phase18_empty_correlation_target_inventory
  expect_true(is.function(empty_inventory))
  expect_identical(names(out), names(empty_inventory()))
  t <- data.frame()
  expect_true(all(is.na(inventory(fit)$profile_target)))
  p$min[1] <- 1
  expect_error(inventory(fit), "reversed")
  p <- wave10b_pairs()
  p$estimate <- NULL
  expect_error(inventory(fit), "estimate")
  p <- data.frame()
  expect_identical(inventory(fit), empty_inventory())
})

test_that("plot data retains pilot artifacts and builds correct labels and errors", {
  e <- wave10b_sim
  p <- wave10b_pilot()
  out <- e$phase18_count_mu_re_plot_data(p)
  expect_identical(names(out), c("aggregate", "replicates", "coverage", "manifest", "failures"))
  expect_identical(out$manifest, p$manifest)
  expect_identical(out$failures, p$failures)
  expect_equal(out$aggregate$family, c("Poisson", "NB2"))
  expect_equal(out$aggregate$abs_bias, c(.2, .1))
  expect_equal(out$replicates$abs_error, c(.2, .1))
  expect_equal(out$replicates$parameter_class, c("fixed_effect", "random_sd"))
  expect_equal(out$replicates$dpar, c("mu", "mu"))
  expect_equal(out$replicates$term, c("x", "g"))
  expect_equal(out$coverage$interval_method, rep(c("wald", "profile"), each = 2))
  expect_equal(e$phase18_count_mu_re_family_label(factor(c("other", "poisson_mu_random_effect"))), c("other", "Poisson"))
  expect_true(is.na(e$phase18_count_mu_re_parameter_class(NA_character_)))
})

test_that("empty pilot tables keep typed plotting columns and optional replicates", {
  e <- wave10b_sim
  p <- wave10b_pilot()
  for (name in c("aggregate", "wald_coverage", "profile_coverage", "replicates")) {
    p[[name]] <- p[[name]][0, ]
  }
  out <- e$phase18_count_mu_re_plot_data(p)
  expect_equal(nrow(out$aggregate), 0)
  expect_type(out$aggregate$family, "character")
  expect_type(out$aggregate$artifact_grain, "character")
  expect_type(out$coverage$interval_method, "character")
  expect_true(all(c("coverage", "n_interval", "family", "term") %in% names(out$coverage)))
  expect_identical(out$replicates, e$phase18_count_mu_re_empty_replicates())
  expect_type(e$phase18_count_mu_re_add_replicate_columns(p$replicates)$artifact_grain, "character")
  p$replicates <- NULL
  expect_identical(e$phase18_count_mu_re_replicate_plot_data(p), e$phase18_count_mu_re_empty_replicates())
})

test_that("coverage plotting sanitizes invalid proportions and rejects invalid counts", {
  f <- wave10b_sim$phase18_count_mu_re_add_coverage_columns
  x <- wave10b_pilot()$wald_coverage[rep(1, 8), ]
  x$coverage <- c(0, 1, Inf, NaN, -.1, 1.1, .9, .8)
  x$n_interval <- c(rep(10, 6), 0, NA)
  out <- f(x, "wald")
  expect_equal(out$coverage[1:2], c(0, 1))
  expect_true(all(is.na(out$coverage[3:8])))
  expect_false(any(is.nan(out$coverage)))
  expect_error(f(x, NA_character_), "interval_method")
  expect_error(f(x, c("wald", "profile")), "interval_method")
  for (bad in c(-1, .5, Inf, NaN)) {
    x$n_interval[1] <- bad
    expect_error(f(x, "wald"), "n_interval")
  }
  x <- wave10b_pilot()$wald_coverage
  x$coverage <- factor(x$coverage)
  expect_error(f(x, "wald"), "numeric")
  x$coverage <- NULL
  expect_error(f(x, "wald"), "coverage")
})

test_that("plot table binding reconciles factor labels without losing missing cells", {
  bind <- wave10b_sim$phase18_bind_count_mu_re_plot_tables
  a <- data.frame(label = factor(c("a", NA), levels = c("unused", "a")),
    estimate = c(NA_real_, 2))
  b <- data.frame(estimate = 3, label = factor("b", levels = c("b", "a")))
  out <- bind(a, b)
  expect_identical(as.character(out$label), c("a", NA_character_, "b"))
  expect_identical(levels(out$label), c("unused", "a", "b"))
  expect_equal(out$estimate, c(NA_real_, 2, 3))
  expect_identical(names(out), names(a))
  a$label <- ordered(c("a", NA), levels = c("a", "b"))
  b$label <- ordered("b", levels = c("b", "a"))
  out <- bind(a, b)
  expect_false(is.ordered(out$label))
  expect_identical(as.character(out$label), c("a", NA_character_, "b"))
  b$label <- ordered("b", levels = c("a", "b"))
  expect_true(is.ordered(bind(a, b)$label))
  a$label <- NA
  expect_identical(as.character(bind(a, b)$label), c(NA_character_, NA_character_, "b"))
  a$label <- c("x", NA_character_)
  expect_identical(as.character(bind(a, b)$label), c("x", NA_character_, "b"))
  expect_identical(as.character(bind(b, a)$label), c("b", "x", NA_character_))
})

test_that("simulation guards accept tibbles and missing non-key metadata", {
  skip_if_not_installed("tibble")
  e <- wave10b_sim
  p <- wave10b_pilot()
  for (name in c("aggregate", "replicates", "wald_coverage", "profile_coverage")) {
    p[[name]] <- tibble::as_tibble(p[[name]])
  }
  p$aggregate$bias[1] <- NA_real_
  p$profile_coverage$coverage[2] <- NA_real_
  out <- e$phase18_count_mu_re_plot_data(p)
  expect_true(is.na(out$aggregate$abs_bias[1]))
  expect_equal(out$coverage$coverage, c(.9, .8, .9, NA_real_))
  expect_identical(e$phase18_match_correlation_profile_targets(
    tibble::as_tibble(wave10b_pairs()), tibble::as_tibble(wave10b_targets())), 1:3)
  power <- tibble::tibble(cell_id = c("b", "a"), power = c(.8, .2))
  conditions <- tibble::tibble(cell_id = c("a", "b"), n = c(10, 20), note = c(NA_character_, "ok"))
  joined <- e$phase18_join_power_conditions(power, conditions)
  expect_equal(joined$n, c(20, 10))
  expect_identical(joined$note, c("ok", NA_character_))
  expect_equal(e$phase18_power_target_sample_size(joined, .5, by = character())$n_target, 15)
})

test_that("malformed pilots and mismatched plot tables fail explicitly", {
  e <- wave10b_sim
  f <- e$phase18_count_mu_re_plot_data
  expect_error(f(NULL), "pilot")
  expect_error(f(data.frame()), "pilot")
  expect_error(f(list()), "aggregate")
  p <- wave10b_pilot()
  p$aggregate$bias <- "bad"
  expect_error(f(p), "bias")
  p <- wave10b_pilot()
  p$replicates <- 1
  expect_error(f(p), "replicates")
  expect_error(e$phase18_count_mu_re_replicate_plot_data(p), "replicates")
  p <- wave10b_pilot()
  p$replicates$error <- NULL
  expect_error(f(p), "error")
  p <- wave10b_pilot()
  p$profile_coverage <- list()
  expect_error(f(p), "profile_coverage")
  bind <- e$phase18_bind_count_mu_re_plot_tables
  a <- data.frame(a = 1L, b = "x")
  b <- data.frame(b = "y", a = 2L)
  expect_equal(bind(a, b), data.frame(a = 1:2, b = c("x", "y")))
  expect_identical(bind(), data.frame())
  expect_equal(bind(NULL, a[0, ], a), a)
  expect_error(bind(a, data.frame(a = 2L, c = "z")), "matching")
  expect_error(bind(a, 3), "data frame")
  names(b) <- c("a", "a")
  expect_error(bind(a, b), "unique")
})
