wave11b_sim_env <- function() {
  env <- new.env(parent = environment(wave11b_sim_env))
  scripts <- c(
    "sim/R/sim_utils.R",
    "sim/dgp/sim_dgp_biv_rho12.R",
    "sim/dgp/sim_dgp_gaussian_mu_random_slope.R",
    "sim/fit/sim_summarise_biv_rho12.R",
    "sim/fit/sim_summarise_gaussian_mu_random_slope.R"
  )
  for (script in scripts) {
    path <- system.file(script, package = "drmTMB")
    if (!nzchar(path) || !file.exists(path)) {
      path <- file.path(testthat::test_path("..", ".."), "inst", script)
    }
    sys.source(path, envir = env)
  }
  env
}

wave11b_preserve_seed <- function(code) {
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

wave11b_fit_env <- function() {
  env <- wave11b_sim_env()
  env$phase18_bootstrap_interval_columns <- function(out, ..., nsim) {
    stopifnot(nsim == 0L)
    out
  }
  env$phase18_profile_interval_columns <- function(out, ..., parameters) {
    out$profile_requested <- out$parameter %in% parameters
    out
  }
  env$summary <- function(object, ...) {
    if (isTRUE(object[["summary_error"]])) {
      stop("summary unavailable")
    }
    list(coefficients = object[["se_table"]])
  }
  # Keep these methods local to the sourced simulation environment. Distinct
  # coefficient vectors expose accidental swaps of distributional parameters.
  env$coef.wave11b_fit <- function(object, ..., dpar) {
    if (!dpar %in% names(object[["coefficients"]])) {
      stop("unexpected distributional parameter: ", dpar)
    }
    object[["coefficients"]][[dpar]]
  }
  env$nobs.wave11b_fit <- function(object, ...) {
    if (isTRUE(object[["nobs_error"]])) {
      stop("nobs unavailable")
    }
    object[["reported_nobs"]]
  }
  env
}

wave11b_mock_fit <- function(truth) {
  if (identical(truth[["surface"]], "biv_rho12")) {
    coefficients <- list(
      mu1 = c(x = 0.31, "(Intercept)" = 0.21),
      mu2 = c("(Intercept)" = -0.42, x = 0.52),
      sigma1 = c(z1 = 0.13, "(Intercept)" = -0.23),
      sigma2 = c("(Intercept)" = 0.34, z2 = -0.24),
      rho12 = c(w = 0.45, "(Intercept)" = -0.15)
    )
  } else {
    coefficients <- list(
      mu = c(x2 = -0.35, "(Intercept)" = 0.23, x1 = 0.55),
      sigma = c("(Intercept)" = log(0.7))
    )
  }
  structure(list(
    coefficients = coefficients,
    reported_nobs = 12L,
    sdpars = list(mu = truth[["sd"]]),
    corpars = list(re_cov = truth[["cor"]]),
    opt = list(convergence = 0L),
    sdr = list(pdHess = TRUE),
    se_table = data.frame(std_error = numeric())
  ), class = "wave11b_fit")
}

test_that("rho12 condition grids validate counts, scales and finite coefficients", {
  e <- wave11b_sim_env()
  conditions <- e$phase18_biv_rho12_conditions()
  expect_equal(nrow(conditions), 32L)
  expect_type(conditions$n, "integer")
  expect_named(conditions, c(
    "n", "delta0", "delta1", "sigma_ratio", "rho_xw",
    "beta_mu1_intercept", "beta_mu1_x", "beta_mu2_intercept",
    "beta_mu2_x", "beta_sigma1_intercept", "beta_sigma1_z", "beta_sigma2_z"
  ))
  small <- e$phase18_biv_rho12_conditions(
    n = c(3, 4), delta0 = 0, delta1 = 0, sigma_ratio = 1,
    rho_xw = 0, beta_mu1_x = c(0.2, 0.4)
  )
  expect_identical(small$n, 3:4)
  expect_equal(small$beta_mu1_x, c(0.2, 0.4))
  recycled <- e$phase18_biv_rho12_conditions(
    n = c(a = 3L, b = 4L), delta0 = c(0L, 1L), delta1 = 0L,
    sigma_ratio = 1L, rho_xw = 0L, beta_mu1_x = c(a = 1L, b = 2L)
  )
  expect_identical(recycled$n, rep(3:4, 2L))
  expect_equal(unname(recycled$beta_mu1_x), rep(1:2, 2L))
  for (bad in list(NULL, 0, -1, 1.5, Inf, NaN, NA_real_, numeric(), "3", TRUE,
                   factor("3"), c(3, 4.5), .Machine$integer.max + 1, matrix(3))) {
    expect_error(e$phase18_biv_rho12_conditions(n = bad), "`n`")
  }
  for (bad in list(0, -1, Inf, NA_real_, c(1, 0), numeric(), "1")) {
    expect_error(e$phase18_biv_rho12_conditions(sigma_ratio = bad), "sigma_ratio")
  }
  for (bad in list(-1, 1, 1.01, c(0, -1), NA_real_, Inf, "0")) {
    expect_error(e$phase18_biv_rho12_conditions(rho_xw = bad), "rho_xw")
  }
  for (name in c("delta0", "delta1", "beta_mu1_intercept", "beta_mu1_x",
                 "beta_mu2_intercept", "beta_mu2_x", "beta_sigma1_intercept",
                 "beta_sigma1_z", "beta_sigma2_z")) {
    for (bad in list(Inf, numeric(), matrix(1))) {
      args <- stats::setNames(list(bad), name)
      expect_error(do.call(e$phase18_biv_rho12_conditions, args), name)
    }
  }
  expect_error(e$phase18_biv_rho12_conditions(beta_mu1_x = 1:3), "beta_mu1_x")
  expect_error(e$phase18_biv_rho12_conditions(beta_sigma1_intercept = -1000), "scale")
  expect_error(e$phase18_biv_rho12_conditions(beta_sigma1_intercept = 1000), "scale")
  expect_error(e$phase18_biv_rho12_conditions(
    beta_sigma1_intercept = 700, sigma_ratio = 1e100
  ), "scale")
  expect_error(e$phase18_biv_rho12_conditions(
    n = rep(1L, 50000L), delta0 = numeric(50000L)
  ), "grid is too large")
})

test_that("rho12 draws preserve coefficient names and reconstruct grid truth", {
  e <- wave11b_sim_env()
  dat <- e$phase18_dgp_biv_rho12(
    40L, beta_mu1 = c(x = 0.3, "(Intercept)" = 0.2),
    beta_mu2 = c(-0.1, 0.4), rho_xw = -0.5, seed = 81L,
    cell_id = "biv", replicate = 2L
  )
  truth <- attr(dat, "truth", exact = TRUE)
  expect_identical(truth$surface, "biv_rho12")
  expect_named(truth$beta_mu1, c("(Intercept)", "x"))
  expect_named(truth$beta_mu2, c("(Intercept)", "x"))
  expect_equal(dat$mu1, 0.2 + 0.3 * dat$x)
  expect_equal(dat$mu2, -0.1 + 0.4 * dat$x)
  expect_equal(nrow(dat), 40L)
  expect_true(all(dat$cell_id == "biv" & dat$replicate == 2L))
  expect_true(all(is.finite(dat$y1) & is.finite(dat$y2)))
  expect_true(all(dat$sigma1 > 0 & dat$sigma2 > 0 & abs(dat$rho12) < 1))
  expect_equal(dat$residual_covariance, dat$rho12 * dat$sigma1 * dat$sigma2)
  grid <- dat[c("x", "z1", "z2", "w")]
  expected <- e$phase18_biv_rho12_grid_truth(truth, grid)
  for (name in c("mu1", "mu2", "sigma1", "sigma2", "rho12", "residual_covariance")) {
    expect_equal(expected[[name]], dat[[name]])
  }
  empty <- e$phase18_biv_rho12_grid_truth(truth, grid[FALSE, , drop = FALSE])
  expect_equal(nrow(empty), 0L)
  expect_named(empty, names(expected))
  expect_type(empty$rho12, "double")
  extreme <- e$phase18_dgp_biv_rho12(1L, beta_rho12 = c(1000, 0), seed = 8L)
  expect_equal(extreme$rho12, 0.999999)
  expect_true(abs(extreme$rho12) < 1)
  unnamed <- e$phase18_dgp_biv_rho12(
    c(n = 3), beta_mu1 = stats::setNames(1:2, c("", "")),
    rho_xw = c(rho = 0), seed = c(seed = 8L)
  )
  expect_equal(unnamed$mu1, 1 + 2 * unnamed$x)
  expect_named(attr(unnamed, "truth")$beta_mu1, c("(Intercept)", "x"))
})

test_that("rho12 draws reject malformed inputs and numerical overflow", {
  e <- wave11b_sim_env()
  for (bad in list(NULL, 0, -1, 1.5, Inf, NA_real_, numeric(), 1:2, "3", TRUE,
                   .Machine$integer.max + 1, matrix(3))) {
    expect_error(e$phase18_dgp_biv_rho12(bad), "positive whole number")
  }
  for (bad in list(-1, 1, 2, NA_real_, Inf, c(0, 0.2), matrix(0))) {
    expect_error(e$phase18_dgp_biv_rho12(3L, rho_xw = bad), "rho_xw")
  }
  for (name in c("beta_mu1", "beta_mu2", "beta_sigma1", "beta_sigma2", "beta_rho12")) {
    for (bad in list(c(1, Inf), c(NA_real_, 0), 1, "a", matrix(1:2),
                     c(a = 1, b = 2), c(a = 1, 2), c(x = 1, x = 2),
                     stats::setNames(1:2, c(NA_character_, "x")))) {
      args <- c(list(n = 3L), stats::setNames(list(bad), name))
      expect_error(do.call(e$phase18_dgp_biv_rho12, args), name)
    }
  }
  expect_error(e$phase18_dgp_biv_rho12(4L, beta_sigma1 = c(-1000, 0), seed = 1L), "sigma1")
  expect_error(e$phase18_dgp_biv_rho12(4L, beta_sigma2 = c(1000, 0), seed = 1L), "sigma2")
  expect_error(e$phase18_dgp_biv_rho12(
    4L, beta_sigma1 = c(500, 0), beta_sigma2 = c(500, 0),
    beta_rho12 = c(1, 0), seed = 1L
  ), "covariance")
  expect_error(e$phase18_dgp_biv_rho12(
    100L, beta_mu1 = c(0, .Machine$double.xmax), seed = 1L
  ), "beta_mu1")
  expect_error(e$phase18_dgp_biv_rho12(
    100L, beta_rho12 = c(0, .Machine$double.xmax), seed = 1L
  ), "beta_rho12")
})

test_that("random-slope conditions validate group sizes and every scalar component", {
  e <- wave11b_sim_env()
  conditions <- e$phase18_gaussian_mu_rs_conditions()
  expect_equal(nrow(conditions), 4L)
  expect_type(conditions$n_group, "integer")
  expect_type(conditions$n_per_group, "integer")
  expect_equal(conditions$n_group, c(24L, 40L, 24L, 40L))
  expect_equal(conditions$n_per_group, c(7L, 7L, 10L, 10L))
  varied <- e$phase18_gaussian_mu_rs_conditions(sd_x1 = c(0.1, 0.2))
  expect_equal(varied$sd_x1, rep(c(0.1, 0.2), 2L))
  named <- e$phase18_gaussian_mu_rs_conditions(
    n_group = c(a = 2, b = 3), n_per_group = c(1L, 2L),
    beta_mu_x1 = c(first = 1L, second = 2L), sigma = c(scale = 1L)
  )
  expect_identical(named$n_group, rep(2:3, 2L))
  expect_equal(unname(named$beta_mu_x1), rep(1:2, 2L))
  expect_equal(unname(named$sigma), rep(1L, 4L))
  for (bad in list(NULL, 0, -1, 1.5, Inf, NaN, NA_real_, numeric(), TRUE, "2",
                   factor("2"), c(2, -1), .Machine$integer.max + 1, matrix(2))) {
    expect_error(e$phase18_gaussian_mu_rs_conditions(n_group = bad), "n_group")
    expect_error(e$phase18_gaussian_mu_rs_conditions(n_per_group = bad), "n_per_group")
  }
  expect_error(e$phase18_gaussian_mu_rs_conditions(50000L, 50000L), "n_group")
  expect_error(e$phase18_gaussian_mu_rs_conditions(
    rep(1L, 50000L), rep(1L, 50000L)
  ), "grid is too large")
  for (name in c("sd_intercept", "sd_x1", "sd_x2", "sigma")) {
    for (bad in list(0, -1, Inf, NA_real_, 1e-300, 1e300, "1", numeric(), matrix(1))) {
      args <- stats::setNames(list(bad), name)
      expect_error(do.call(e$phase18_gaussian_mu_rs_conditions, args), name)
    }
  }
  for (name in c("cor_intercept_x1", "cor_intercept_x2", "cor_x1_x2")) {
    for (bad in list(-1, 1, NA_real_, Inf, "0", numeric(), matrix(0))) {
      args <- stats::setNames(list(bad), name)
      expect_error(do.call(e$phase18_gaussian_mu_rs_conditions, args), name)
    }
  }
  for (name in c("beta_mu_intercept", "beta_mu_x1", "beta_mu_x2")) {
    args <- stats::setNames(list(NaN), name)
    expect_error(do.call(e$phase18_gaussian_mu_rs_conditions, args), name)
  }
  expect_error(e$phase18_gaussian_mu_rs_conditions(beta_mu_x1 = 1:3), "beta_mu_x1")
  expect_error(e$phase18_gaussian_mu_rs_conditions(
    cor_intercept_x1 = 0.99, cor_intercept_x2 = 0.99, cor_x1_x2 = -0.99
  ), "positive-definite")
  expect_error(e$phase18_gaussian_mu_rs_conditions(
    cor_intercept_x1 = c(0, 0.99), cor_intercept_x2 = c(0, 0.99),
    cor_x1_x2 = c(0, -0.99)
  ), "positive-definite")
})

test_that("random-slope draws preserve grouping, truth and correlation order", {
  e <- wave11b_sim_env()
  dat <- e$phase18_dgp_gaussian_mu_rs(
    4L, 3L, beta_mu = c(x2 = -0.35, x1 = 0.55, "(Intercept)" = 0.2),
    sd = c(0.45, 0.3, 0.24), cor = c(0.25, -0.15, 0.1),
    seed = 91L, cell_id = "rs", replicate = 4L
  )
  truth <- attr(dat, "truth", exact = TRUE)
  expect_named(dat, c("y", "x1", "x2", "id", "mu", "sigma", "cell_id", "replicate"))
  expect_identical(truth$surface, "gaussian_mu_random_slope")
  expect_named(truth$beta_mu, c("(Intercept)", "x1", "x2"))
  expect_equal(unname(truth$beta_mu), c(0.2, 0.55, -0.35))
  expect_named(truth$sd, paste0("(1 + x1 + x2 | id):", names(truth$beta_mu)))
  expect_equal(unname(truth$sd), c(0.45, 0.3, 0.24))
  expect_equal(truth$n_group, 4L)
  expect_equal(truth$n_per_group, 3L)
  expect_equal(nrow(dat), 12L)
  expect_true(is.factor(dat$id))
  expect_equal(as.integer(table(dat$id)), rep(3L, 4L))
  expect_equal(dat$x1, rep(c(-1, 0, 1), 4L))
  expect_true(all(is.finite(dat$mu) & is.finite(dat$y)))
  expect_true(all(dat$sigma == 0.7 & dat$cell_id == "rs" & dat$replicate == 4L))
  corr <- e$phase18_gaussian_mu_rs_corr(rev(truth$cor))
  expect_equal(corr, t(corr))
  expect_equal(unname(diag(corr)), rep(1, 3L))
  expect_equal(corr[lower.tri(corr)], c(0.25, -0.15, 0.1))
  expect_true(all(eigen(corr, symmetric = TRUE, only.values = TRUE)$values > 0))
  one <- e$phase18_dgp_gaussian_mu_rs(1L, 1L, seed = 3L)
  expect_equal(nrow(one), 1L)
  expect_true(is.finite(one$y))
  named <- e$phase18_dgp_gaussian_mu_rs(
    c(groups = 2), c(size = 3), sigma = c(scale = 1), seed = c(seed = 3L),
    beta_mu = stats::setNames(1:3, rep("", 3L))
  )
  expect_equal(nrow(named), 6L)
  expect_named(attr(named, "truth")$beta_mu, c("(Intercept)", "x1", "x2"))
  expect_equal(unname(attr(named, "truth")$beta_mu), 1:3)
})

test_that("random-slope draws reject invalid dimensions and covariance inputs", {
  e <- wave11b_sim_env()
  for (bad in list(0, -1, 1.5, Inf, NA_real_, numeric(), 1:2, TRUE, "2", matrix(2))) {
    expect_error(e$phase18_dgp_gaussian_mu_rs(bad, 3L), "n_group")
    expect_error(e$phase18_dgp_gaussian_mu_rs(3L, bad), "n_per_group")
  }
  expect_error(e$phase18_dgp_gaussian_mu_rs(50000L, 50000L), "n_per_group")
  expect_error(e$phase18_dgp_gaussian_mu_rs(.Machine$integer.max, 1L), "n_group")
  for (bad in list(0, -1, Inf, NaN, NA_real_, numeric(), 1:2, matrix(1),
                   1e-300, 1e300)) {
    expect_error(e$phase18_dgp_gaussian_mu_rs(2L, 3L, sigma = bad), "sigma")
  }
  for (bad in list(c(0, 1, 1), c(-1, 1, 1), c(1e-300, 1, 1), c(1e300, 1, 1))) {
    expect_error(e$phase18_dgp_gaussian_mu_rs(2L, 3L, sd = bad), "sd")
  }
  for (name in c("beta_mu", "sd", "cor")) {
    for (bad in list(c(1, 2), c(0.1, 0.2, Inf), c(NA_real_, 0.2, 0.3),
                     matrix(1:3), c(a = 1, b = 2, c = 3), c(a = 1, 2, 3),
                     c(x1 = 1, x1 = 2, x2 = 3),
                     stats::setNames(1:3, c(NA_character_, "x1", "x2")))) {
      args <- c(list(n_group = 2L, n_per_group = 3L), stats::setNames(list(bad), name))
      expect_error(do.call(e$phase18_dgp_gaussian_mu_rs, args), name)
    }
  }
  for (bad in list(c(1, 0, 0), c(0, -1, 0), c(0, 0, 1.1))) {
    expect_error(e$phase18_gaussian_mu_rs_corr(bad), "absolute value below 1")
  }
  expect_error(e$phase18_gaussian_mu_rs_corr(c(0.99, 0.99, -0.99)), "positive-definite")
  expect_error(e$phase18_gaussian_mu_rs_corr(rep(-0.5, 3L)), "positive-definite")
  expect_error(e$phase18_gaussian_mu_rs_corr(c(1 - 1e-10, 0, 0)), "positive-definite")
  expect_error(e$phase18_dgp_gaussian_mu_rs(
    10L, 10L, beta_mu = c(0, 0, .Machine$double.xmax), seed = 1L
  ), "beta_mu")
})

test_that("both seeded generators restore existing RNG state on success and error", {
  e <- wave11b_sim_env()
  wave11b_preserve_seed({
    set.seed(190L)
    before <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    a <- e$phase18_dgp_biv_rho12(12L, seed = 71L)
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    expect_identical(a, e$phase18_dgp_biv_rho12(12L, seed = 71L))
    expect_false(identical(a$y1, e$phase18_dgp_biv_rho12(12L, seed = 72L)$y1))
    b <- e$phase18_dgp_gaussian_mu_rs(3L, 4L, seed = 71L)
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    expect_identical(b, e$phase18_dgp_gaussian_mu_rs(3L, 4L, seed = 71L))
    expect_false(identical(b$y, e$phase18_dgp_gaussian_mu_rs(3L, 4L, seed = 72L)$y))
    expect_error(e$phase18_dgp_biv_rho12(4L, beta_sigma1 = c(-1000, 0), seed = 1L), "sigma1")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    expect_error(e$phase18_dgp_gaussian_mu_rs(
      10L, 10L, beta_mu = c(0, 0, .Machine$double.xmax), seed = 1L
    ), "beta_mu")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    for (bad in list(0, -1, 1.5, Inf, NA_real_, numeric(), 1:2, "1", TRUE,
                     matrix(1L), .Machine$integer.max + 1)) {
      expect_error(e$phase18_dgp_biv_rho12(3L, seed = bad), "seed")
      expect_error(e$phase18_dgp_gaussian_mu_rs(2L, 3L, seed = bad), "seed")
    }
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    invisible(e$phase18_dgp_biv_rho12(3L, seed = NULL))
    after <- get(".Random.seed", envir = .GlobalEnv)
    expect_false(identical(after, before))
    invisible(e$phase18_dgp_gaussian_mu_rs(2L, 3L, seed = NULL))
    expect_false(identical(get(".Random.seed", envir = .GlobalEnv), after))
    set.seed(190L)
    expected <- stats::runif(5L)
    set.seed(190L)
    invisible(e$phase18_dgp_biv_rho12(3L, seed = 71L))
    invisible(e$phase18_dgp_gaussian_mu_rs(2L, 3L, seed = 72L))
    expect_identical(stats::runif(5L), expected)
  })
})

test_that("both generators safely restore an initially absent RNG seed", {
  e <- wave11b_sim_env()
  wave11b_preserve_seed({
    if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
      rm(list = ".Random.seed", envir = .GlobalEnv)
    }
    has_seed <- function() exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_silent(invisible(e$phase18_dgp_biv_rho12(4L, seed = 23L)))
    expect_false(has_seed())
    expect_silent(invisible(e$phase18_dgp_gaussian_mu_rs(2L, 3L, seed = 23L)))
    expect_false(has_seed())
    expect_error(e$phase18_dgp_biv_rho12(4L, beta_sigma1 = c(1000, 0), seed = 1L), "sigma1")
    expect_false(has_seed())
    expect_error(e$phase18_dgp_gaussian_mu_rs(
      10L, 10L, beta_mu = c(0, 0, .Machine$double.xmax), seed = 1L
    ), "beta_mu")
    expect_false(has_seed())
    expect_error(e$phase18_dgp_biv_rho12(3L, seed = 0), "seed")
    expect_false(has_seed())
    expect_error(e$phase18_dgp_gaussian_mu_rs(2L, 3L, seed = 0), "seed")
    expect_false(has_seed())
    e$set.seed <- function(seed) {
      base::set.seed(seed)
      rm(list = ".Random.seed", envir = .GlobalEnv)
      stop("seed callback failed")
    }
    expect_error(e$phase18_dgp_biv_rho12(3L, seed = 2L), "seed callback failed")
    expect_false(has_seed())
    expect_error(e$phase18_dgp_gaussian_mu_rs(2L, 3L, seed = 2L), "seed callback failed")
    expect_false(has_seed())
    set.seed(91L)
    before <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    expect_error(e$phase18_dgp_biv_rho12(3L, seed = 2L), "seed callback failed")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    expect_error(e$phase18_dgp_gaussian_mu_rs(2L, 3L, seed = 2L), "seed callback failed")
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
  })
})

