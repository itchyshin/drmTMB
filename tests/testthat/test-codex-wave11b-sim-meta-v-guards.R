# Source simulation scripts into a private environment rather than relying on
# package exports or scripts sourced by another test file.
wave11b_meta_v_env <- function() {
  env <- new.env(parent = environment(wave11b_meta_v_env))
  scripts <- c(
    "sim/R/sim_registry.R",
    "sim/R/sim_utils.R",
    "sim/dgp/sim_dgp_meta_v.R",
    "sim/dgp/sim_dgp_meta_v_lss.R",
    "sim/fit/sim_summarise_meta_v.R",
    "sim/fit/sim_summarise_meta_v_lss.R",
    "sim/fit/sim_meta_v_lss_oracle.R"
  )
  for (script in scripts) {
    path <- system.file(script, package = "drmTMB")
    if (!nzchar(path) || !file.exists(path)) {
      path <- file.path(testthat::test_path("..", ".."), "inst", script)
    }
    source(path, local = env)
  }
  # These S3 methods are visible to the functions sourced into env. No global
  # registrations, optimizer runs or optional reporting packages are needed.
  env$coef.wave11b_meta_v_fit <- function(object, dpar = "mu", ...) {
    if (isTRUE(object$coef_error)) stop("coefficient extraction failed")
    object[[dpar]]
  }
  env$sigma.wave11b_meta_v_fit <- function(object, ...) object$residual_sigma
  env$nobs.wave11b_meta_v_fit <- function(object, ...) object$n
  env$summary.wave11b_meta_v_fit <- function(object, ...) {
    if (isTRUE(object$summary_error)) stop("summary unavailable")
    object$report
  }
  env$confint.wave11b_meta_v_fit <- function(object, parm, ...) {
    if (isTRUE(object$ci_error)) stop("interval unavailable")
    object$ci
  }
  env
}

wave11b_meta_v_fit <- function() {
  structure(list(
    mu = c("(Intercept)" = 0.3, x = 0.4),
    sigma = c("(Intercept)" = -1, z = 0.2),
    residual_sigma = rep(0.2, 4L),
    n = 4L,
    opt = list(convergence = 0L),
    sdr = list(pdHess = TRUE),
    ci = data.frame(lower = 0.1, upper = 0.4, conf.status = "wald"),
    report = list(
      coefficients = data.frame(
        std_error = c(0.03, 0.04), row.names = c("mu:(Intercept)", "mu:x")
      ),
      parameters = data.frame(parm = "sigma", std_error = 0.05)
    )
  ), class = "wave11b_meta_v_fit")
}

wave11b_meta_v_rng_scope <- function(code) {
  old_seed <- if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
    get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  } else {
    NULL
  }
  on.exit({
    if (is.null(old_seed)) {
      if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
        rm(list = ".Random.seed", envir = .GlobalEnv)
      }
    } else {
      assign(".Random.seed", old_seed, envir = .GlobalEnv)
    }
  }, add = TRUE)
  force(code)
}

test_that("meta_V grids validate inputs before integer conversion and filtering", {
  e <- wave11b_meta_v_env()
  grid <- e$phase18_meta_v_conditions
  for (bad in list(NULL, numeric(), 0, -1, 1.2, NA_real_, Inf, NaN, "2",
                   .Machine$integer.max + 1, matrix(2))) {
    expect_error(grid(n_study = bad), "n_study")
  }
  expect_error(grid(n_study = c(2, 3.5)), "n_study")
  expect_error(grid(known_v_type = character()), "known_v_type")
  expect_error(grid(known_v_type = c("dense", NA)), "known_v_type")
  expect_error(grid(known_v_type = "full"), "known_v_type")
  expect_error(grid(sigma = c(0.1, 0)), "sigma")
  expect_error(grid(sigma = 1e200), "sigma")
  expect_error(grid(sampling_sd = NA_real_), "sampling_sd")
  expect_error(grid(sampling_sd = 1e-200), "sampling_sd")
  for (bad in list(-1, 1, 1.1, NaN, Inf, numeric())) {
    expect_error(grid(sampling_rho = bad), "sampling_rho")
  }
  expect_error(grid(known_v_type = "vector", sampling_rho = 0.2), "sampling_rho")
  expect_error(grid(beta_mu_intercept = Inf), "beta_mu_intercept")
  expect_error(grid(beta_mu_x = c(1, 2)), "beta_mu_x")
  expect_error(e$phase18_meta_v_b3_conditions(beta_mu_x = NA_real_), "beta_mu_x")
  expect_error(e$phase18_meta_v_b3_conditions(beta_mu_intercept = NaN), "beta_mu_intercept")
  g <- grid(n_study = c(2, 4), sigma = 0.2, sampling_sd = 0.1,
            sampling_rho = c(-0.3, 0, 0.3))
  expect_equal(nrow(g), 8L)
  expect_type(g$n_study, "integer")
  expect_true(all(g$sampling_rho[g$known_v_type == "vector"] == 0))
  expect_true(any(g$sampling_rho < 0))
  b3 <- e$phase18_meta_v_b3_conditions()
  expect_equal(nrow(b3), 14L)
  expect_equal(anyDuplicated(b3[1:5]), 0L)
  expect_true(any(b3$n_study == 12L & b3$sigma == 0.1 & b3$known_v_type == "vector"))
})

