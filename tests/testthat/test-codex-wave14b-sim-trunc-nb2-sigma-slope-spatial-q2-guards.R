source_wave14b_phase18 <- function(env = parent.frame()) {
  paths <- c(
    "sim/R/sim_registry.R",
    "sim/R/sim_utils.R",
    "sim/R/sim_runner.R",
    "sim/R/sim_aggregate.R",
    "sim/R/sim_uncertainty.R",
    "sim/dgp/sim_dgp_truncated_nbinom2_mu_random_intercept.R",
    "sim/fit/sim_summarise_truncated_nbinom2_mu_random_intercept.R",
    "sim/dgp/sim_dgp_gaussian_sigma_random_slope.R",
    "sim/fit/sim_summarise_gaussian_sigma_random_slope.R",
    "sim/dgp/sim_dgp_spatial_q2.R",
    "sim/fit/sim_summarise_spatial_q2.R"
  )
  for (path in paths) {
    source(system.file(path, package = "drmTMB", mustWork = TRUE), local = env)
  }
  invisible(env)
}

wave14b_reject <- function(fun, args, field, values, pattern = field) {
  for (value in values) {
    call_args <- args
    call_args[field] <- list(value)
    expect_error(
      do.call(fun, call_args),
      regexp = pattern,
      info = paste(field, paste(deparse(value), collapse = " "))
    )
  }
}

wave14b_bad_numeric <- function() {
  list(
    NULL, numeric(), "1", TRUE, list(1), NA_real_, NaN, Inf, -Inf,
    matrix(1), factor("1")
  )
}

wave14b_bad_count <- function() {
  c(wave14b_bad_numeric(), list(0, -1, 1.5, 2^31))
}

wave14b_bad_pair <- function() {
  list(
    NULL, numeric(), 1, 1:3, c("1", "2"), c(TRUE, FALSE),
    list(1, 2), c(NA_real_, 1), c(1, NaN), c(Inf, 1),
    c(1, -Inf), matrix(1:2), c(a = 1, b = 2),
    stats::setNames(c(1, 2), c("x", "x")),
    stats::setNames(c(1, 2), c(NA_character_, "x")),
    stats::setNames(c(1, 2), c("", "x"))
  )
}

wave14b_truth <- function(surface) {
  if (identical(surface, "spatial_q2")) {
    return(list(
      surface = surface,
      beta_mu1 = c("(Intercept)" = 0.35, x = 0.25),
      beta_mu2 = c("(Intercept)" = -0.20, x = -0.30),
      sd_spatial = c(mu1 = 0.50, mu2 = 0.42),
      rho_spatial = 0.35,
      sigma = c(sigma1 = 0.18, sigma2 = 0.20),
      rho12 = -0.10,
      geometry = "ring"
    ))
  }
  if (identical(surface, "gaussian_sigma_random_slope")) {
    return(list(
      surface = surface,
      beta_mu = c("(Intercept)" = 0.20, x = 0.60),
      beta_sigma = c("(Intercept)" = log(0.55), z = 0.24),
      sd_sigma = c("(0 + w | id)" = 0.34)
    ))
  }
  list(
    surface = surface,
    beta_mu = c("(Intercept)" = 0.35, x = -0.28),
    beta_sigma = c("(Intercept)" = -0.65, z = 0.15),
    sd = c("(1 | id)" = 0.35)
  )
}

wave14b_parameters <- function(surface) {
  if (identical(surface, "spatial_q2")) {
    return(c(
      "mu1:(Intercept)", "mu1:x", "mu2:(Intercept)", "mu2:x",
      "sigma1", "sigma2", "spatial:sd1", "spatial:sd2",
      "spatial:cor", "rho12"
    ))
  }
  c(
    "mu:(Intercept)", "mu:x", "sigma:(Intercept)", "sigma:z",
    if (identical(surface, "gaussian_sigma_random_slope")) {
      "sd:sigma:(0 + w | id)"
    } else {
      "sd:mu:(1 | id)"
    }
  )
}

wave14b_mock <- function(surface) {
  truth <- wave14b_truth(surface)
  parameters <- wave14b_parameters(surface)
  spatial <- identical(surface, "spatial_q2")
  structure(
    list(
      opt = list(convergence = 0L),
      sdr = list(pdHess = TRUE),
      n = 24L,
      beta = list(
        mu = truth[["beta_mu"]],
        sigma = truth[["beta_sigma"]],
        mu1 = truth[["beta_mu1"]],
        mu2 = truth[["beta_mu2"]]
      ),
      sdpars = list(
        mu = if (spatial) {
          c(first = 0.50, second = 0.42)
        } else {
          truth[["sd"]]
        },
        sigma = truth[["sd_sigma"]]
      ),
      corpars = list(spatial = c(pair = 0.35)),
      scales = list(sigma1 = 0.18, sigma2 = 0.20),
      residual_cor = -0.10,
      table = data.frame(
        std_error = seq_along(parameters) / 100,
        row.names = parameters
      ),
      ci = data.frame(
        lower = 0.15,
        upper = 0.55,
        conf.status = "ok",
        profile.message = "",
        stringsAsFactors = FALSE
      )
    ),
    class = "wave14b_phase18_fit"
  )
}

coef.wave14b_phase18_fit <- function(object, dpar, ...) {
  if (isTRUE(object[["fail"]])) {
    stop("mock coefficient failure")
  }
  if (isTRUE(object[["warn"]])) {
    warning("mock coefficient warning")
  }
  object[["beta"]][[dpar]]
}