test_that("rho12 grid truth checks required numeric columns and truth components", {
  e <- wave11b_sim_env()
  dat <- e$phase18_dgp_biv_rho12(6L, seed = 9L)
  truth <- attr(dat, "truth")
  grid <- dat[c("x", "z1", "z2", "w")]
  expect_error(e$phase18_biv_rho12_grid_truth(NULL, grid), "truth")
  expect_error(e$phase18_biv_rho12_grid_truth(truth, as.list(grid)), "data frame")
  int_grid <- data.frame(x = 1:3, z1 = 0L, z2 = 0L, w = 0L, label = factor(letters[1:3]))
  int_out <- e$phase18_biv_rho12_grid_truth(truth, int_grid)
  expect_identical(int_out$label, int_grid$label)
  expect_equal(int_out$mu1, unname(truth$beta_mu1[1L] + truth$beta_mu1[2L] * 1:3))
  expect_equal(int_out$rho12, rep(0.999999 * tanh(truth$beta_rho12[[1L]]), 3L))
  for (name in names(grid)) {
    bad <- grid
    bad[[name]] <- NULL
    expect_error(e$phase18_biv_rho12_grid_truth(truth, bad), name)
    for (value in list(rep("0", 6L), factor(rep("0", 6L)), rep(TRUE, 6L),
                       rep(NA_real_, 6L), c(Inf, rep(0, 5L)), matrix(0, 6L, 1L))) {
      bad <- grid
      bad[[name]] <- value
      expect_error(e$phase18_biv_rho12_grid_truth(truth, bad), name)
    }
  }
  duplicate <- grid
  duplicate$other <- duplicate$x
  names(duplicate)[5L] <- "x"
  expect_error(e$phase18_biv_rho12_grid_truth(truth, duplicate), "unique")
  for (name in c("beta_mu1", "beta_mu2", "beta_sigma1", "beta_sigma2", "beta_rho12")) {
    for (value in list(NULL, c(1, 2), c(a = 1, b = 2), c(NA_real_, 1), "a")) {
      bad <- truth
      bad[[name]] <- value
      expect_error(e$phase18_biv_rho12_grid_truth(bad, grid), name)
      expect_error(e$phase18_summarise_biv_rho12_fit(NULL, bad), name)
    }
    bad <- truth
    names(bad)[names(bad) == name] <- paste0(name, "_other")
    expect_error(e$phase18_biv_rho12_grid_truth(bad, grid), name)
  }
  bad <- truth
  bad$beta_sigma1[] <- c(1000, 0)
  expect_error(e$phase18_biv_rho12_grid_truth(bad, grid), "sigma1")
  bad <- truth
  bad$beta_sigma2[] <- c(-1000, 0)
  expect_error(e$phase18_biv_rho12_grid_truth(bad, grid), "sigma2")
  bad <- truth
  bad$beta_rho12[] <- c(0, .Machine$double.xmax)
  grid$w <- 2
  expect_error(e$phase18_biv_rho12_grid_truth(bad, grid), "rho12")
  bad <- truth
  bad$beta_mu1[] <- c(0, .Machine$double.xmax)
  grid$x <- 2
  expect_error(e$phase18_biv_rho12_grid_truth(bad, grid), "means")
  bad <- truth
  bad$beta_sigma1[] <- c(500, 0)
  bad$beta_sigma2[] <- c(500, 0)
  expect_error(e$phase18_biv_rho12_grid_truth(bad, grid), "covariance")
})