test_that("meta_V covariance construction and draws reject malformed inputs", {
  e <- wave11b_meta_v_env()
  make <- e$phase18_make_meta_v
  draw <- e$phase18_draw_known_v_error
  for (bad in list(0, 1.5, Inf, c(1, 2), "3", .Machine$integer.max + 1)) {
    expect_error(make(bad, "vector", 0.1, 0), "n_study")
  }
  expect_error(make(3, "unknown", 0.1, 0), "known_v_type")
  expect_error(make(3, c("dense", "vector"), 0.1, 0), "known_v_type")
  for (bad in list(0, -0.1, Inf, NaN, 1e200, 1e-200, c(0.1, 0.2))) {
    expect_error(make(3, "dense", bad, 0), "sampling_sd")
  }
  expect_error(make(3, "vector", 0.1, -0.2), "sampling_rho")
  expect_error(make(3, "dense", 0.1, -1), "sampling_rho")
  expect_error(make(3, "dense", 0.1, NA_real_), "sampling_rho")
  v <- make(4, "vector", 0.15, 0L)
  V <- make(4, "dense", 0.15, -0.4)
  expect_equal(diag(V), v)
  expect_equal(V, t(V))
  expect_equal(V[1, 2] / sqrt(v[1] * v[2]), -0.4)
  expect_equal(V[1, 3] / sqrt(v[1] * v[3]), 0.4^2)
  expect_true(all(eigen(V, symmetric = TRUE, only.values = TRUE)$values > 0))
  expect_equal(dim(make(1, "dense", 0.15, 0)), c(1L, 1L))
  for (bad in list(NULL, numeric(), "1", c(1, -1), c(1, NA_real_), c(1, Inf),
                   matrix(numeric(), 0, 0), matrix(1, 2, 3), array(1, c(1, 1, 1)),
                   matrix(c(1, 0, 0.2, 1), 2), matrix(1, 2, 2), diag(c(1, -1)))) {
    expect_error(draw(bad), "V")
  }
  wave11b_meta_v_rng_scope({
    set.seed(42)
    expect_equal(draw(c(0, 0)), c(0, 0))
    expect_length(draw(V), 4L)
    expect_true(all(is.finite(draw(v))))
  })
})

test_that("meta_V DGP validates scalar inputs and preserves deterministic dense truth", {
  e <- wave11b_meta_v_env()
  dgp <- e$phase18_dgp_meta_v
  for (bad in list(0, -1, 2.1, Inf, NA_real_, numeric(), c(2, 3))) {
    expect_error(dgp(bad), "n_study")
    expect_error(dgp(3, seed = bad), "seed")
  }
  expect_error(dgp(3, seed = .Machine$integer.max + 1), "seed")
  expect_error(dgp(3, beta_mu = c(0, Inf)), "beta_mu")
  expect_error(dgp(3, beta_mu = matrix(c(0, 1))), "beta_mu")
  expect_error(dgp(3, beta_mu = c(a = 0, b = 1)), "beta_mu")
  expect_error(dgp(3, sigma = 0), "positive finite")
  expect_error(dgp(3, sigma = 1e200), "sigma")
  expect_error(dgp(3, sampling_sd = c(0.1, 0.2)), "sampling_sd")
  expect_error(dgp(3, sampling_rho = 0.1), "must be 0")
  expect_error(dgp(3, known_v_type = "dense", sampling_rho = 1), "sampling_rho")
  dat <- dgp(5, "dense", sampling_rho = -0.25, seed = 17)
  expect_identical(dat, dgp(5, "dense", sampling_rho = -0.25, seed = 17))
  expect_equal(dat$mu, 0.2 + 0.45 * dat$x)
  expect_equal(dat$sampling_var, diag(attr(dat, "V")))
  expect_identical(attr(dat, "truth")$surface, "meta_v")
  expect_true(all(is.finite(dat$yi)))
  expect_equal(nrow(dgp(1, sampling_rho = 0L, seed = 17)), 1L)
})