summary.wave14b_phase18_fit <- function(object, ...) {
  if (isTRUE(object[["fail"]])) {
    stop("mock summary failure")
  }
  if (isTRUE(object[["warn"]])) {
    warning("mock summary warning")
  }
  list(coefficients = object[["table"]])
}

nobs.wave14b_phase18_fit <- function(object, ...) {
  if (isTRUE(object[["fail"]])) {
    stop("mock nobs failure")
  }
  if (isTRUE(object[["warn"]])) {
    warning("mock nobs warning")
  }
  object[["n"]]
}

sigma.wave14b_phase18_fit <- function(object, ...) {
  if (isTRUE(object[["fail"]])) {
    stop("mock sigma failure")
  }
  if (isTRUE(object[["warn"]])) {
    warning("mock sigma warning")
  }
  object[["scales"]]
}

confint.wave14b_phase18_fit <- function(object, parm, level = 0.95, ...) {
  if (isTRUE(object[["fail"]])) {
    stop("mock profile failure")
  }
  if (isTRUE(object[["warn"]])) {
    warning("mock profile warning")
  }
  object[["ci"]]
}

wave14b_install_mocks <- function(env = parent.frame()) {
  methods <- list(
    coef.wave14b_phase18_fit = coef.wave14b_phase18_fit,
    summary.wave14b_phase18_fit = summary.wave14b_phase18_fit,
    nobs.wave14b_phase18_fit = nobs.wave14b_phase18_fit,
    sigma.wave14b_phase18_fit = sigma.wave14b_phase18_fit,
    confint.wave14b_phase18_fit = confint.wave14b_phase18_fit
  )
  for (name in names(methods)) {
    assign(name, methods[[name]], envir = env)
  }
  assign(
    "rho12",
    function(object, ...) {
      if (isTRUE(object[["fail"]])) {
        stop("mock rho12 failure")
      }
      if (isTRUE(object[["warn"]])) {
        warning("mock rho12 warning")
      }
      object[["residual_cor"]]
    },
    envir = env
  )
  invisible(env)
}

wave14b_lanes <- function(env = parent.frame()) {
  list(
    list(
      surface = "truncated_nbinom2_mu_random_intercept",
      fun = get("phase18_summarise_truncated_nbinom2_mu_ri_fit", env),
      se = get("phase18_truncated_nbinom2_mu_ri_std_error", env),
      extra = list(profile_random_sd = FALSE)
    ),
    list(
      surface = "gaussian_sigma_random_slope",
      fun = get("phase18_summarise_gaussian_sigma_rs_fit", env),
      se = get("phase18_gaussian_sigma_rs_std_error", env),
      extra = list()
    ),
    list(
      surface = "spatial_q2",
      fun = get("phase18_summarise_spatial_q2_fit", env),
      se = get("phase18_spatial_q2_fixed_effect_se", env),
      extra = list()
    )
  )
}

wave14b_fit_args <- function(lane, fit = wave14b_mock(lane$surface)) {
  c(list(fit = fit, truth = wave14b_truth(lane$surface)), lane$extra)
}

test_that("Wave 14b condition builders validate counts before coercion", {
  source_wave14b_phase18()

  grids <- list(
    list(
      fun = phase18_truncated_nbinom2_mu_ri_conditions,
      counts = c("n_group", "n_per_group")
    ),
    list(
      fun = phase18_gaussian_sigma_rs_conditions,
      counts = c("n_group", "n_per_group")
    ),
    list(
      fun = phase18_spatial_q2_conditions,
      counts = c("n_site", "n_each")
    )
  )
  for (grid in grids) {
    for (field in grid$counts) {
      wave14b_reject(
        grid$fun, list(), field,
        c(wave14b_bad_count(), list(c(4, 2.5), c(3, NA_real_), c(2, 0)))
      )
    }
    args <- stats::setNames(list(50000L, 50000L), grid$counts)
    expect_error(do.call(grid$fun, args), "integer limit")
  }
  expect_error(phase18_spatial_q2_conditions(n_site = c(1, 3)), "at least two")

  nb <- phase18_truncated_nbinom2_mu_ri_conditions()
  gs <- phase18_gaussian_sigma_rs_conditions()
  sp <- phase18_spatial_q2_conditions()
  expect_equal(nrow(nb), 16L)
  expect_equal(nrow(gs), 4L)
  expect_equal(nrow(sp), 3L)
  expect_type(nb$n_group, "integer")
  expect_type(gs$n_per_group, "integer")
  expect_type(sp$n_site, "integer")
  expect_identical(sp$geometry, c("ring", "stretched", "clustered"))
  expect_equal(
    nrow(phase18_spatial_q2_conditions(
      geometry = c("ring", "clustered"),
      sd_spatial1 = c(0.3, 0.5),
      rho12 = c(-0.2, 0.2)
    )),
    8L
  )
})

