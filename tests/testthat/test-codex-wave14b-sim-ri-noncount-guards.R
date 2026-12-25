source_wave14b_noncount_ri <- function(env = parent.frame()) {
  paths <- c(
    "sim/R/sim_registry.R",
    "sim/R/sim_utils.R",
    "sim/R/sim_runner.R",
    "sim/R/sim_aggregate.R",
    "sim/R/sim_uncertainty.R",
    "sim/dgp/sim_dgp_proportion_fixed_effect.R",
    "sim/dgp/sim_dgp_positive_continuous_fixed_effect.R",
    "sim/dgp/sim_dgp_bounded_response_mu_random_intercept.R",
    "sim/fit/sim_summarise_bounded_response_mu_random_intercept.R",
    "sim/dgp/sim_dgp_positive_continuous_mu_random_intercept.R",
    "sim/fit/sim_summarise_positive_continuous_mu_random_intercept.R",
    "sim/dgp/sim_dgp_student_mu_random_intercept.R",
    "sim/fit/sim_summarise_student_mu_random_intercept.R"
  )
  for (path in paths) {
    source(system.file(path, package = "drmTMB", mustWork = TRUE), local = env)
  }
}

wave14b_ri_cases <- function() {
  env <- new.env(parent = environment())
  source_wave14b_noncount_ri(env)

  # Keep mock S3 methods in the lookup environment of the sourced functions.
  env$coef.wave14b_ri_fit <- function(object, dpar, ...) {
    if (isTRUE(object$coef_error)) stop("coefficient extraction failed")
    object$fixed[[dpar]]
  }
  env$nobs.wave14b_ri_fit <- function(object, ...) {
    if (isTRUE(object$nobs_error)) stop("observation count unavailable")
    object$n
  }
  env$summary.wave14b_ri_fit <- function(object, ...) {
    if (isTRUE(object$summary_error)) stop("summary unavailable")
    list(coefficients = object$table)
  }
  env$confint.wave14b_ri_fit <- function(object, parm, level, ...) {
    if (isTRUE(object$ci_error)) stop("profile unavailable")
    object$ci
  }

  make_case <- function(stem, family = NULL) {
    dgp <- env[[paste0("phase18_dgp_", stem, "_mu_ri")]]
    grid <- env[[paste0("phase18_", stem, "_mu_ri_conditions")]]
    summarise <- env[[paste0("phase18_summarise_", stem, "_mu_ri_fit")]]
    se <- env[[paste0("phase18_", stem, "_mu_ri_std_error")]]
    profiles <- env[[paste0("phase18_", stem, "_mu_ri_attach_profiles")]]
    args <- list(n_group = 3L, n_per_group = 4L, seed = 141L)
    if (!is.null(family)) args$family <- family
    dat <- do.call(dgp, args)
    truth <- attr(dat, "truth", exact = TRUE)
    parameter <- c(
      "mu:(Intercept)", "mu:x", "sigma:(Intercept)", "sigma:z",
      if (identical(stem, "student")) "nu:(Intercept)",
      "sd:mu:(1 | id)"
    )
    fit <- structure(
      list(
        fixed = list(
          mu = truth$beta_mu,
          sigma = truth$beta_sigma,
          nu = truth$beta_nu
        ),
        sdpars = list(mu = truth$sd),
        opt = list(convergence = 0L),
        sdr = list(pdHess = TRUE),
        n = 12L,
        table = data.frame(
          std_error = seq_along(parameter) / 100,
          row.names = parameter
        ),
        ci = data.frame(
          lower = 0.2,
          upper = 0.8,
          conf.status = "ok",
          profile.message = "",
          stringsAsFactors = FALSE
        )
      ),
      class = "wave14b_ri_fit"
    )
    list(
      stem = stem, args = args, dat = dat, truth = truth,
      dgp = dgp, grid = grid, summarise = summarise,
      se = se, profiles = profiles, fit = fit, parameter = parameter
    )
  }

  list(
    bounded = make_case("bounded_response", "beta"),
    positive = make_case("positive_continuous", "lognormal"),
    student = make_case("student")
  )
}