test_that("seeded generators restore existing and absent RNG state even on errors", {
  e <- wave11b_meta_v_env()
  wave11b_meta_v_rng_scope({
    set.seed(91)
    old <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    invisible(e$phase18_dgp_meta_v(4, seed = 2))
    expect_identical(get(".Random.seed", envir = .GlobalEnv), old)
    invisible(e$phase18_dgp_meta_v_lss(3, layer = "LSSS", seed = 2))
    expect_identical(get(".Random.seed", envir = .GlobalEnv), old)
    expect_error(e$phase18_dgp_meta_v(4, sampling_sd = 1e200, seed = 2), "sampling_sd")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), old)
    expect_error(e$phase18_dgp_meta_v_lss(3, beta_sigma = c(-1000, 0), seed = 2),
                 "beta_sigma")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), old)
    invisible(e$phase18_dgp_meta_v(4))
    expect_false(identical(get(".Random.seed", envir = .GlobalEnv), old))
    rm(list = ".Random.seed", envir = .GlobalEnv)
    invisible(e$phase18_dgp_meta_v(4, seed = 2))
    expect_false(exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
    invisible(e$phase18_dgp_meta_v_lss(2, seed = 2))
    expect_false(exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
    expect_error(e$phase18_dgp_meta_v_lss(2, beta_sigma = c(1000, 0), seed = 2),
                 "beta_sigma")
    expect_false(exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
    expect_silent(e$phase18_meta_v_with_seed(7, function() {
      rm(list = ".Random.seed", envir = .GlobalEnv)
      invisible(NULL)
    }))
    expect_false(exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
  })
})

test_that("LSS designs reject malformed counts and overflow before replication", {
  e <- wave11b_meta_v_env()
  grid <- e$phase18_meta_v_lss_conditions
  dgp <- e$phase18_dgp_meta_v_lss
  counts <- e$phase18_meta_v_lss_effect_counts
  for (bad in list(0, -1, 1.5, Inf, NaN, NA_real_, "2", numeric(),
                   .Machine$integer.max + 1, matrix(2))) {
    expect_error(grid(n_study = bad), "n_study")
    expect_error(grid(n_effect_per_study = bad), "n_effect_per_study")
    expect_error(grid(n_rep_per_effect = bad), "n_rep_per_effect")
    expect_error(dgp(bad), "n_study")
    expect_error(dgp(3, n_rep_per_effect = bad), "n_rep_per_effect")
    expect_error(counts(bad, 3), "n_effect_per_study")
  }
  expect_error(grid(layer = c("L", "other")), "layer")
  expect_error(grid(layer = character()), "layer")
  expect_error(grid(known_v_type = NA_character_), "known_v_type")
  expect_error(grid(n_study = c(2, 3)), "n_study")
  expect_error(grid(n_study = .Machine$integer.max), "too many observations")
  expect_error(dgp(.Machine$integer.max), "too many observations")
  expect_error(dgp(2, c(1, 2), .Machine$integer.max), "too many observations")
  expect_error(counts(c(.Machine$integer.max, 1), 2), "too many observations")
  expect_error(counts(c(1, 2), 3), "one per study")
  expect_error(counts(c(1, 0, 2), 3), "positive integer")
  expect_error(counts(c(1, 2.5, 2), 3), "positive integer")
  expect_error(counts(c(1, Inf, 2), 3), "positive integer")
  expect_error(counts(c("1", "2"), 2), "n_effect_per_study")
  expect_error(counts(2, NA_real_), "n_study")
  expect_identical(counts(2, 3), rep(2L, 3L))
  expect_identical(counts(c(1, 2, 3), 3), 1:3)
  expect_error(e$phase18_dgp_meta_v_lss_from_condition(grid()), "one-row")
  expect_error(e$phase18_dgp_meta_v_lss_from_condition(data.frame(layer = "L")),
               "required")
  condition <- grid(layer = "LS", known_v_type = "vector")
  condition$n_rep_per_effect <- 1.1
  expect_error(e$phase18_dgp_meta_v_lss_from_condition(condition), "n_rep_per_effect")
})