test_that("Wave 14b condition builders reject invalid coefficients and scales", {
  source_wave14b_phase18()
  nb <- phase18_truncated_nbinom2_mu_ri_conditions
  gs <- phase18_gaussian_sigma_rs_conditions
  sp <- phase18_spatial_q2_conditions
  bad_scalar <- c(wave14b_bad_numeric(), list(c(1, 2)))
  bad_grid <- c(wave14b_bad_numeric(), list(c(1, Inf), c(NA_real_, 1)))

  for (field in c("beta_mu_intercept", "beta_mu_x")) {
    wave14b_reject(nb, list(), field, bad_scalar)
  }
  for (field in c("beta_sigma_intercept", "beta_sigma_z")) {
    wave14b_reject(nb, list(), field, bad_grid)
  }
  wave14b_reject(
    nb, list(), "sd_intercept",
    c(bad_grid, list(0, -1, c(0.3, 0), c(-1, 0.4)))
  )
  for (field in c(
    "beta_mu_intercept", "beta_mu_x", "beta_sigma_intercept", "beta_sigma_z"
  )) {
    wave14b_reject(gs, list(), field, bad_scalar)
  }
  wave14b_reject(
    gs, list(), "sd_sigma_w", c(bad_scalar, list(0, -0.1))
  )
  for (field in c(
    "beta_mu1_intercept", "beta_mu1_x", "beta_mu2_intercept", "beta_mu2_x"
  )) {
    wave14b_reject(sp, list(), field, bad_scalar)
  }
  for (field in c("sd_spatial1", "sd_spatial2", "sigma1", "sigma2")) {
    wave14b_reject(
      sp, list(), field, c(bad_grid, list(0, -1, c(0.2, 0)))
    )
  }
  for (field in c("rho_spatial", "rho12")) {
    wave14b_reject(
      sp, list(), field, c(bad_grid, list(-1, 1, 1.1, c(-1, 0.2)))
    )
  }
  wave14b_reject(
    sp, list(), "geometry",
    list(
      NULL, character(), 1, TRUE, NA_character_, "", "r", "Ring",
      "other", c("ring", "unknown"), c("ring", NA_character_),
      matrix("ring")
    )
  )
})

test_that("Wave 14b DGPS reject malformed counts, seeds and metadata", {
  source_wave14b_phase18()
  dgps <- list(
    list(
      fun = phase18_dgp_truncated_nbinom2_mu_ri,
      args = list(n_group = 4L, n_per_group = 3L)
    ),
    list(
      fun = phase18_dgp_gaussian_sigma_rs,
      args = list(n_group = 4L, n_per_group = 3L)
    ),
    list(
      fun = phase18_dgp_spatial_q2,
      args = list(n_site = 4L, n_each = 3L)
    )
  )
  for (dgp in dgps) {
    expect_error(do.call(dgp$fun, list()), "required")
    for (field in names(dgp$args)) {
      wave14b_reject(
        dgp$fun, dgp$args, field,
        c(wave14b_bad_count(), list(c(2L, 3L)))
      )
    }
    overflow <- stats::setNames(list(50000L, 50000L), names(dgp$args))
    expect_error(do.call(dgp$fun, overflow), "integer limit")
    wave14b_reject(
      dgp$fun, dgp$args, "seed",
      c(wave14b_bad_count()[-1L], list(c(1L, 2L)))
    )
    wave14b_reject(
      dgp$fun, dgp$args, "cell_id",
      list(NULL, character(), 1, TRUE, "", " ", c("a", "b"), matrix("a"))
    )
    wave14b_reject(
      dgp$fun, dgp$args, "replicate",
      list(
        NULL, numeric(), FALSE, "1", 0, -1, 1.1, Inf, -Inf, NaN,
        2^31, c(1, 2), matrix(1)
      )
    )
  }
  expect_error(phase18_dgp_spatial_q2(1L, 3L), "at least two")
})

test_that("Wave 14b beta pairs and random effect SDs are checked strictly", {
  source_wave14b_phase18()
  args <- list(n_group = 4L, n_per_group = 3L)
  for (fun in list(
    phase18_dgp_truncated_nbinom2_mu_ri,
    phase18_dgp_gaussian_sigma_rs
  )) {
    for (field in c("beta_mu", "beta_sigma")) {
      wave14b_reject(fun, args, field, wave14b_bad_pair())
    }
  }
  for (field in c("beta_mu1", "beta_mu2")) {
    wave14b_reject(
      phase18_dgp_spatial_q2,
      list(n_site = 4L, n_each = 3L),
      field,
      wave14b_bad_pair()
    )
  }

  bad_sd <- c(wave14b_bad_numeric(), list(0, -1, c(0.2, 0.4)))
  wave14b_reject(
    phase18_dgp_truncated_nbinom2_mu_ri, args, "sd",
    c(bad_sd, list(c(wrong = 0.4), stats::setNames(0.4, NA_character_)))
  )
  wave14b_reject(
    phase18_dgp_gaussian_sigma_rs, args, "sd_sigma_w", bad_sd
  )
  expect_identical(
    phase18_truncated_nbinom2_mu_ri_sd(0.35),
    c("(1 | id)" = 0.35)
  )
  expect_identical(
    phase18_truncated_nbinom2_mu_ri_sd(c("(1 | id)" = 0.35)),
    c("(1 | id)" = 0.35)
  )
  for (value in c(-1000, 1000)) {
    expect_error(
      phase18_dgp_gaussian_sigma_rs(
        4L, 3L, beta_sigma = c("(Intercept)" = value, z = 0), seed = 2L
      ),
      "beta_sigma"
    )
    expect_error(
      phase18_dgp_truncated_nbinom2_mu_ri(
        4L, 3L, beta_sigma = c("(Intercept)" = value, z = 0), seed = 2L
      ),
      "beta_sigma"
    )
    expect_error(
      phase18_dgp_truncated_nbinom2_mu_ri(
        4L, 3L, beta_mu = c("(Intercept)" = value, x = 0), seed = 2L
      ),
      "beta_mu"
    )
  }
})