test_that("rho12 bootstrap refits validate inputs without fitting a model", {
  e <- wave11b_fit_env()
  dat <- e$phase18_dgp_biv_rho12(6L, seed = 9L)
  original <- dat
  truth <- attr(dat, "truth")
  simulations <- data.frame(sim_1_y1 = 1:6, sim_1_y2 = 6:1)
  refit <- e$phase18_biv_rho12_bootstrap_refit(dat)
  for (bad_index in list(NULL, 0L, -1L, 1.5, NA_real_, NaN, Inf, numeric(),
                         1:2, TRUE, "1", matrix(1), .Machine$integer.max + 1)) {
    expect_error(refit(NULL, simulations, bad_index), "index")
  }
  expect_error(refit(NULL, simulations, 2L), "sim_2_y1")
  expect_error(refit(NULL, simulations[1L], 1L), "sim_1_y2")
  expect_error(refit(NULL, simulations[-1L, , drop = FALSE], 1L), "one value per observation")
  expect_error(refit(NULL, NULL, 1L), "simulations")
  duplicate <- c(as.list(simulations), list(sim_1_y1 = 1:6))
  expect_error(refit(NULL, duplicate, 1L), "sim_1_y1")
  for (value in list("bad", factor(1:6), matrix(1:6), 1, numeric(), c(Inf, 2:6))) {
    bad <- as.list(simulations)
    bad$sim_1_y2 <- value
    expect_error(refit(NULL, bad, 1L), "sim_1_y2")
  }
  bad <- simulations
  bad$sim_1_y1[1L] <- Inf
  expect_error(refit(NULL, bad, 1L), "sim_1_y1")
  bad <- dat
  bad$w <- NULL
  expect_error(e$phase18_biv_rho12_bootstrap_refit(bad)(NULL, simulations, 1L), "w")
  empty <- dat[FALSE, , drop = FALSE]
  expect_error(e$phase18_biv_rho12_bootstrap_refit(empty)(NULL, simulations, 1L), "observations")
  expect_error(e$phase18_summarise_biv_rho12_fit(NULL, truth, bootstrap_nsim = 1L), "data frame")
  for (bad_n in list(NULL, -1, 0.5, NA_real_, Inf, 1:2, "0", matrix(0),
                     numeric(), .Machine$integer.max + 1)) {
    expect_error(e$phase18_summarise_biv_rho12_fit(NULL, dat, bootstrap_nsim = bad_n), "bootstrap_nsim")
  }
  e$drmTMB <- function(formula, family, data) data
  out <- refit(NULL, simulations, 1L)
  expect_identical(out$y1, 1:6)
  expect_identical(out$y2, 6:1)
  expect_identical(out$x, dat$x)
  expect_identical(dat, original)
  simulations$sim_2_y1 <- 11:16
  simulations$sim_2_y2 <- 16:11
  second <- refit(NULL, as.list(simulations), c(index = 2))
  expect_identical(second$y1, 11:16)
  expect_identical(second$y2, 16:11)
  expect_identical(out$y1, 1:6)
  expect_identical(dat, original)
})