test_that("LSS simulations retain nesting, scale and target invariants for every layer", {
  e <- wave11b_meta_v_env()
  g <- e$phase18_meta_v_lss_conditions(n_study = 3, n_effect_per_study = 1)
  expect_equal(nrow(g), 10L)
  expected <- c(L = 4L, LS = 5L, LSS = 7L, LSSS = 9L, DH = 6L)
  for (i in seq_len(nrow(g))) {
    condition <- g[i, , drop = FALSE]
    dat <- e$phase18_dgp_meta_v_lss_from_condition(condition, seed = 23)
    truth <- attr(dat, "truth")
    targets <- e$phase18_meta_v_lss_targets(truth)
    expect_equal(nrow(dat), 6L)
    expect_equal(nrow(targets), unname(expected[truth$layer]))
    expect_equal(anyDuplicated(targets$parameter), 0L)
    expect_equal(targets$parameter[!targets$estimable_by_formula], "known_V:sampling_sd")
    expect_true(all(is.finite(dat$yi)))
    expect_true(all(is.finite(dat$sigma) & dat$sigma > 0))
    expect_equal(truth$n_effect, nrow(dat))
    if (truth$layer == "L") expect_length(unique(dat$sigma), 1L)
    V <- attr(dat, "V")
    expect_equal(dat$sampling_var, if (is.matrix(V)) diag(V) else V)
    expect_identical(is.matrix(V), truth$known_v_type == "dense")
  }
  dgp <- e$phase18_dgp_meta_v_lss
  dat <- dgp(3, c(1L, 2L, 3L), layer = "LSSS", seed = 19)
  expect_identical(dat, dgp(3, c(1L, 2L, 3L), layer = "LSSS", seed = 19))
  expect_equal(as.integer(table(dat$study)), c(2L, 4L, 6L))
  expect_equal(as.integer(table(dat$effect)), rep(2L, 6L))
  expect_equal(attr(dat, "truth")$n_effect_per_study, 1:3)
  expect_error(dgp(3, sd_sigma_study = 0), "sd_sigma_study")
  expect_error(dgp(3, sd_sigma_study = Inf), "sd_sigma_study")
  expect_error(dgp(3, sampling_rho = 0.2), "must be 0")
  expect_error(dgp(3, sampling_sd = -1), "sampling_sd")
  expect_error(dgp(3, beta_sigma = c(NA_real_, 0)), "beta_sigma")
  expect_error(dgp(3, beta_mu = c(0, Inf)), "beta_mu")
  expect_error(dgp(3, beta_sd_effect = matrix(c(1, 2))), "beta_sd_effect")
  expect_error(dgp(3, layer = "LSS", beta_sd_study = c(400, 0), seed = 4),
               "beta_sd_study")
  expect_error(dgp(3, layer = "DH", beta_sd_study = c(-400, 0), seed = 4),
               "beta_sd_study")
  expect_error(dgp(3, layer = "LSSS", beta_sd_effect = c(-400, 0), seed = 4),
               "beta_sd_effect")
  expect_error(dgp(3, layer = "L", beta_sigma = c(400, 0), seed = 4), "beta_sigma")
  expect_error(dgp(3, seed = -1), "seed")
})

test_that("meta_V fit summaries preserve target order, diagnostics and bias", {
  e <- wave11b_meta_v_env()
  fit <- wave11b_meta_v_fit()
  dat <- e$phase18_dgp_meta_v(4, seed = 22)
  out <- e$phase18_summarise_meta_v_fit(fit, dat, cell_id = "a", replicate = 2L,
                                       elapsed = 0.2, warnings = c("one", "two"))
  expect_identical(out$parameter, c("mu:(Intercept)", "mu:x", "sigma"))
  expect_equal(out$estimate, c(0.3, 0.4, 0.2))
  expect_equal(out$truth, c(0.2, 0.45, 0.25))
  expect_equal(out$error, out$estimate - out$truth)
  expect_equal(out$std.error, c(0.03, 0.04, 0.05))
  expect_true(all(out$converged & out$pdHess))
  expect_true(all(out$warning_count == 2L))
  expect_true(all(out$warnings == "one | two"))
  expect_true(all(out$nobs == 4L))
  expect_equal(out$interval_status, c("not_requested", "not_requested", "ok"))
  expect_equal(out$conf.low[3], 0.1)
  expect_equal(out$conf.high[3], 0.4)
  expect_true(all(is.na(out$conf.low[1:2])))
  fit$opt <- NULL
  fit$sdr <- NULL
  out <- e$phase18_summarise_meta_v_fit(fit, attr(dat, "truth"))
  expect_false(any(out$converged | out$pdHess))
})