wave14b_ri_bad_args <- function(fun, args, key, values) {
  for (value in values) {
    # Single-bracket replacement preserves an explicitly supplied NULL.
    candidate <- args
    candidate[key] <- list(value)
    err <- tryCatch({
      do.call(fun, candidate)
      NULL
    }, error = identity)
    expect_true(
      inherits(err, "error") && grepl(key, conditionMessage(err), fixed = TRUE),
      info = paste("Expected an informative error for", key, deparse(value)[1L])
    )
  }
}

test_that("Wave 14b non-count RI generators preserve seeded draws and schemas", {
  cases <- wave14b_ri_cases()
  withr::local_seed(1401L)
  before <- .Random.seed
  for (case in cases) {
    dat <- do.call(case$dgp, case$args)
    expect_identical(dat, case$dat)
    expect_identical(.Random.seed, before)
    expect_identical(nrow(dat), 12L)
    expect_identical(nlevels(dat$id), 3L)
    expect_true(all(is.finite(dat$sigma) & dat$sigma > 0))
    expect_true(all(is.na(dat$cell_id)))
    expect_true(all(is.na(dat$replicate)))
    expect_identical(names(case$truth$sd), "(1 | id)")
    expect_identical(case$truth$n_group, 3L)
    expect_identical(case$truth$n_per_group, 4L)
    expect_identical(
      case$truth$surface,
      paste0(case$stem, "_mu_random_intercept")
    )
    expected_x <- withr::with_seed(141L, stats::rnorm(12L))
    expect_identical(dat$x, expected_x)

    args <- case$args
    args$cell_id <- "cell-1"
    args$replicate <- 2L
    args$sd <- 0.45
    args$rho_xz <- -0.4
    tagged <- do.call(case$dgp, args)
    expect_identical(tagged$cell_id, rep("cell-1", 12L))
    expect_identical(tagged$replicate, rep(2L, 12L))
    expect_identical(attr(tagged, "truth")$sd, c("(1 | id)" = 0.45))
    expect_identical(.Random.seed, before)

    grid <- case$grid(n_group = c(3L, 4L), n_per_group = 2L)
    expect_true(nrow(grid) > 1L)
    expect_type(grid$n_group, "integer")
    expect_type(grid$n_per_group, "integer")
    expect_setequal(grid$n_group, c(3L, 4L))
    expect_true(all(grid$sd_intercept > 0))
    expect_identical(case$dgp(3L, 4L, seed = 141L), case$dat)
  }

  beta <- cases$bounded$dat
  expect_true(all(beta$prop >= 0 & beta$prop <= 1))
  expect_true(all(beta$alpha > 0 & beta$beta_shape > 0))
  expect_identical(
    cases$bounded$dgp(
      3L, 4L, family = "beta", trial_min = NA_integer_,
      trial_max = NA_integer_, seed = 141L
    ),
    beta
  )
  bb <- cases$bounded$dgp(
    3L, 4L, family = "beta_binomial", trial_min = 5L,
    trial_max = 9L, seed = 142L
  )
  expect_true(all(bb$trials >= 5L & bb$trials <= 9L))
  expect_equal(bb$success + bb$failure, bb$trials)
  expect_identical(attr(bb, "truth")$trial_min, 5L)
  expect_identical(attr(bb, "truth")$trial_max, 9L)
  expect_true(all(cases$positive$dat$y > 0))
  gamma <- cases$positive$dgp(3L, 4L, family = "gamma", seed = 142L)
  expect_true(all(gamma$y > 0))
  expect_equal(gamma$mu, exp(gamma$eta_mu))
  student <- cases$student$dgp(3L, 4L, beta_nu = log(8), seed = 142L)
  expect_equal(student$nu, rep(10, 12L))
  expect_true(all(is.finite(student$y)))

  for (case in cases) {
    args <- case$args
    args["seed"] <- list(NULL)
    unseeded <- do.call(case$dgp, args)
    expect_identical(nrow(unseeded), 12L)
  }
  expect_false(identical(.Random.seed, before))
})