test_that("random-slope truth validation rejects malformed and impossible parameters", {
  e <- wave11b_fit_env()
  dat <- e$phase18_dgp_gaussian_mu_rs(3L, 4L, seed = 2L)
  truth <- attr(dat, "truth")
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, NULL), "truth")
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, data.frame()), "truth")
  for (name in c("beta_mu", "sd", "cor")) {
    for (value in list(NULL, 1:3, c(a = 1, b = 2, c = 3), "bad", numeric())) {
      bad <- truth
      bad[[name]] <- value
      expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, bad), name)
    }
    bad <- truth
    bad[[name]][1L] <- Inf
    expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, bad), name)
    bad <- truth
    names(bad)[names(bad) == name] <- paste0(name, "_other")
    expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, bad), name)
  }
  for (value in list(NULL, 0, -1, Inf, NA_real_, "1", 1:2, 1e-300, 1e300, matrix(1))) {
    bad <- truth
    bad$sigma <- value
    expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, bad), "sigma")
  }
  bad <- truth
  bad$sd[1L] <- 0
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, bad), "sd")
  bad <- truth
  bad$cor[1L] <- 1
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, bad), "cor")
  bad$cor[] <- c(0.99, 0.99, -0.99)
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(NULL, bad), "positive-definite")
})