test_that("meta_V summaries reject empty fits, invalid truth and unusable estimates", {
  e <- wave11b_meta_v_env()
  summarise <- e$phase18_summarise_meta_v_fit
  truth <- attr(e$phase18_dgp_meta_v(4, seed = 4), "truth")
  fit <- wave11b_meta_v_fit()
  expect_error(summarise(list(), truth), "fit")
  expect_error(summarise(fit, list(surface = "other")), "meta_V truth")
  expect_error(summarise(fit, data.frame(x = 1)), "meta_V truth")
  bad <- truth
  bad$beta_mu <- c(0, 1)
  expect_error(summarise(fit, bad), "beta_mu")
  bad <- truth
  bad$sigma <- Inf
  expect_error(summarise(fit, bad), "sigma")
  bad <- truth
  bad$known_v_type <- NULL
  expect_error(summarise(fit, bad), "known_v_type")
  for (value in list(numeric(), c(0.1, 0.2), NA_real_, NaN, Inf, -1, "0.1")) {
    bad <- fit
    bad$residual_sigma <- value
    expect_error(summarise(bad, truth), "constant residual sigma")
  }
  for (value in list(numeric(), 0, -1, NA_real_, Inf, 1.5, c(2, 3))) {
    bad <- fit
    bad$n <- value
    expect_error(summarise(bad, truth), "nobs")
  }
  bad <- fit
  bad$mu <- c(x = 1)
  expect_error(summarise(bad, truth), "location coefficients")
  bad$mu <- c("(Intercept)" = 0, x = Inf)
  expect_error(summarise(bad, truth), "finite location")
  bad <- fit
  bad$coef_error <- TRUE
  expect_error(summarise(bad, truth), "location coefficients")
  bad <- fit
  bad$mu[1] <- .Machine$double.xmax
  truth$beta_mu[1] <- -.Machine$double.xmax
  expect_error(summarise(bad, truth), "estimation errors")
})

test_that("sigma intervals distinguish boundary estimates from malformed diagnostics", {
  e <- wave11b_meta_v_env()
  interval <- e$phase18_meta_v_sigma_interval
  fit <- wave11b_meta_v_fit()
  for (status in c("wald", "wald_nonfinite")) {
    fit$ci <- data.frame(lower = 0, upper = Inf, conf.status = status)
    ci <- interval(fit)
    expect_identical(ci$status, "degenerate_zero_infinite")
    expect_identical(ci$conf_status, status)
    expect_equal(ci$lower, 0)
    expect_identical(ci$upper, Inf)
  }
  fit$residual_sigma <- 0
  dat <- e$phase18_dgp_meta_v(4, seed = 42)
  out <- e$phase18_summarise_meta_v_fit(fit, dat)
  expect_identical(out$interval_status[3], "degenerate_zero_infinite")
  expect_equal(out$estimate[3], 0)
  for (bad in list(
    NULL, data.frame(), data.frame(lower = 0, upper = 1),
    data.frame(lower = 0, upper = 1, conf.status = NA_character_),
    data.frame(lower = "0", upper = 1, conf.status = "wald"),
    data.frame(lower = c(0, 1), upper = c(1, 2), conf.status = "wald"),
    data.frame(lower = 2, upper = 1, conf.status = "wald"),
    data.frame(lower = -1, upper = 1, conf.status = "wald"),
    data.frame(lower = 0, upper = -Inf, conf.status = "wald"),
    data.frame(lower = NaN, upper = 1, conf.status = "wald"),
    data.frame(lower = 0, upper = Inf, conf.status = "other")
  )) {
    fit$ci <- bad
    ci <- interval(fit)
    expect_identical(ci$status, "failed")
    expect_length(ci$lower, 1L)
    expect_length(ci$upper, 1L)
    expect_length(ci$message, 1L)
  }
  fit$ci_error <- TRUE
  ci <- interval(fit)
  expect_identical(ci$status, "failed")
  expect_match(ci$message, "unavailable")
  expect_true(is.na(ci$lower) && is.na(ci$upper))
})