test_that("Wave 14b spatial coordinates and covariance inputs are guarded", {
  source_wave14b_phase18()
  fun <- phase18_dgp_spatial_q2
  args <- list(n_site = 5L, n_each = 3L)
  bad_scale <- list(
    NULL, numeric(), 1, 1:3, TRUE, c("1", "2"), list(1, 2),
    matrix(1:2), c(0, 1), c(1, -1), c(1, NaN), c(Inf, 1),
    c(-Inf, 1), c(0.2, NA_real_)
  )
  for (field in c("sd_spatial", "sigma")) {
    wave14b_reject(fun, args, field, bad_scale)
  }
  for (field in c("rho_spatial", "rho12")) {
    wave14b_reject(
      fun, args, field,
      c(wave14b_bad_numeric(), list(-1, 1, -1.1, 1.1, c(0, 0.1)))
    )
  }
  bad_geometry <- list(
    NULL, character(), 1, TRUE, NA_character_, "", "r", "other",
    c("ring", "stretched"), c("ring", "stretched", "clustered"),
    matrix("ring")
  )
  wave14b_reject(fun, args, "geometry", bad_geometry)
  wave14b_reject(
    phase18_spatial_q2_coords,
    list(site_levels = c("a", "b", "c")),
    "geometry",
    bad_geometry
  )
  wave14b_reject(
    phase18_spatial_q2_coords,
    list(geometry = "ring"),
    "site_levels",
    list(
      NULL, character(), "a", c("a", "a"), c("a", ""),
      c("a", " "), c("a", NA_character_), 1:3, list("a", "b"),
      matrix(c("a", "b"))
    )
  )
  expect_error(phase18_spatial_q2_coords(c("a", "b")), "geometry")
  for (geometry in c("ring", "stretched", "clustered")) {
    coords <- phase18_spatial_q2_coords(letters[1:5], geometry)
    expect_identical(row.names(coords), letters[1:5])
    expect_named(coords, c("coord_x", "coord_y"))
    expect_true(all(is.finite(as.matrix(coords))))
  }
  expect_error(
    fun(5L, 3L, sigma = c(1e200, 1e200), rho12 = 0.5, seed = 101L),
    "sigma"
  )
})

test_that("Wave 14b valid DGP draws retain schemas and seeded RNG streams", {
  source_wave14b_phase18()
  withr::local_seed(810L)
  initial <- .Random.seed

  nb <- phase18_dgp_truncated_nbinom2_mu_ri(
    5L, 4L, seed = 123L, cell_id = "nb", replicate = 1L
  )
  expect_identical(.Random.seed, initial)
  expect_identical(
    nb,
    phase18_dgp_truncated_nbinom2_mu_ri(
      5L, 4L, seed = 123L, cell_id = "nb", replicate = 1L
    )
  )
  expect_named(nb, c(
    "count", "x", "z", "id", "eta_mu", "mu", "eta_sigma", "sigma",
    "p0", "fitted_mean", "cell_id", "replicate"
  ))
  expect_type(nb$count, "integer")
  expect_true(all(nb$count > 0L))
  expect_equal(nb$fitted_mean, nb$mu / (1 - nb$p0))
  expect_named(attr(nb, "truth")$sd, "(1 | id)")
  expected_nb <- withr::with_seed(123L, {
    x <- rep(seq(-1, 1, length.out = 4L), times = 5L) +
      stats::rnorm(20L, sd = 0.05)
    z <- stats::rnorm(20L)
    u <- stats::rnorm(5L, sd = 0.35)
    u <- u - mean(u)
    mu <- exp(0.35 - 0.28 * x + rep(u, each = 4L))
    sigma <- exp(-0.65 + 0.15 * z)
    size <- 1 / sigma^2
    p0 <- stats::dnbinom(0, size = size, mu = mu)
    count <- as.integer(stats::qnbinom(
      p0 + stats::runif(20L) * (1 - p0), size = size, mu = mu
    ))
    count[count < 1L] <- 1L
    count
  })
  expect_identical(nb$count, expected_nb)

  gs <- phase18_dgp_gaussian_sigma_rs(5L, 4L, seed = 124L)
  expect_identical(.Random.seed, initial)
  expect_identical(gs, phase18_dgp_gaussian_sigma_rs(5L, 4L, seed = 124L))
  expect_named(gs, c(
    "y", "x", "z", "w", "id", "mu", "sigma", "log_sigma",
    "cell_id", "replicate"
  ))
  expect_named(attr(gs, "truth")$sd_sigma, "(0 + w | id)")
  expected_y <- withr::with_seed(124L, {
    x <- stats::rnorm(20L)
    z <- stats::rnorm(20L)
    w <- rep(seq(-1, 1, length.out = 4L), times = 5L) +
      stats::rnorm(20L, sd = 0.06)
    a <- stats::rnorm(5L, sd = 0.34)
    a <- a - mean(a)
    stats::rnorm(
      20L,
      mean = 0.20 + 0.60 * x,
      sd = exp(log(0.55) + 0.24 * z + rep(a, each = 4L) * w)
    )
  })
  expect_identical(gs$y, expected_y)

  sp <- phase18_dgp_spatial_q2(5L, 4L, seed = 125L)
  expect_identical(.Random.seed, initial)
  expect_identical(
    sp,
    phase18_dgp_spatial_q2(5L, 4L, geometry = "ring", seed = 125L)
  )
  expect_named(sp, c(
    "y1", "y2", "x", "site", "mu1", "mu2", "sigma1", "sigma2",
    "rho12", "residual_covariance", "cell_id", "replicate"
  ))
  expect_identical(attr(sp, "truth")$geometry, "ring")
  expect_equal(sp$residual_covariance, sp$rho12 * sp$sigma1 * sp$sigma2)
  expected_sp <- withr::with_seed(125L, {
    stats::rnorm(5L)
    stats::rnorm(5L)
    x <- stats::rnorm(20L)
    e1 <- stats::rnorm(20L)
    e2 <- -0.10 * e1 + sqrt(1 - 0.10^2) * stats::rnorm(20L)
    list(x = x, e1 = e1, e2 = e2)
  })
  expect_identical(sp$x, expected_sp$x)
  expect_equal(sp$y1, sp$mu1 + 0.18 * expected_sp$e1)
  expect_equal(sp$y2, sp$mu2 + 0.20 * expected_sp$e2)
  expect_identical(.Random.seed, initial)

  expect_silent(phase18_dgp_gaussian_sigma_rs(3L, 2L, seed = NULL))
  expect_false(identical(.Random.seed, initial))
  expect_silent(phase18_dgp_truncated_nbinom2_mu_ri(3L, 2L, seed = NULL))
  expect_silent(phase18_dgp_spatial_q2(5L, 2L, seed = NULL))
})