test_that("both standard-error helpers preserve alignment and typed missing values", {
  e <- wave11b_fit_env()
  helpers <- list(e$phase18_biv_rho12_fixed_effect_se, e$phase18_gaussian_mu_rs_std_error)
  parameter <- c("b", "absent", "a", "c", "d", "e", "f")
  table <- data.frame(
    std_error = c(0.1, 0.2, NA_real_, Inf, 0, -0.3),
    row.names = c("a", "b", "c", "d", "e", "f")
  )
  for (helper in helpers) {
    out <- helper(list(se_table = table), parameter)
    expect_named(out, parameter)
    expect_type(out, "double")
    expect_equal(unname(out), c(0.2, NA_real_, 0.1, rep(NA_real_, 4L)))
    expect_length(helper(list(se_table = table), character()), 0L)
    repeated <- helper(list(se_table = table), c("a", "a", "b"))
    expect_equal(unname(repeated), c(0.1, 0.1, 0.2))
    integer_table <- data.frame(std_error = 1L, row.names = "a")
    expect_identical(unname(helper(list(se_table = integer_table), "a")), 1)
    for (bad in list(NULL, data.frame(), data.frame(estimate = 1),
                     data.frame(std_error = "bad"), data.frame(std_error = NA_real_),
                     data.frame(std_error_other = 1, row.names = "a"),
                     data.frame(std_error = I(matrix(1)), row.names = "a"),
                     list(std_error = 1), matrix(1))) {
      empty <- helper(list(se_table = bad), parameter)
      expect_named(empty, parameter)
      expect_type(empty, "double")
      expect_identical(unname(empty), rep(NA_real_, length(parameter)))
    }
    expect_identical(unname(helper(list(summary_error = TRUE), parameter)),
                     rep(NA_real_, length(parameter)))
  }
})