test_that("unavailable and degenerate standard errors do not corrupt summary rows", {
  e <- wave11b_meta_v_env()
  se <- e$phase18_meta_v_standard_errors
  fit <- wave11b_meta_v_fit()
  keys <- c("mu:x", "mu:(Intercept)", "sigma", "unknown")
  expect_equal(unname(se(fit, keys)), c(0.04, 0.03, 0.05, NA_real_))
  expect_identical(names(se(fit, keys)), keys)
  expect_length(se(fit, character()), 0L)
  for (report in list(NULL, list(), numeric(), "invalid", list(coefficients = 1),
                      list(coefficients = data.frame(), parameters = data.frame()))) {
    bad <- fit
    bad$report <- report
    expect_true(all(is.na(se(bad, keys))))
  }
  fit$report$coefficients$std_error <- c(-1, Inf)
  fit$report$parameters$std_error <- NaN
  expect_true(all(is.na(se(fit, keys))))
  fit$report$coefficients$std_error <- c("a", "b")
  fit$report$parameters$std_error <- "bad"
  expect_true(all(is.na(se(fit, keys))))
  fit$summary_error <- TRUE
  expect_true(all(is.na(se(fit, keys))))
  out <- e$phase18_summarise_meta_v_fit(fit, e$phase18_dgp_meta_v(4, seed = 1))
  expect_equal(nrow(out), 3L)
  expect_true(all(is.na(out$std.error)))
})

test_that("LSS summaries guard layer targets and retain unavailable diagnostics", {
  e <- wave11b_meta_v_env()
  summarise <- e$phase18_summarise_meta_v_lss_fit
  fit <- wave11b_meta_v_fit()
  dat <- e$phase18_dgp_meta_v_lss(2, 1, layer = "LSSS", seed = 12)
  truth <- attr(dat, "truth")
  supplied <- c("sd:study:(Intercept)" = -0.9, "sd:effect:z_effect" = 0.1)
  out <- summarise(fit, dat, layer_estimates = supplied, warnings = "diagnostic")
  expect_equal(nrow(out), 9L)
  expect_identical(out$parameter, e$phase18_meta_v_lss_targets(truth)$parameter)
  expect_equal(out$estimate[match(names(supplied), out$parameter)], unname(supplied))
  expect_equal(out$estimate[1:4], c(0.3, 0.4, -1, 0.2))
  expect_equal(out$error, out$estimate - out$truth)
  expect_true(all(out$converged & out$pdHess))
  expect_true(all(out$interval_status == "not_requested"))
  expect_true(all(is.na(out$std.error)))
  expect_true(all(is.na(out$estimate[!out$estimable_by_formula])))
  expect_true(all(out$warning_count == 1L))
  expect_error(summarise(list(), truth), "fit")
  expect_error(summarise(fit, list(surface = "wrong")), "truth")
  for (bad in list(1, c(a = 1, a = 2), setNames(1, ""), setNames(1, NA_character_),
                   c("mu:x" = Inf), c("mu:x" = NaN), c(unknown = 1), matrix(1))) {
    expect_error(summarise(fit, truth, layer_estimates = bad), "layer_estimates")
  }
  bad <- truth
  bad$layer <- "other"
  expect_error(e$phase18_meta_v_lss_targets(bad), "layer")
  bad <- truth
  bad$beta_sd_effect <- NULL
  expect_error(summarise(fit, bad), "beta_sd_effect")
  bad <- truth
  bad$beta_sigma[1] <- Inf
  expect_error(summarise(fit, bad), "beta_sigma")
  bad <- truth
  bad$sampling_sd <- 0
  expect_error(summarise(fit, bad), "sampling_sd")
  bad <- truth
  bad$known_v_type <- "other"
  expect_error(summarise(fit, bad), "known_v_type")
  bad <- truth
  bad$layer <- "DH"
  bad$sd_sigma_study <- NA_real_
  expect_error(summarise(fit, bad), "sd_sigma_study")
  bad <- fit
  bad$n <- 0
  expect_error(summarise(bad, truth), "nobs")
  bad <- fit
  bad$coef_error <- TRUE
  bad$opt <- NULL
  bad$sdr <- NULL
  missing <- summarise(bad, truth, layer_estimates = supplied)
  expect_true(all(is.na(missing$estimate[1:4])))
  expect_false(any(missing$converged | missing$pdHess))
  expect_equal(missing$estimate[match(names(supplied), missing$parameter)], unname(supplied))
  bad <- fit
  bad$mu <- c("(Intercept)" = 0.2, x = Inf)
  bad$sigma <- numeric()
  missing <- summarise(bad, truth)
  expect_equal(missing$estimate[1], 0.2)
  expect_true(all(is.na(missing$estimate[2:4])))
  bad$mu <- c(x = 1, x = 2)
  expect_true(all(is.na(summarise(bad, truth)$estimate)))
})