test_that("Wave 14b non-count RI generators reject malformed designs and metadata", {
  cases <- wave14b_ri_cases()
  bad_numeric <- list(
    NULL, numeric(), "2", TRUE, list(2), NA_real_, NaN, Inf, -Inf,
    matrix(2), factor("2")
  )
  bad_scalar <- c(bad_numeric, list(c(1, 2)))
  bad_count <- c(bad_scalar, list(0, -1L, 1.5, 2^31))
  for (case in cases) {
    fun <- case$dgp
    args <- case$args
    expect_error(fun(), "n_group")
    expect_error(fun(n_group = 2L), "n_per_group")
    for (key in c("n_group", "n_per_group")) {
      wave14b_ri_bad_args(fun, args, key, bad_count)
      wave14b_ri_bad_args(
        case$grid, list(), key,
        c(bad_numeric, list(0, -1, 2.5, c(3L, NA_integer_), 2^31))
      )
    }
    expect_error(fun(50000L, 50000L), "n_group")
    expect_error(case$grid(n_group = 50000L, n_per_group = 50000L), "n_group")
    wave14b_ri_bad_args(
      fun, args, "rho_xz", c(bad_scalar, list(-1, 1, -1.1, 2))
    )
    wave14b_ri_bad_args(
      fun, args, "sd",
      c(bad_scalar, list(0, -1, c(bad = 0.5), setNames(0.5, NA_character_)))
    )
    wave14b_ri_bad_args(
      fun, args, "seed", c(bad_scalar[-1L], list(-1L, 1.25, 2^31))
    )
    wave14b_ri_bad_args(
      fun, args, "cell_id",
      list(NULL, 1L, TRUE, "", character(), c("a", "b"), matrix("a"))
    )
    wave14b_ri_bad_args(
      fun, args, "replicate",
      list(NULL, TRUE, "1", 0, -1, 1.5, NaN, Inf, 1:2, 2^31)
    )
    for (key in c("beta_mu", "beta_sigma")) {
      wave14b_ri_bad_args(
        fun, args, key,
        c(
          bad_numeric,
          list(
            1, 1:3, c(1, NA_real_), c(NaN, 2), c(1, Inf),
            c(-Inf, 0), matrix(1:2), c(a = 1, b = 2)
          )
        )
      )
    }
    for (key in c("beta_mu_intercept", "beta_mu_x")) {
      wave14b_ri_bad_args(case$grid, list(), key, bad_scalar)
    }
    for (key in c("beta_sigma_intercept", "beta_sigma_z")) {
      wave14b_ri_bad_args(case$grid, list(), key, c(bad_numeric, list(c(1, Inf))))
    }
    wave14b_ri_bad_args(
      case$grid, list(), "sd_intercept",
      c(bad_numeric, list(0, -0.5, c(0.1, 0)))
    )
    wave14b_ri_bad_args(
      case$grid, list(), "rho_xz",
      c(bad_numeric, list(1, -1, c(0, 1.1)))
    )
    expect_error(
      fun(3L, 4L, beta_sigma = c("(Intercept)" = 1000, z = 0), seed = 141L),
      "beta_sigma"
    )
    expect_error(
      fun(3L, 4L, beta_sigma = c("(Intercept)" = -1000, z = 0), seed = 141L),
      "beta_sigma"
    )
  }
})