test_that("rho12 fit summaries retain diagnostics, names and unavailable estimates", {
  e <- wave11b_fit_env()
  dat <- e$phase18_dgp_biv_rho12(12L, seed = 2L)
  truth <- attr(dat, "truth")
  fit <- wave11b_mock_fit(truth)
  fit$se_table <- data.frame(std_error = c(0.2, 0.1), row.names = c("rho12:w", "mu1:x"))
  out <- e$phase18_summarise_biv_rho12_fit(
    fit, dat, cell_id = "biv", replicate = 7L, elapsed = 0.25,
    warnings = c("first", "second"), profile_parameters = "rho12:w"
  )
  expect_equal(nrow(out), 10L)
  expect_equal(out$parameter, c(
    "mu1:(Intercept)", "mu1:x", "mu2:(Intercept)", "mu2:x",
    "sigma1:(Intercept)", "sigma1:z1", "sigma2:(Intercept)", "sigma2:z2",
    "rho12:(Intercept)", "rho12:w"
  ))
  expected <- c(0.21, 0.31, -0.42, 0.52, -0.23, 0.13, 0.34, -0.24, -0.15, 0.45)
  expect_equal(out$estimate, expected)
  expect_equal(out$truth, unname(c(truth$beta_mu1, truth$beta_mu2,
                                    truth$beta_sigma1, truth$beta_sigma2, truth$beta_rho12)))
  expect_true(all(out$converged & out$pdHess))
  expect_identical(out$nobs, rep(12L, 10L))
  expect_true(all(out$cell_id == "biv" & out$replicate == 7L & out$elapsed == 0.25))
  expect_true(all(out$warning_count == 2L & out$warnings == "first | second"))
  expect_equal(out$error, expected - out$truth)
  expect_equal(out$std.error[c(2L, 10L)], c(0.1, 0.2))
  expect_true(all(is.na(out$std.error[-c(2L, 10L)])))
  expect_identical(which(out$profile_requested), 10L)
  expect_equal(e$phase18_summarise_biv_rho12_fit(fit, truth)$estimate, expected)
  statistic <- e$phase18_biv_rho12_bootstrap_statistic(fit)
  expect_setequal(names(statistic), out$parameter)
  expect_length(statistic, 10L)
  expect_equal(unname(statistic[out$parameter]), expected)
  fit$coefficients$mu1 <- c(x = 0.31)
  fit$coefficients["sigma2"] <- list(NULL)
  partial <- e$phase18_summarise_biv_rho12_fit(fit, truth)
  expect_identical(partial$parameter, out$parameter)
  expected[c(1L, 7L, 8L)] <- NA_real_
  expect_equal(partial$estimate, expected)
  statistic <- e$phase18_biv_rho12_bootstrap_statistic(fit)
  expect_length(statistic, 7L)
  expect_false(any(startsWith(names(statistic), "sigma2:")))
  expect_equal(unname(statistic["rho12:w"]), 0.45)
  for (bad in list(c(x = "bad"), c(1, 2), c(x = 1, x = 2),
                   stats::setNames(1:2, c(NA_character_, "x")), matrix(1:2))) {
    fit$coefficients$mu1 <- bad
    expect_error(e$phase18_summarise_biv_rho12_fit(fit, truth), "mu1")
    expect_error(e$phase18_biv_rho12_bootstrap_statistic(fit), "named numeric")
  }
})