test_that("Wave 14b summaries retain valid mock estimates and row schemas", {
  source_wave14b_phase18()
  wave14b_install_mocks()

  for (lane in wave14b_lanes()) {
    args <- wave14b_fit_args(lane)
    args$cell_id <- "wave14b"
    args$replicate <- 2L
    args$elapsed <- 0.25
    args$warnings <- c("first", "second")
    expect_silent(out <- do.call(lane$fun, args))
    parameters <- wave14b_parameters(lane$surface)
    n <- length(parameters)
    expect_identical(out$parameter, parameters)
    expect_equal(nrow(out), n)
    expect_identical(out$surface, rep(lane$surface, n))
    expect_identical(out$cell_id, rep("wave14b", n))
    expect_identical(out$replicate, rep(2L, n))
    expect_identical(out$elapsed, rep(0.25, n))
    expect_identical(out$warning_count, rep(2L, n))
    expect_identical(out$warnings, rep("first | second", n))
    expect_identical(out$nobs, rep(24L, n))
    expect_identical(out$converged, rep(TRUE, n))
    expect_identical(out$pdHess, rep(TRUE, n))
    expect_type(out$estimate, "double")
    expect_type(out$std.error, "double")
    expect_type(out$error, "double")
    expect_equal(out$estimate, out$truth)
    expect_equal(out$error, rep(0, n))
    expect_equal(out$std.error, seq_len(n) / 100)

    if (identical(lane$surface, "spatial_q2")) {
      expect_identical(out$geometry, rep("ring", n))
      expect_false("parameter_class" %in% names(out))
    } else {
      expect_identical(
        out$parameter_class,
        c(
          "fixed_mu", "fixed_mu", "fixed_sigma", "fixed_sigma",
          if (identical(lane$surface, "gaussian_sigma_random_slope")) {
            "scale_random_sd"
          } else {
            "random_sd"
          }
        )
      )
    }
    if (!identical(lane$surface, "gaussian_sigma_random_slope")) {
      expect_true(all(out$profile.status == "not_requested"))
      expect_true(all(is.na(out$profile.conf.low)))
      expect_true(all(is.na(out$profile.conf.high)))
    }

    dat <- data.frame(dummy = 1L)
    attr(dat, "truth") <- args$truth
    args$truth <- dat
    expect_identical(do.call(lane$fun, args), out)
  }
})

test_that("Wave 14b missing and indeterminate Hessians are always FALSE", {
  source_wave14b_phase18()
  wave14b_install_mocks()
  cases <- list(
    NULL, list(), list(pdHess = NULL), list(pdHess = NA),
    list(pdHess = NA_real_), list(pdHess = logical()),
    list(pdHess = FALSE), list(pdHess = TRUE),
    list(pdHess = c(TRUE, FALSE)), list(pdHess = 1),
    list(pdHess = "TRUE"), list(pdHess = matrix(TRUE)),
    list(pdHess_extra = TRUE), FALSE
  )
  for (lane in wave14b_lanes()) {
    for (sdr in cases) {
      fit <- wave14b_mock(lane$surface)
      fit["sdr"] <- list(sdr)
      expect_silent(out <- do.call(lane$fun, wave14b_fit_args(lane, fit)))
      expected <- identical(sdr, list(pdHess = TRUE))
      expect_identical(out$pdHess, rep(expected, nrow(out)))
      expect_false(anyNA(out$pdHess))
    }
    for (code in list(NULL, NA_integer_, NaN, Inf, 1L, "0", c(0, 1))) {
      fit <- wave14b_mock(lane$surface)
      fit$opt["convergence"] <- list(code)
      expect_silent(out <- do.call(lane$fun, wave14b_fit_args(lane, fit)))
      expect_identical(out$converged, rep(FALSE, nrow(out)))
    }
  }
})

test_that("Wave 14b failed fits preserve all truth rows without warnings", {
  source_wave14b_phase18()
  wave14b_install_mocks()
  for (lane in wave14b_lanes()) {
    mock <- wave14b_mock(lane$surface)
    mock$fail <- TRUE
    mock$sdpars <- NULL
    mock$corpars <- NULL
    mock$opt <- NULL
    mock$sdr <- NULL
    fits <- list(
      list(),
      structure(list(), class = "wave14b_phase18_fit"),
      mock,
      list(opt = 1, sdr = FALSE, sdpars = "bad", corpars = "bad")
    )
    for (fit in fits) {
      expect_silent(out <- do.call(lane$fun, wave14b_fit_args(lane, fit)))
      expect_identical(out$parameter, wave14b_parameters(lane$surface))
      expect_true(all(is.finite(out$truth)))
      expect_identical(out$estimate, rep(NA_real_, nrow(out)))
      expect_identical(out$std.error, rep(NA_real_, nrow(out)))
      expect_identical(out$error, rep(NA_real_, nrow(out)))
      expect_true(all(is.na(out$nobs)))
      expect_true(all(!out$converged))
      expect_true(all(!out$pdHess))
      expect_false(anyNA(out$pdHess))
    }

    fit <- wave14b_mock(lane$surface)
    fit$warn <- TRUE
    expect_silent(out <- do.call(lane$fun, wave14b_fit_args(lane, fit)))
    expect_true(all(is.finite(out$estimate)))
    expect_true(all(is.finite(out$std.error)))
    expect_true(all(out$warning_count == 0L))
  }
})