test_that("oracle input helpers validate shape, finiteness and covariance bounds", {
  e <- wave11b_meta_v_env()
  numeric_input <- e$meta_v_lss_oracle_numeric
  matrix_input <- e$meta_v_lss_oracle_matrix
  known <- e$meta_v_lss_oracle_known_v
  for (bad in list(NULL, numeric(), NA_real_, Inf, NaN, "1", matrix(1))) {
    expect_error(numeric_input(bad, "y"), "y")
  }
  expect_identical(numeric_input(1:3, "y"), as.numeric(1:3))
  for (bad in list(1:3, matrix("1"), matrix(Inf), matrix(numeric(), 0, 2),
                   matrix(numeric(), 2, 0))) {
    expect_error(matrix_input(bad, "X_mu"), "X_mu")
  }
  expect_error(matrix_input(diag(2), "X", n_row = 3), "3 rows")
  expect_error(matrix_input(diag(2), "X", n_col = 3), "3 columns")
  expect_error(matrix_input(diag(2), "X", n_col = NA_real_), "n_col")
  expect_error(matrix_input(diag(2), "X", n_row = 1.5), "n_row")
  for (bad in list(0, -1, 1.5, NA_real_, Inf, c(1, 2))) {
    expect_error(known(1, bad), "n")
  }
  expect_error(known(c(1, -1), 2), "non-negative")
  expect_error(known(c(1, Inf), 2), "finite")
  expect_error(known(1, 2), "per row")
  expect_error(known(matrix(1, 2, 3), 2), "columns")
  expect_error(known(matrix(c(1, 0, 0.2, 1), 2), 2), "symmetric")
  expect_error(known(diag(c(1, -1)), 2), "non-negative")
  expect_error(known(matrix(c(1, 2, 2, 1), 2), 2), "positive semidefinite")
  expect_error(known(matrix(c(0, 0.1, 0.1, 1), 2), 2), "positive semidefinite")
  indefinite <- matrix(-0.75, 3, 3)
  diag(indefinite) <- 1
  expect_error(known(indefinite, 3), "positive semidefinite")
  expect_equal(known(c(0, 0.25), 2), diag(c(0, 0.25)))
  expect_equal(known(matrix(1, 2, 2), 2), matrix(1, 2, 2))
  expect_equal(known(matrix(0, 2, 2), 2), matrix(0, 2, 2))
  expect_equal(known(0.4, 1), matrix(0.4))
})

test_that("oracle group covariance supports one level and validates complete layers", {
  e <- wave11b_meta_v_env()
  group_cov <- e$meta_v_lss_oracle_group_covariance
  expect_equal(group_cov(NULL, NULL, NULL, "study", 3), matrix(0, 3, 3))
  expect_error(group_cov(NULL, NULL, NULL, "study", 0), "n")
  expect_error(group_cov(NULL, NULL, NULL, NA_character_, 2), "layer")
  expect_error(group_cov(1:2, NULL, 0, "study", 2), "supplied together")
  for (bad in list(1, c(1, NA), c(1, Inf), matrix(1:2), list(1, 2))) {
    expect_error(group_cov(bad, matrix(1, 2, 1), 0, "study", 2), "study")
  }
  expect_error(group_cov(1:2, matrix(1), 0, "study", 2), "2 rows")
  expect_error(group_cov(1:2, diag(2), 0, "study", 2), "columns")
  expect_error(group_cov(1:2, matrix(1, 2, 1), Inf, "study", 2), "beta_sd_study")
  for (bad in c(-1000, -400, 400, 1000)) {
    expect_error(group_cov(rep(1, 2), matrix(1), bad, "effect", 2), "effect")
  }
  one <- group_cov(rep("a", 3), matrix(1), log(0.3), "study", 3)
  expect_equal(one, matrix(0.09, 3, 3))
  group <- factor(c("b", "a", "b", "a"), levels = c("a", "b", "unused"))
  actual <- group_cov(group, diag(2), log(c(0.2, 0.4)), "effect", 4)
  expected <- matrix(0, 4, 4)
  expected[c(1, 3), c(1, 3)] <- 0.16
  expected[c(2, 4), c(2, 4)] <- 0.04
  expect_equal(actual, expected)
  expect_equal(actual, t(actual))
})