test_that("Wave 14b non-count RI family, trial and shape guards are strict", {
  cases <- wave14b_ri_cases()
  bad_family <- list(
    NULL, character(), NA_character_, "", "unsupported", "Beta",
    TRUE, 1L, factor("beta"), matrix("beta"), c("beta", NA_character_)
  )
  for (case in cases[c("bounded", "positive")]) {
    wave14b_ri_bad_args(case$dgp, case$args, "family", bad_family)
    wave14b_ri_bad_args(case$grid, list(), "family", bad_family)
    families <- if (identical(case$stem, "bounded_response")) {
      c("beta", "beta_binomial")
    } else {
      c("lognormal", "gamma")
    }
    wave14b_ri_bad_args(case$dgp, case$args, "family", list(families))
    expect_setequal(case$grid(family = families)$family, families)
  }

  bounded <- cases$bounded
  args <- bounded$args
  args$family <- "beta_binomial"
  bad_trial <- list(
    NULL, numeric(), TRUE, "12", NA_real_, NaN, Inf, -Inf, 0L, -1L,
    1.5, 2^31, matrix(12)
  )
  for (key in c("trial_min", "trial_max")) {
    wave14b_ri_bad_args(
      bounded$dgp, args, key, c(bad_trial, list(c(12L, 13L)))
    )
    wave14b_ri_bad_args(bounded$grid, list(), key, bad_trial)
  }
  expect_error(
    bounded$dgp(3L, 4L, "beta_binomial", trial_min = 10L, trial_max = 9L),
    "trial_min"
  )
  expect_error(bounded$dgp(3L, 4L, "beta", trial_min = NA_real_), "trial_min")
  expect_error(bounded$grid(trial_min = 1L, trial_max = 1:2), "same length")
  expect_error(bounded$grid(trial_min = 10L, trial_max = 9L), "trial_min")
  expect_error(
    bounded$dgp(
      3L, 4L, "beta", beta_mu = c("(Intercept)" = 1000, x = 0), seed = 141L
    ),
    "shapes"
  )
  expect_error(
    cases$positive$dgp(
      3L, 4L, "gamma", beta_mu = c("(Intercept)" = 1000, x = 0), seed = 141L
    ),
    "scales"
  )
  expect_error(
    cases$positive$dgp(
      3L, 4L, "lognormal",
      beta_mu = c("(Intercept)" = 1000, x = 0), seed = 141L
    ),
    "means"
  )

  student <- cases$student
  bad_nu <- list(
    NULL, numeric(), "1", TRUE, NA_real_, NaN, Inf, -Inf, matrix(1),
    1000, -1000
  )
  wave14b_ri_bad_args(
    student$dgp, student$args, "beta_nu",
    c(bad_nu, list(1:2, c(wrong = 1), setNames(1, NA_character_)))
  )
  wave14b_ri_bad_args(student$grid, list(), "beta_nu_intercept", bad_nu)
  expect_true(all(student$dgp(2L, 3L, beta_nu = -1, seed = 141L)$nu > 2))
  env <- environment(bounded$dgp)
  for (value in list(NULL, NA, 1, logical(), c(TRUE, FALSE))) {
    expect_error(
      env$phase18_bounded_response_mu_ri_family("beta", several.ok = value),
      "several.ok"
    )
  }
})