test_that("Wave 14b partial fits retain only available finite estimates", {
  source_wave14b_phase18()
  wave14b_install_mocks()
  for (lane in wave14b_lanes()) {
    fit <- wave14b_mock(lane$surface)
    spatial <- identical(lane$surface, "spatial_q2")
    first <- if (spatial) "mu1" else "mu"
    second <- if (spatial) "mu2" else "sigma"
    fit$beta[[first]] <- fit$beta[[first]][1L]
    fit$beta[[second]] <- NULL
    fit$sdpars <- NULL
    fit$corpars <- NULL
    fit$scales <- list(sigma1 = 0.18)
    fit$residual_cor <- NULL
    fit$table <- fit$table[1L, , drop = FALSE]
    expect_silent(out <- do.call(lane$fun, wave14b_fit_args(lane, fit)))
    keep <- if (spatial) c(1L, 5L) else 1L
    expect_true(all(is.finite(out$estimate[keep])))
    expect_true(all(is.na(out$estimate[-keep])))
    expect_true(all(is.na(out$error[-keep])))
    expect_identical(out$parameter, wave14b_parameters(lane$surface))
    expect_equal(out$std.error[[1L]], 0.01)
    expect_true(all(is.na(out$std.error[-1L])))

    for (bad in list(NA_real_, NaN, Inf, -Inf)) {
      fit <- wave14b_mock(lane$surface)
      fit$beta[[first]][1L] <- bad
      fit$beta[[second]][2L] <- bad
      fit$table$std_error[c(1L, 4L)] <- bad
      fit$n <- bad
      if (spatial) {
        fit$sdpars$mu[2L] <- bad
        fit$corpars$spatial[1L] <- bad
        fit$scales$sigma1 <- bad
        fit$residual_cor <- bad
        invalid <- c(1L, 4L, 5L, 8L, 9L, 10L)
      } else {
        if (identical(lane$surface, "gaussian_sigma_random_slope")) {
          fit$sdpars$sigma[1L] <- bad
        } else {
          fit$sdpars$mu[1L] <- bad
        }
        invalid <- c(1L, 4L, 5L)
      }
      expect_silent(out <- do.call(lane$fun, wave14b_fit_args(lane, fit)))
      expect_identical(out$estimate[invalid], rep(NA_real_, length(invalid)))
      expect_identical(out$error[invalid], rep(NA_real_, length(invalid)))
      expect_true(all(is.finite(out$estimate[-invalid])))
      expect_identical(out$std.error[c(1L, 4L)], rep(NA_real_, 2L))
      expect_true(all(is.na(out$nobs)))
    }
  }
})

test_that("Wave 14b standard errors match names safely for frames and matrices", {
  source_wave14b_phase18()
  wave14b_install_mocks()
  for (lane in wave14b_lanes()) {
    fit <- wave14b_mock(lane$surface)
    parameter <- wave14b_parameters(lane$surface)
    target <- c(parameter[2L], "absent", parameter[1L])
    expected <- stats::setNames(c(0.02, NA_real_, 0.01), target)
    expect_silent(se <- lane$se(fit, target))
    expect_identical(se, expected)
    fit$table <- as.matrix(fit$table)
    expect_silent(se <- lane$se(fit, target))
    expect_identical(se, expected)
    fit$table[1L, 1L] <- Inf
    fit$table[2L, 1L] <- NaN
    expect_identical(
      lane$se(fit, target),
      stats::setNames(rep(NA_real_, 3L), target)
    )
    for (table in list(
      NULL, list(), data.frame(other = 1),
      data.frame(std_error = "bad", row.names = parameter[1L]),
      matrix(1, nrow = 1L, dimnames = list(NULL, "std_error")),
      matrix(1, nrow = 1L, dimnames = list(parameter[1L], "other"))
    )) {
      fit["table"] <- list(table)
      expect_silent(se <- lane$se(fit, target))
      expect_identical(se, stats::setNames(rep(NA_real_, 3L), target))
    }
    wave14b_reject(
      lane$se, list(fit = fit), "parameter",
      list(NULL, 1L, NA_character_, "", matrix("x"))
    )
  }
})