test_that("random-slope fit summaries preserve parameter classes and diagnostics", {
  e <- wave11b_fit_env()
  dat <- e$phase18_dgp_gaussian_mu_rs(3L, 4L, seed = 2L)
  truth <- attr(dat, "truth")
  fit <- wave11b_mock_fit(truth)
  fit$se_table <- data.frame(std_error = c(0.1, 0.2), row.names = c("mu:x1", "sigma"))
  out <- e$phase18_summarise_gaussian_mu_rs_fit(
    fit, dat, cell_id = "rs", replicate = 2L, elapsed = 0.5, warnings = "warning"
  )
  expect_equal(nrow(out), 10L)
  expect_equal(out$parameter, c(
    "mu:(Intercept)", "mu:x1", "mu:x2", "sigma",
    paste0("sd:mu:", names(truth$sd)), paste0("cor:re_cov:", names(truth$cor))
  ))
  expect_equal(out$parameter_class, c(
    rep("fixed_mu", 3L), "residual_sigma", rep("random_sd", 3L),
    rep("random_correlation", 3L)
  ))
  expect_true(all(out$converged & out$pdHess))
  expect_identical(out$nobs, rep(12L, 10L))
  expect_true(all(out$cell_id == "rs" & out$replicate == 2L & out$elapsed == 0.5))
  expect_true(all(out$warning_count == 1L & out$warnings == "warning"))
  expect_equal(out$estimate[1:4], c(0.23, 0.55, -0.35, 0.7))
  expect_equal(out$estimate[5:7], unname(truth$sd))
  expect_equal(out$estimate[8:10], unname(truth$cor))
  expect_equal(out$error, out$estimate - out$truth)
  expect_equal(out$std.error[c(2L, 4L)], c(0.1, 0.2))
  expect_equal(e$phase18_summarise_gaussian_mu_rs_fit(fit, truth)$estimate, out$estimate)
  named_truth <- truth
  named_truth$sigma <- c(scale = unname(truth$sigma))
  named_out <- e$phase18_summarise_gaussian_mu_rs_fit(fit, named_truth)
  expect_identical(named_out$parameter, out$parameter)
  expect_equal(named_out$truth, out$truth)
  fit$sdpars$mu <- rev(fit$sdpars$mu)
  fit$corpars$re_cov <- rev(fit$corpars$re_cov)
  expect_equal(e$phase18_summarise_gaussian_mu_rs_fit(fit, truth)$estimate, out$estimate)
  fit$sdpars$mu <- NULL
  fit$corpars$re_cov <- NULL
  partial <- e$phase18_summarise_gaussian_mu_rs_fit(fit, truth)
  expect_identical(partial$parameter, out$parameter)
  expect_identical(partial$estimate[5:10], rep(NA_real_, 6L))
  fit$sdpars$mu <- c(a = "bad")
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(fit, truth), "sdpars")
  fit$sdpars$mu <- truth$sd
  fit$corpars$re_cov <- 1:3
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(fit, truth), "corpars")
  fit <- wave11b_mock_fit(truth)
  fit$sdpars$mu[1L] <- -1
  fit$corpars$re_cov[1L] <- 1.1
  fit$coefficients$sigma <- c("(Intercept)" = 1000)
  invalid <- e$phase18_summarise_gaussian_mu_rs_fit(fit, truth)
  expect_identical(which(is.na(invalid$estimate)), c(4L, 5L, 8L))
  fit <- wave11b_mock_fit(truth)
  fit$coefficients["sigma"] <- list(NULL)
  absent <- e$phase18_summarise_gaussian_mu_rs_fit(fit, truth)
  expect_identical(which(is.na(absent$estimate)), 4L)
  fit$coefficients$sigma <- matrix(0)
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(fit, truth), "sigma")
  fit$coefficients$sigma <- "bad"
  expect_error(e$phase18_summarise_gaussian_mu_rs_fit(fit, truth), "sigma")
})