test_that("Wave 14b non-count RI summaries preserve complete mock fit schemas", {
  cases <- wave14b_ri_cases()
  for (case in cases) {
    out <- case$summarise(
      case$fit, case$dat, cell_id = "cell-A", replicate = 3L,
      elapsed = 0.25, warnings = c("first", "second"), profile_level = 0.8
    )
    expected_names <- c(
      "surface",
      if (!identical(case$stem, "student")) "family",
      "cell_id", "replicate", "parameter", "parameter_class", "truth",
      "estimate", "std.error", "error", "converged", "pdHess", "nobs",
      "elapsed", "warning_count", "warnings", "profile.conf.low",
      "profile.conf.high", "profile.conf.level", "profile.method",
      "profile.status", "profile.message"
    )
    expect_identical(names(out), expected_names)
    expect_identical(out$parameter, case$parameter)
    expect_identical(nrow(out), length(case$parameter))
    expect_identical(
      out$parameter_class,
      c(
        "fixed_mu", "fixed_mu", "fixed_sigma", "fixed_sigma",
        if (identical(case$stem, "student")) "fixed_nu",
        "random_sd"
      )
    )
    expect_identical(out$estimate, out$truth)
    expect_equal(out$error, rep(0, nrow(out)))
    expect_equal(out$std.error, seq_len(nrow(out)) / 100)
    expect_true(all(out$converged & out$pdHess))
    expect_identical(out$nobs, rep(12L, nrow(out)))
    expect_identical(out$replicate, rep(3L, nrow(out)))
    expect_true(all(out$cell_id == "cell-A"))
    expect_true(all(out$elapsed == 0.25))
    expect_true(all(out$warning_count == 2L))
    expect_true(all(out$warnings == "first | second"))
    expect_true(all(out$profile.conf.level == 0.8))
    random <- out$parameter_class == "random_sd"
    expect_identical(out$profile.conf.low[random], 0.2)
    expect_identical(out$profile.conf.high[random], 0.8)
    expect_identical(out$profile.method[random], "profile")
    expect_identical(out$profile.status[random], "ok")
    expect_true(all(out$profile.status[!random] == "not_requested"))
    expect_true(all(is.na(out$profile.conf.low[!random])))
    expect_true(all(is.na(out$profile.conf.high[!random])))
    for (key in c("estimate", "std.error", "error", "profile.conf.low",
                  "profile.conf.high", "profile.conf.level")) {
      expect_type(out[[key]], "double")
    }
    expect_type(out$pdHess, "logical")
    expect_type(out$converged, "logical")
    expect_type(out$warning_count, "integer")

    skipped <- case$summarise(case$fit, case$truth, profile_random_sd = FALSE)
    expect_identical(names(skipped), expected_names)
    expect_true(all(skipped$profile.status == "not_requested"))
    expect_true(all(is.na(skipped$profile.method)))
    expect_true(all(is.na(skipped$profile.conf.low)))
    expect_true(all(is.na(skipped$profile.conf.high)))
    expect_true(all(skipped$warning_count == 0L))
    expect_true(all(skipped$warnings == ""))
  }
})

test_that("Wave 14b non-count RI summaries handle failed and partial fit lists", {
  cases <- wave14b_ri_cases()
  for (case in cases) {
    complete <- case$summarise(case$fit, case$truth, profile_random_sd = FALSE)
    for (sdr in list(
      NULL, list(), list(pdHess = NULL), list(pdHess = NA),
      list(pdHess = FALSE), list(pdHess = TRUE), list(pdHess = Inf),
      list(pdHess = logical()), list(pdHess = c(TRUE, FALSE)), NA_real_
    )) {
      fit <- case$fit
      fit["sdr"] <- list(sdr)
      out <- case$summarise(fit, case$truth, profile_random_sd = FALSE)
      expected <- is.list(sdr) && isTRUE(sdr[["pdHess"]])
      expect_identical(out$pdHess, rep(expected, nrow(complete)))
      expect_identical(out$parameter, complete$parameter)
      expect_identical(out$estimate, complete$estimate)
    }
    for (fit in list(
      list(),
      list(sdr = NULL, opt = NULL, sdpars = NULL),
      list(sdr = Inf, opt = NA_real_, sdpars = FALSE),
      structure(list(), class = "wave14b_ri_fit")
    )) {
      out <- case$summarise(fit, case$truth, profile_random_sd = FALSE)
      expect_identical(names(out), names(complete))
      expect_identical(out$parameter, case$parameter)
      expect_identical(out$truth, complete$truth)
      expect_identical(out$pdHess, rep(FALSE, nrow(complete)))
      expect_identical(out$converged, rep(FALSE, nrow(complete)))
      for (key in c("estimate", "std.error", "error", "nobs")) {
        expect_identical(out[[key]], rep(NA_real_, nrow(complete)))
      }
    }
    fit <- case$fit
    fit$fixed$mu <- c(x = 0.125)
    fit$fixed$sigma <- NULL
    fit$fixed$nu <- NULL
    fit$sdpars <- list(mu = NULL)
    fit$opt <- list(convergence = NA_integer_)
    fit$n <- Inf
    out <- case$summarise(fit, case$truth, profile_random_sd = FALSE)
    expect_identical(out$parameter, case$parameter)
    expect_identical(out$estimate[2L], 0.125)
    expect_true(all(is.na(out$estimate[-2L])))
    expect_true(all(is.na(out$error[-2L])))
    expect_false(any(out$converged))
    expect_true(all(is.na(out$nobs)))

    fit <- case$fit
    fit$coef_error <- TRUE
    fit$nobs_error <- TRUE
    fit$summary_error <- TRUE
    fit$ci_error <- TRUE
    fit$sdpars <- NULL
    out <- case$summarise(fit, case$dat)
    expect_true(all(is.na(out$estimate)))
    expect_true(all(is.na(out$std.error)))
    expect_true(all(is.na(out$nobs)))
    expect_identical(tail(out$profile.status, 1L), "failed")
    expect_match(tail(out$profile.message, 1L), "profile unavailable")
    expect_true(all(is.na(out$profile.conf.low)))
    expect_true(all(is.na(out$profile.conf.high)))

    for (bad_n in list(NULL, numeric(), NA_real_, NaN, -Inf, -1, 1.5, "12", 1:2)) {
      fit <- case$fit
      fit["n"] <- list(bad_n)
      out <- case$summarise(fit, case$truth, profile_random_sd = FALSE)
      expect_identical(out$nobs, rep(NA_real_, nrow(out)))
    }
  }
})