test_that("Wave 14b summaries validate fit, truth and metadata arguments", {
  source_wave14b_phase18()
  wave14b_install_mocks()
  for (lane in wave14b_lanes()) {
    args <- wave14b_fit_args(lane)
    expect_error(do.call(lane$fun, list()), "required")
    wave14b_reject(
      lane$fun, args, "fit",
      list(NULL, 1, "fit", FALSE, data.frame(x = 1))
    )
    wave14b_reject(
      lane$fun, args, "truth",
      list(
        NULL, 1, "truth", FALSE, list(), data.frame(x = 1),
        list(surface = "other"), list(surface = lane$surface)
      )
    )
    wave14b_reject(
      lane$fun, args, "cell_id",
      list(NULL, 1, "", " ", character(), c("a", "b"), matrix("a"))
    )
    wave14b_reject(
      lane$fun, args, "replicate",
      list(NULL, "1", FALSE, 0, -1, 1.1, Inf, NaN, 2^31, c(1, 2), matrix(1))
    )
    wave14b_reject(
      lane$fun, args, "elapsed",
      list(NULL, "0", FALSE, -1, Inf, -Inf, NaN, numeric(), c(0, 1), matrix(0))
    )
    wave14b_reject(
      lane$fun, args, "warnings",
      list(NULL, 1, FALSE, list("warning"), NA_character_, matrix("warning"))
    )

    fields <- setdiff(names(args$truth), "surface")
    for (field in fields) {
      bad <- args
      bad$truth[[field]] <- NULL
      expect_error(do.call(lane$fun, bad), "truth")
      bad <- args
      bad$truth[[field]] <- if (field == "geometry") "wrong" else Inf
      expect_error(do.call(lane$fun, bad), "truth")
      if (is.numeric(args$truth[[field]])) {
        bad <- args
        bad$truth[[field]][1L] <- NaN
        expect_error(do.call(lane$fun, bad), "truth")
        if (!is.null(names(args$truth[[field]]))) {
          bad <- args
          names(bad$truth[[field]])[1L] <- "unknown"
          expect_error(do.call(lane$fun, bad), "truth")
        }
      }
    }
    for (field in intersect(fields, c("sd", "sd_sigma", "sd_spatial", "sigma"))) {
      bad <- args
      bad$truth[[field]][1L] <- 0
      expect_error(do.call(lane$fun, bad), "truth")
    }
    for (field in intersect(fields, c("rho_spatial", "rho12"))) {
      bad <- args
      bad$truth[[field]] <- -1
      expect_error(do.call(lane$fun, bad), "truth")
    }
  }
})

test_that("Wave 14b truncated NB2 profile extraction handles failed CIs", {
  source_wave14b_phase18()
  wave14b_install_mocks()
  surface <- "truncated_nbinom2_mu_random_intercept"
  fun <- phase18_summarise_truncated_nbinom2_mu_ri_fit
  args <- list(fit = wave14b_mock(surface), truth = wave14b_truth(surface))
  expect_silent(out <- do.call(fun, args))
  expect_identical(out$profile.status, c(rep("not_requested", 4L), "ok"))
  expect_equal(out$profile.conf.low[[5L]], 0.15)
  expect_equal(out$profile.conf.high[[5L]], 0.55)
  expect_equal(out$profile.conf.level, rep(0.70, 5L))
  expect_identical(out$profile.method[[5L]], "profile")
  expect_true(all(is.na(out$profile.conf.low[1:4])))

  wave14b_reject(
    fun, args, "profile_random_sd",
    list(NULL, NA, 1, "TRUE", logical(), c(TRUE, FALSE), matrix(TRUE))
  )
  wave14b_reject(
    fun, args, "profile_level",
    c(wave14b_bad_numeric(), list(0, 1, -0.1, 1.1, c(0.5, 0.8)))
  )

  for (ci in list(
    NULL, list(), data.frame(), matrix(c(0.1, 0.5), nrow = 1L),
    list(lower = numeric(), upper = numeric()), list(lower = "bad"),
    list(lower = Inf, upper = -Inf, conf.status = "ok"),
    list(lower = NaN, upper = NA_real_, conf.status = NA_character_)
  )) {
    bad <- args
    bad$fit["ci"] <- list(ci)
    expect_silent(out <- do.call(fun, bad))
    expect_identical(out$profile.conf.low[[5L]], NA_real_)
    expect_identical(out$profile.conf.high[[5L]], NA_real_)
    expect_identical(out$profile.status[[5L]], "failed")
    expect_type(out$profile.message, "character")
  }

  bad <- args
  bad$fit$ci$lower <- Inf
  bad$fit$warn <- TRUE
  expect_silent(out <- do.call(fun, bad))
  expect_identical(out$profile.conf.low[[5L]], NA_real_)
  expect_equal(out$profile.conf.high[[5L]], 0.55)
  expect_identical(out$profile.status[[5L]], "failed")

  bad <- args
  bad$fit$fail <- TRUE
  expect_silent(out <- do.call(fun, bad))
  expect_identical(out$profile.status[[5L]], "failed")
  expect_match(out$profile.message[[5L]], "mock profile failure")
  expect_true(all(is.na(out$profile.conf.low)))
  expect_true(all(is.na(out$profile.conf.high)))

  attach <- phase18_truncated_nbinom2_mu_ri_attach_profiles
  expect_error(attach(list(), args$fit, TRUE, 0.7), "summary")
  expect_error(attach(out, NULL, TRUE, 0.7), "fit")
  expect_error(attach(out, args$fit, NA, 0.7), "profile_random_sd")
  expect_error(attach(out, args$fit, FALSE, 1), "profile_level")
  expect_silent(empty <- attach(out[0L, ], args$fit, TRUE, 0.7))
  expect_equal(nrow(empty), 0L)
})