test_that("both summaries handle unavailable nobs and reject malformed counts", {
  e <- wave11b_fit_env()
  datasets <- list(
    e$phase18_dgp_biv_rho12(12L, seed = 2L),
    e$phase18_dgp_gaussian_mu_rs(3L, 4L, seed = 2L)
  )
  summarise <- list(e$phase18_summarise_biv_rho12_fit, e$phase18_summarise_gaussian_mu_rs_fit)
  for (i in seq_along(datasets)) {
    truth <- attr(datasets[[i]], "truth")
    fit <- wave11b_mock_fit(truth)
    for (value in list(0L, 12, c(count = 12L))) {
      fit$reported_nobs <- value
      out <- summarise[[i]](fit, truth)
      expect_equal(unname(out$nobs), rep(unname(value), 10L))
    }
    for (value in list(NULL, numeric(), NA_integer_, NA_real_)) {
      fit$reported_nobs <- value
      out <- summarise[[i]](fit, truth)
      expect_identical(out$nobs, rep(NA_integer_, 10L))
    }
    for (value in list(-1, 0.5, Inf, 1:2, "12", TRUE, matrix(12L))) {
      fit$reported_nobs <- value
      expect_error(summarise[[i]](fit, truth), "nobs")
    }
    fit$nobs_error <- TRUE
    out <- summarise[[i]](fit, truth)
    expect_identical(out$nobs, rep(NA_integer_, 10L))
  }
})

test_that("empty, all-NA and non-converged fits retain typed diagnostic rows", {
  e <- wave11b_fit_env()
  datasets <- list(
    e$phase18_dgp_biv_rho12(12L, seed = 2L),
    e$phase18_dgp_gaussian_mu_rs(3L, 4L, seed = 2L)
  )
  summarise <- list(e$phase18_summarise_biv_rho12_fit, e$phase18_summarise_gaussian_mu_rs_fit)
  for (i in seq_along(datasets)) {
    truth <- attr(datasets[[i]], "truth")
    fit <- wave11b_mock_fit(truth)
    good <- summarise[[i]](fit, truth)
    fit$opt$convergence <- 1L
    fit$sdr$pdHess <- FALSE
    failed <- summarise[[i]](fit, truth)
    expect_identical(failed$parameter, good$parameter)
    expect_equal(failed$estimate, good$estimate)
    expect_false(any(failed$converged | failed$pdHess))
    for (bad in list(NULL, NA_integer_, NaN, Inf, numeric(), 0:1, "0", FALSE)) {
      fit$opt$convergence <- bad
      diagnostic <- summarise[[i]](fit, truth)
      expect_identical(diagnostic$converged, rep(FALSE, 10L))
    }
    fit$coefficients <- lapply(fit$coefficients, function(x) {
      x[] <- NA_real_
      x
    })
    if (i == 2L) {
      fit$sdpars$mu[] <- NA_real_
      fit$corpars$re_cov[] <- NA_real_
    }
    fit$opt$convergence <- NA_integer_
    fit$sdr$pdHess <- NA
    fit$se_table <- data.frame(std_error = rep(NA_real_, 10L), row.names = good$parameter)
    missing <- summarise[[i]](fit, truth)
    expect_equal(nrow(missing), 10L)
    expect_identical(missing$parameter, good$parameter)
    expect_identical(missing$estimate, rep(NA_real_, 10L))
    expect_identical(missing$error, rep(NA_real_, 10L))
    expect_identical(missing$std.error, rep(NA_real_, 10L))
    expect_false(any(missing$converged | missing$pdHess))
    expect_true(all(is.finite(missing$truth)))
    fit$coefficients <- lapply(fit$coefficients, function(x) numeric())
    fit$sdpars <- NULL
    fit$corpars <- NULL
    fit$opt <- NULL
    fit$sdr <- NULL
    fit$reported_nobs <- NULL
    fit$summary_error <- TRUE
    empty <- summarise[[i]](fit, truth)
    expect_equal(nrow(empty), 10L)
    expect_identical(empty$parameter, good$parameter)
    expect_identical(empty$estimate, rep(NA_real_, 10L))
    expect_identical(empty$error, rep(NA_real_, 10L))
    expect_identical(empty$std.error, rep(NA_real_, 10L))
    expect_identical(empty$converged, rep(FALSE, 10L))
    expect_identical(empty$pdHess, rep(FALSE, 10L))
    expect_identical(empty$nobs, rep(NA_integer_, 10L))
    expect_true(all(empty$warning_count == 0L & empty$warnings == ""))
    if (i == 1L) {
      expect_length(e$phase18_biv_rho12_bootstrap_statistic(fit), 0L)
    }
  }
})