test_that("Wave 14b non-count RI summaries clean non-finite estimates and SEs", {
  cases <- wave14b_ri_cases()
  for (case in cases) {
    fit <- case$fit
    fit$fixed$mu[] <- c(Inf, NaN)
    fit$fixed$sigma[] <- c(-Inf, NA_real_)
    if (!is.null(fit$fixed$nu)) fit$fixed$nu[] <- Inf
    fit$sdpars$mu[] <- Inf
    fit$table$std_error <- rep_len(
      c(Inf, -Inf, NA_real_, NaN, -0.5), length(case$parameter)
    )
    out <- case$summarise(fit, case$truth, profile_random_sd = FALSE)
    for (key in c("estimate", "std.error", "error")) {
      expect_identical(out[[key]], rep(NA_real_, nrow(out)))
    }
    expect_identical(out$parameter, case$parameter)

    fit <- case$fit
    fit$table <- data.frame(
      std_error = c(0.25, Inf, 0.125),
      row.names = c(case$parameter[2L], case$parameter[1L], "unrelated")
    )
    se <- case$se(fit, case$parameter)
    expect_identical(names(se), case$parameter)
    expect_identical(unname(se[2L]), 0.25)
    expect_true(all(is.na(se[-2L])))
    fit$table <- as.matrix(fit$table)
    expect_identical(case$se(fit, case$parameter), se)

    for (table in list(
      NULL, list(), 1, NA_real_, data.frame(other = 1),
      data.frame(std_error = "not numeric"),
      list(std_error = NULL), list(std_error = c(Inf, NaN)),
      matrix(NA_real_, 1L, 1L)
    )) {
      fit["table"] <- list(table)
      se <- case$se(fit, case$parameter)
      expect_identical(names(se), case$parameter)
      expect_identical(unname(se), rep(NA_real_, length(case$parameter)))
    }
  }
})

test_that("Wave 14b non-count RI profiles tolerate missing and non-finite bounds", {
  cases <- wave14b_ri_cases()
  for (case in cases) {
    fit <- case$fit
    for (ci in list(
      NULL, list(), 1, NA_real_, data.frame(),
      list(lower = NULL, upper = NULL),
      list(lower = numeric(), upper = numeric(), conf.status = character()),
      list(lower = Inf, upper = -Inf, conf.status = "ok"),
      list(lower = NaN, upper = NA_real_, profile.message = NULL),
      list(lower = "bad", upper = list(1), conf.status = NA_character_),
      list(lower = Inf, upper = NaN, conf.status = "failed", profile.message = "bad")
    )) {
      fit["ci"] <- list(ci)
      out <- case$summarise(fit, case$truth)
      expect_identical(out$parameter, case$parameter)
      expect_identical(out$profile.conf.low, rep(NA_real_, nrow(out)))
      expect_identical(out$profile.conf.high, rep(NA_real_, nrow(out)))
      expect_identical(tail(out$profile.status, 1L), "failed")
      expect_type(out$profile.message, "character")
      expect_false(anyNA(out$profile.message))
    }
    fit$ci <- list(lower = 0.2, upper = Inf, conf.status = "ok")
    out <- case$summarise(fit, case$truth)
    expect_identical(tail(out$profile.conf.low, 1L), 0.2)
    expect_identical(tail(out$profile.conf.high, 1L), NA_real_)
    expect_identical(tail(out$profile.status, 1L), "failed")
    fit$ci <- list(upper = 0.8, conf.status = "failed")
    out <- case$summarise(fit, case$truth)
    expect_identical(tail(out$profile.conf.low, 1L), NA_real_)
    expect_identical(tail(out$profile.conf.high, 1L), 0.8)
  }
})