test_that("Wave 14b spatial profile mapping tolerates partial fit structures", {
  source_wave14b_phase18()
  wave14b_install_mocks()
  map <- phase18_spatial_q2_profile_parameter_map
  fit <- wave14b_mock("spatial_q2")
  parameters <- c("spatial:sd1", "spatial:sd2", "spatial:cor", "rho12")
  expected <- stats::setNames(
    c("sd:mu:first", "sd:mu:second", "cor:spatial:pair", "rho12"),
    parameters
  )
  expect_identical(map(fit, parameters), expected)
  expect_identical(map(fit, rev(parameters)), rev(expected))
  expect_length(map(fit), 0L)
  expect_identical(map(list(), parameters), c(rho12 = "rho12"))
  fit$sdpars$mu <- c(first = 0.5)
  fit$corpars <- NULL
  expect_identical(map(fit, parameters), expected[c(1L, 4L)])
  fit$sdpars$mu <- stats::setNames(c(0.5, 0.4), c(NA_character_, "second"))
  expect_identical(map(fit, parameters), expected[c(2L, 4L)])
  fit$sdpars$mu <- c(0.5, 0.4)
  fit$corpars <- list(spatial = stats::setNames(0.35, ""))
  expect_identical(map(fit, parameters), c(rho12 = "rho12"))
  expect_error(map(NULL), "fit")
  wave14b_reject(
    map, list(fit = fit), "parameters",
    list(NULL, 1L, FALSE, NA_character_, "", " ", "unknown", matrix("rho12"))
  )
})

test_that("Wave 14b spatial profile arguments fail cleanly before profiling", {
  source_wave14b_phase18()
  wave14b_install_mocks()
  fun <- phase18_summarise_spatial_q2_fit
  args <- list(fit = wave14b_mock("spatial_q2"), truth = wave14b_truth("spatial_q2"))
  wave14b_reject(
    fun, args, "profile_parameters",
    list(NULL, 1, TRUE, NA_character_, "", " ", matrix("rho12"))
  )
  expect_error(
    fun(args$fit, args$truth, profile_parameters = "unknown"),
    "parameters"
  )
  wave14b_reject(
    fun, args, "profile_level",
    c(wave14b_bad_numeric(), list(0, 1, -1, 1.1, c(0.3, 0.5)))
  )
  wave14b_reject(
    fun, args, "profile_args",
    list(
      NULL, "bad", FALSE, 1, data.frame(ystep = 1), list(0.5),
      stats::setNames(list(1), NA_character_),
      stats::setNames(list(1, 2), c("a", "a")),
      list(level = 0.8), list(method = "wald"), list(parm = "rho12"),
      list(object = 1), list(ystep = NULL), list(ystep = 0),
      list(ystep = Inf), list(ystep = -1), list(ystep = c(1, 2))
    )
  )
  expect_silent(out <- fun(
    list(), args$truth, profile_parameters = c("spatial:sd1", "spatial:cor")
  ))
  requested <- out$parameter %in% c("spatial:sd1", "spatial:cor")
  expect_true(all(out$profile.status[requested] == "failed"))
  expect_true(all(out$profile.status[!requested] == "not_requested"))
  expect_true(all(is.na(out$profile.conf.low)))
  expect_true(all(is.na(out$profile.conf.high)))
})

test_that("Wave 14b spatial summaries sanitise profile bounds and errors", {
  source_wave14b_phase18()
  wave14b_install_mocks()

  # Exercise the summary boundary independently of expensive profile fitting.
  phase18_profile_interval_columns <- function(
    summary,
    fit,
    parameters,
    conf.level,
    interval_scale,
    profile_args
  ) {
    if (length(parameters) && isTRUE(fit[["profile_failure"]])) {
      stop("mock spatial profile failure")
    }
    if (length(parameters)) {
      warning("mock spatial profile warning")
    }
    requested <- summary$parameter %in% names(parameters)
    summary$profile.conf.low <- NA_real_
    summary$profile.conf.high <- NA_real_
    summary$profile.conf.level <- conf.level
    summary$profile.status <- "not_requested"
    summary$profile.message <- ""
    summary$profile.method <- NA_character_
    summary$profile.conf.low[requested] <- fit[["ci"]][["lower"]]
    summary$profile.conf.high[requested] <- fit[["ci"]][["upper"]]
    summary$profile.status[requested] <- "ok"
    summary$profile.method[requested] <- "profile"
    summary
  }
  fun <- phase18_summarise_spatial_q2_fit
  fit <- wave14b_mock("spatial_q2")
  truth <- wave14b_truth("spatial_q2")
  parameters <- c("spatial:sd1", "rho12")
  expect_silent(out <- fun(
    fit, truth, profile_parameters = parameters, profile_level = 0.8
  ))
  requested <- out$parameter %in% parameters
  expect_equal(out$profile.conf.low[requested], rep(0.15, 2L))
  expect_equal(out$profile.conf.high[requested], rep(0.55, 2L))
  expect_true(all(out$profile.status[requested] == "ok"))
  expect_true(all(out$profile.status[!requested] == "not_requested"))
  expect_equal(out$profile.conf.level, rep(0.8, 10L))

  for (bad in list(Inf, -Inf, NaN, NA_real_)) {
    fit$ci$lower <- bad
    fit$ci$upper <- bad
    expect_silent(out <- fun(fit, truth, profile_parameters = parameters))
    expect_identical(out$profile.conf.low, rep(NA_real_, 10L))
    expect_identical(out$profile.conf.high, rep(NA_real_, 10L))
    expect_true(all(out$profile.status[requested] == "failed"))
  }

  fit$profile_failure <- TRUE
  expect_silent(out <- fun(fit, truth, profile_parameters = parameters))
  expect_true(all(out$profile.status[requested] == "failed"))
  expect_true(all(out$profile.status[!requested] == "not_requested"))
  expect_true(all(grepl(
    "mock spatial profile failure", out$profile.message[requested]
  )))
  expect_true(all(is.na(out$profile.conf.low)))
  expect_true(all(is.na(out$profile.conf.high)))
})