test_that("oracle likelihood agrees with independent univariate and dense calculations", {
  e <- wave11b_meta_v_env()
  oracle <- e$meta_v_lss_oracle_loglik
  y <- c(-0.2, 0.3, 0.8, 0.1)
  X <- cbind(1, c(-1, 0, 1, 2))
  beta <- c(0.1, 0.2)
  Xs <- cbind(1, c(0.1, -0.1, 0.2, -0.2))
  bs <- c(log(0.4), 0.3)
  v <- c(0.01, 0.03, 0.02, 0.04)
  mu <- drop(X %*% beta)
  residual_var <- exp(2 * drop(Xs %*% bs))
  simple <- oracle(y, X, beta, v, Xs, bs)
  expect_equal(simple, sum(stats::dnorm(y, mu, sqrt(v + residual_var), log = TRUE)),
               tolerance = 1e-12)
  expect_equal(simple, oracle(y, X, beta, diag(v), Xs, bs), tolerance = 1e-12)
  expect_equal(oracle(0.2, matrix(1), 0.1, 0, matrix(1), log(0.3)),
               stats::dnorm(0.2, 0.1, 0.3, log = TRUE), tolerance = 1e-12)
  V <- e$phase18_make_meta_v(4, "dense", 0.1, -0.3)
  study <- c(1, 1, 2, 2)
  effect <- c(1, 2, 3, 4)
  actual <- oracle(y, X, beta, V, Xs, bs,
                   study = study, X_sd_study = diag(2), beta_sd_study = log(c(0.2, 0.3)),
                   effect = effect, X_sd_effect = matrix(1, 4, 1), beta_sd_effect = log(0.1))
  C <- V + diag(residual_var + 0.01)
  C[1:2, 1:2] <- C[1:2, 1:2] + 0.04
  C[3:4, 3:4] <- C[3:4, 3:4] + 0.09
  residual <- y - mu
  expected <- -0.5 * (length(y) * log(2 * pi) +
    as.numeric(determinant(C, logarithm = TRUE)$modulus) +
    drop(crossprod(residual, solve(C, residual))))
  expect_equal(actual, expected, tolerance = 1e-11)
  singular <- matrix(0.02, 4, 4)
  expect_true(is.finite(oracle(y, X, beta, singular, Xs, bs)))
  expect_true(is.finite(oracle(y, X, beta, v, Xs, bs,
                               study = rep(1, 4), X_sd_study = matrix(1),
                               beta_sd_study = log(0.2))))
})

test_that("oracle rejects non-finite models and protects representable extreme likelihoods", {
  e <- wave11b_meta_v_env()
  oracle <- e$meta_v_lss_oracle_loglik
  X <- matrix(1, 2, 1)
  expect_error(oracle(numeric(), X, 0, c(0, 0), X, 0), "y")
  expect_error(oracle(c(0, Inf), X, 0, c(0, 0), X, 0), "y")
  expect_error(oracle(c(0, 1), X, c(0, 1), c(0, 0), X, 0), "X_mu.*columns")
  expect_error(oracle(c(0, 1), X, 0, c(0, 0), X, c(0, 1)), "X_sigma.*columns")
  expect_error(oracle(c(0, 1), X, 0, c(0, 0), X, Inf), "beta_sigma")
  expect_error(oracle(c(0, 1), X, 0, c(0, 0), X, 0, study = 1:2), "together")
  for (bad in c(-1000, -400, 400, 1000)) {
    expect_error(oracle(c(0, 1), X, 0, c(0, 0), X, bad), "residual-scale")
  }
  expect_error(oracle(0, matrix(2), .Machine$double.xmax, 0, matrix(1), 0),
               "residuals")
  expect_error(oracle(0, matrix(1), 0, .Machine$double.xmax, matrix(1), log(1e154)),
               "covariance")
  expect_error(oracle(1e200, matrix(1), 0, 0, matrix(1), 0), "log likelihood")
  extreme <- oracle(1.5e154, matrix(1), 0, 0, matrix(1), 0)
  expect_true(is.finite(extreme))
  expect_equal(extreme / 1e308, -1.125, tolerance = 1e-12)
  small <- oracle(0, matrix(1), 0, 0, matrix(1), log(1e-100))
  expect_equal(small, stats::dnorm(0, 0, 1e-100, log = TRUE), tolerance = 1e-12)
  # The residual contribution is lost to rounding at this scale. A singular
  # model-implied covariance must not pass through a failed factorization.
  expect_error(oracle(c(0, 0), X, 0, matrix(1, 2, 2), X, log(1e-100)),
               "positive definite")
})