test_that("Wave 14b non-count RI summaries reject malformed public arguments", {
  cases <- wave14b_ri_cases()
  for (case in cases) {
    fun <- case$summarise
    args <- list(fit = case$fit, truth = case$truth)
    expect_error(fun(truth = case$truth), "fit")
    expect_error(fun(fit = case$fit), "truth")
    wave14b_ri_bad_args(
      fun, args, "fit", list(NULL, 1L, FALSE, "fit", NA, data.frame(x = 1))
    )
    wave14b_ri_bad_args(
      fun, args, "truth",
      list(NULL, 1L, "truth", list(), data.frame(x = 1), list(surface = "wrong"))
    )
    for (key in c("beta_mu", "beta_sigma", "sd")) {
      for (bad in list(NULL, NA_real_, Inf, "bad", numeric(), c(wrong = 1))) {
        truth <- case$truth
        truth[key] <- list(bad)
        expect_error(fun(case$fit, truth), "truth")
      }
    }
    truth <- case$truth
    truth$sd[] <- 0
    expect_error(fun(case$fit, truth), "truth")
    truth <- case$truth
    truth$beta_mu[1L] <- Inf
    expect_error(fun(case$fit, truth), "truth")
    truth <- case$truth
    if (identical(case$stem, "student")) {
      truth$beta_nu[] <- NaN
    } else {
      truth$family <- "unsupported"
    }
    expect_error(fun(case$fit, truth), "truth")

    wave14b_ri_bad_args(
      fun, args, "profile_random_sd",
      list(NULL, NA, 1L, "yes", logical(), c(TRUE, FALSE), matrix(TRUE))
    )
    wave14b_ri_bad_args(
      fun, args, "profile_level",
      list(NULL, NA_real_, NaN, Inf, -Inf, -1, 0, 1, 2, TRUE, "0.7",
           numeric(), c(0.5, 0.7), matrix(0.7))
    )
    wave14b_ri_bad_args(
      fun, args, "elapsed",
      list(NULL, NaN, Inf, -Inf, -1, TRUE, "1", numeric(), 1:2, matrix(1))
    )
    wave14b_ri_bad_args(
      fun, args, "replicate",
      list(NULL, NaN, Inf, -1, 0, 1.5, 2^31, TRUE, "1", 1:2)
    )
    wave14b_ri_bad_args(
      fun, args, "cell_id",
      list(NULL, 1, "", character(), c("a", "b"), matrix("a"))
    )
    wave14b_ri_bad_args(
      fun, args, "warnings",
      list(NULL, NA_character_, 1, TRUE, list("bad"), matrix("bad"))
    )
    expect_error(case$se(NULL, case$parameter), "fit")
    expect_error(case$se(case$fit, NULL), "parameter")
    expect_error(case$se(case$fit, c("mu:x", NA_character_)), "parameter")
    expect_error(case$profiles(NULL, case$fit, TRUE, 0.7), "summary")
    expect_error(case$profiles(data.frame(x = 1), case$fit, TRUE, 0.7), "summary")
    summary <- fun(case$fit, case$truth, profile_random_sd = FALSE)
    expect_error(case$profiles(summary, NULL, TRUE, 0.7), "fit")
    expect_error(case$profiles(summary, case$fit, NA, 0.7), "profile_random_sd")
    expect_error(case$profiles(summary, case$fit, FALSE, Inf), "profile_level")
  }
})
