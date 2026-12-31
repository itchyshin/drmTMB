wave15b_find_file <- function(relative) {
  candidates <- c(
    file.path(c(getwd(), file.path(getwd(), ".."), file.path(getwd(), "../..")),
              "inst", "sim", relative),
    system.file("sim", relative, package = "drmTMB")
  )
  candidates <- candidates[nzchar(candidates) & file.exists(candidates)]
  if (!length(candidates)) stop("Cannot find simulation file: ", relative)
  normalizePath(candidates[[1L]], mustWork = TRUE)
}

wave15b_surfaces <- c("mu_slope", "mu_sigma_slope", "q2_scale")

wave15b_load <- function(surface) {
  prefix <- paste0("biv_gaussian_", surface)
  dgp_env <- new.env(parent = baseenv())
  fit_env <- new.env(parent = baseenv())
  sys.source(wave15b_find_file(paste0("dgp/sim_dgp_", prefix, ".R")), envir = dgp_env)
  sys.source(wave15b_find_file(paste0("fit/sim_summarise_", prefix, ".R")), envir = fit_env)
  fit_env$rho12 <- function(fit) fit[["rho"]]
  fit_env$coef.wave15b_mock <- function(object, dpar, ...) object[["coef"]][[dpar]]
  fit_env$nobs.wave15b_mock <- function(object, ...) {
    if (isTRUE(object[["warn_nobs"]])) warning("mock nobs warning")
    if (isTRUE(object[["fail_nobs"]])) stop("mock nobs failure")
    object[["n"]]
  }
  fit_env$summary.wave15b_mock <- function(object, ...) {
    if (isTRUE(object[["fail_summary"]])) stop("mock summary failure")
    list(coefficients = object[["table"]])
  }
  list(
    dgp = dgp_env[[paste0("phase18_dgp_", prefix)]],
    grid = dgp_env[[paste0("phase18_", prefix, "_conditions")]],
    summarise = fit_env[[paste0("phase18_summarise_", prefix, "_fit")]],
    se = fit_env[[paste0("phase18_", prefix, "_std_error")]],
    surface = prefix,
    size = if (surface == "mu_sigma_slope") 12L else 10L,
    cor = switch(surface, mu_slope = "rho_slope", mu_sigma_slope = "cor_mu_sigma",
                 q2_scale = "cor_sigma"),
    grid_cor = switch(surface, mu_slope = "rho_slope",
                      mu_sigma_slope = "cor_mu1_sigma1", q2_scale = "cor_sigma1_sigma2")
  )
}

wave15b_bad <- function(fun, args, key, values) {
  for (value in values) {
    call_args <- args
    call_args[key] <- list(value)
    caught <- NULL
    result <- withCallingHandlers(
      tryCatch(do.call(fun, call_args), error = identity),
      warning = function(w) {
        caught <<- conditionMessage(w)
        invokeRestart("muffleWarning")
      }
    )
    if (!is.null(caught)) stop("Unexpected warning for ", key, ": ", caught)
    if (!inherits(result, "error")) stop("Expected an error for ", key)
    if (!grepl(key, conditionMessage(result), fixed = TRUE)) {
      stop("Wrong error for ", key, ": ", conditionMessage(result))
    }
  }
  expect_true(TRUE)
}

wave15b_mock <- function(truth, parameter) {
  mixed <- identical(truth[["surface"]], "biv_gaussian_mu_sigma_slope")
  sigma1 <- if (mixed) truth[["beta_sigma1"]] else log(truth[["sigma"]][[1L]])
  sigma2 <- if (mixed) truth[["beta_sigma2"]] else log(truth[["sigma"]][[2L]])
  structure(list(
    coef = list(mu1 = truth[["beta_mu1"]], mu2 = truth[["beta_mu2"]],
                sigma1 = sigma1, sigma2 = sigma2),
    sdpars = list(mu = truth[["sd_mu"]], sigma = truth[["sd_sigma"]]),
    corpars = list(mu = truth[["rho_slope"]], sigma = truth[["cor_sigma"]],
                   mu_sigma = truth[["cor_mu_sigma"]]),
    rho = truth[["residual_rho"]],
    opt = list(convergence = 0L), sdr = list(pdHess = TRUE), n = 12L,
    table = data.frame(std_error = seq_along(parameter) / 100,
                       row.names = parameter, stringsAsFactors = FALSE)
  ), class = "wave15b_mock")
}

test_that("wave15b standalone DGP validation rejects invalid counts and seeds without warnings", {
  invalid_count <- list(NULL, numeric(), 0, -1L, 1.25, NA_integer_, NA_real_,
                        NaN, Inf, -Inf, TRUE, FALSE, "2", 2147483648,
                        -2147483648, 1e100, matrix(2), list(2))
  invalid_seed <- list(numeric(), NA_integer_, NaN, Inf, -Inf, TRUE, "1", 1.5,
                       c(1, 2), 2147483648, -2147483648, 1e100, matrix(1))
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    args <- list(n_id = 3L, n_each = 4L)
    for (key in c("n_id", "n_each")) {
      wave15b_bad(api$dgp, args, key, c(invalid_count, list(c(1, 2))))
      wave15b_bad(api$grid, args, key, c(invalid_count, list(c(2, NA), c(2, 0),
                                                         c(1, 1.5), c(1, Inf))))
    }
    wave15b_bad(api$dgp, args, "seed", invalid_seed)
    expect_error(api$dgp(50000L, 50000L), "n_id")
    expect_error(api$grid(50000L, 50000L), "n_id")
    grid <- api$grid(n_id = c(2, 3), n_each = c(3L, 4L))
    expect_identical(grid$n_id, c(2L, 3L, 2L, 3L))
    expect_identical(grid$n_each, c(3L, 3L, 4L, 4L))
    expect_identical(nrow(api$grid()), 1L)
    expect_identical(nrow(api$dgp(1L, 1L, seed = 0)), 1L)
    expect_identical(nrow(api$dgp(2L, 2L, seed = -7L)), 4L)
  }
})

test_that("wave15b condition grids validate every scalar parameter and bound", {
  bad_scalar <- list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, TRUE, "0.3",
                     c(0.1, 0.2), matrix(0.2))
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    keys <- setdiff(names(formals(api$grid)), c("n_id", "n_each"))
    for (key in keys) {
      wave15b_bad(api$grid, list(), key, bad_scalar)
      if (grepl("^(sigma|sd_)", key)) {
        wave15b_bad(api$grid, list(), key, list(0, -0.2))
      }
    }
    for (key in c(api$grid_cor, "residual_rho")) {
      wave15b_bad(api$grid, list(), key, list(-1, 1, -1.01, 1.01))
    }
    expect_equal(api$grid(residual_rho = -0.99)$residual_rho, -0.99)
  }
})

test_that("wave15b DGP validates named pairs, scales and correlations", {
  bad_pair <- list(NULL, numeric(), 1, 1:3, c(NA, 1), c(NaN, 1), c(Inf, 1),
                   c(TRUE, FALSE), c("1", "2"), matrix(c(1, 2), 1L),
                   c(wrong = 1, other = 2), c(x = 1, x = 2),
                   stats::setNames(c(1, 2), c(NA_character_, "x")))
  bad_cor <- list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, -1, 1, -2, 2,
                  c(0.1, 0.2), FALSE, "0.2", matrix(0.2))
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    args <- list(n_id = 3L, n_each = 4L, seed = 17L)
    pair_keys <- c("beta_mu1", "beta_mu2")
    if (surface == "mu_sigma_slope") {
      pair_keys <- c(pair_keys, "beta_sigma1", "beta_sigma2")
      for (key in c("sd_mu", "sd_sigma")) {
        wave15b_bad(api$dgp, args, key,
                    list(NULL, numeric(), 0, -1, NA_real_, NaN, Inf, TRUE,
                         "0.1", c(1, 2), matrix(1), c(wrong = 1),
                         stats::setNames(0.2, NA_character_)))
      }
      expect_error(api$dgp(2, 3, sd_mu = 0), "value must be positive")
      expect_error(api$dgp(2, 3, sd_sigma = c(wrong = 0.1)), "unnamed or named")
      expect_error(api$dgp(2, 3, sd_sigma = Inf), "finite numeric vector of length 1")
    } else {
      sd_key <- if (surface == "mu_slope") "sd_mu" else "sd_sigma"
      pair_keys <- c(pair_keys, "sigma", sd_key)
      for (key in c("sigma", sd_key)) {
        wave15b_bad(api$dgp, args, key, list(c(0, 1), c(1, -0.1)))
      }
      expect_error(api$dgp(2, 3, sigma = c(1, 0)), "values must be positive")
    }
    for (key in pair_keys) wave15b_bad(api$dgp, args, key, bad_pair)
    for (key in c(api$cor, "residual_rho")) wave15b_bad(api$dgp, args, key, bad_cor)
    dat <- api$dgp(3, 4, beta_mu1 = c(0.1, 0.2), residual_rho = -0.9, seed = 17)
    expect_named(attr(dat, "truth")[["beta_mu1"]], c("(Intercept)", "x"))
    expect_true(all(is.finite(dat$y1)))
    expect_true(all(is.finite(dat$y2)))
    expect_true(all(dat$sigma1 > 0 & dat$sigma2 > 0))
  }
})

test_that("wave15b grids keep row-specific parameters without recycling", {
  for (surface in wave15b_surfaces) {
    grid <- wave15b_load(surface)$grid
    rho <- c(.1, .2, .3, .4)
    expect_identical(grid(c(36, 72), c(6, 8), residual_rho = rho)$residual_rho, rho)
    expect_error(grid(c(36, 72), c(6, 8), residual_rho = rho[1:2]), "residual_rho")
    expect_error(grid(c(36, 72), 6, residual_rho = c(.1, 1)), "residual_rho")
  }
})

test_that("wave15b seeds work with and without shared helpers", {
  withr::local_seed(91L)
  for (surface in wave15b_surfaces) {
    standalone <- wave15b_load(surface)$dgp
    shared <- wave15b_load(surface)$dgp
    for (file in c("R/sim_registry.R", "R/sim_utils.R")) {
      sys.source(wave15b_find_file(file), envir = environment(shared))
    }
    before <- get(".Random.seed", envir = .GlobalEnv)
    for (seed in c(-7L, 0L, 7L)) {
      expect_identical(shared(3, 4, seed = seed), standalone(3, 4, seed = seed))
      expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    }
  }
})

test_that("wave15b seeded draws preserve RNG state and metadata", {
  withr::local_seed(91L)
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    before <- get(".Random.seed", envir = .GlobalEnv)
    first <- api$dgp(3L, 4L, seed = 41L, cell_id = "cell", replicate = 2L)
    expect_identical(get(".Random.seed", envir = .GlobalEnv), before)
    second <- api$dgp(3L, 4L, seed = 41L, cell_id = "cell", replicate = 2L)
    expect_identical(first, second)
    expect_identical(names(first), c("y1", "y2", "x", "id", "mu1", "mu2",
                                   "sigma1", "sigma2", "cell_id", "replicate"))
    expect_identical(first$cell_id, rep("cell", 12L))
    expect_identical(first$replicate, rep(2L, 12L))
    expect_identical(attr(first, "truth")[["surface"]], api$surface)
    expect_identical(nrow(api$dgp(2, 3, seed = NULL)), 6L)
    expect_false(identical(get(".Random.seed", envir = .GlobalEnv), before))
  }
})

test_that("wave15b metadata guards reject recycling and malformed arguments", {
  bad_cell <- list(NULL, character(), "", "  ", c("a", "b"), TRUE, 1, matrix("a"))
  bad_rep <- list(NULL, numeric(), 0, -1, 1.1, Inf, NaN, TRUE, "1", 1:2,
                  2147483648, -2147483648, matrix(1))
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    args <- list(n_id = 3L, n_each = 4L, seed = 4L)
    dat <- do.call(api$dgp, args)
    summary_args <- list(fit = NULL, truth = dat)
    wave15b_bad(api$dgp, args, "cell_id", bad_cell)
    wave15b_bad(api$dgp, args, "replicate", bad_rep)
    wave15b_bad(api$summarise, summary_args, "cell_id", bad_cell)
    wave15b_bad(api$summarise, summary_args, "replicate", bad_rep)
    wave15b_bad(api$summarise, summary_args, "elapsed",
                list(NULL, numeric(), -1, NaN, Inf, -Inf, TRUE, "1", 1:2, matrix(1)))
    wave15b_bad(api$summarise, summary_args, "warnings",
                list(NULL, NA_character_, TRUE, 1L, list("warn"), matrix("warn")))
    out <- api$summarise(NULL, dat, cell_id = "cell", replicate = 2L,
                         elapsed = 0, warnings = c("first", "second"))
    expect_true(all(out$warning_count == 2L))
    expect_true(all(out$warnings == "first | second"))
    expect_true(all(out$elapsed == 0))
  }
})

test_that("wave15b failed fits retain the full parameter contract without warnings", {
  withr::local_options(list(warnPartialMatchDollar = TRUE, warnPartialMatchArgs = TRUE))
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    dat <- api$dgp(3L, 4L, seed = 7L)
    truth <- attr(dat, "truth")
    failed <- list(NULL, structure("failed", class = "try-error"),
                   simpleError("failed"), FALSE, 1, "not a fit", data.frame(a = 1),
                   list(), list(opt = 1, sdr = 1, sdpars = 1, corpars = 1),
                   list(optimal = list(convergence = 0), sdr_extra = list(pdHess = TRUE)))
    for (fit in failed) {
      expect_silent(out <- api$summarise(fit, dat))
      expect_identical(nrow(out), api$size)
      expect_identical(names(out), c("surface", "cell_id", "replicate", "parameter",
                                     "parameter_class", "truth", "estimate", "std.error",
                                     "error", "converged", "pdHess", "nobs", "elapsed",
                                     "warning_count", "warnings"))
      expect_false(any(out$converged))
      expect_false(any(out$pdHess))
      expect_true(all(is.na(out$estimate)))
      expect_true(all(is.na(out$std.error)))
      expect_true(all(is.na(out$error)))
      expect_true(all(is.finite(out$truth)))
      expect_type(out$estimate, "double")
      expect_type(out$std.error, "double")
      expect_identical(out$parameter[[api$size]], "rho12")
      expect_identical(out$parameter_class[[api$size]], "residual_rho12")
    }
    expect_identical(api$summarise(NULL, truth), api$summarise(NULL, dat))
    expect_identical(api$summarise(truth = truth), api$summarise(NULL, truth))
    expect_true(all(is.na(api$summarise(NULL, truth)$nobs)))
    expect_identical(api$se(NULL, c("a", "b")), c(a = NA_real_, b = NA_real_))
    for (bad in list(NULL, 1, NA_character_, "", c("a", " "), matrix("a"))) {
      expect_error(api$se(NULL, bad), "parameter")
    }
  }
})

test_that("wave15b truth validation is exact and rejects malformed fields", {
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    dat <- api$dgp(3L, 4L, seed = 8L)
    truth <- attr(dat, "truth")
    expect_error(api$summarise(NULL), "truth")
    for (bad in list(NULL, 1, "wrong", list(), data.frame(a = 1),
                     list(surface = api$surface), list(surface = "wrong"))) {
      expect_error(api$summarise(NULL, bad), "truth")
    }
    bad <- truth
    bad[["surface"]] <- "another_surface"
    expect_error(api$summarise(NULL, bad), "truth")
    fields <- setdiff(names(truth), c("surface", "n_id", "n_each"))
    for (key in fields) {
      bad <- truth
      bad[[key]] <- NULL
      expect_error(api$summarise(NULL, bad), "truth")
      bad <- truth
      bad[[key]][[1L]] <- Inf
      expect_error(api$summarise(NULL, bad), "truth")
      bad <- truth
      names(bad[[key]])[[1L]] <- "wrong"
      expect_error(api$summarise(NULL, bad), "truth")
      bad <- truth
      bad[[key]] <- unname(bad[[key]])
      expect_error(api$summarise(NULL, bad), "truth")
      if (grepl("^(sigma$|sd_)", key)) {
        bad <- truth
        bad[[key]][[1L]] <- 0
        expect_error(api$summarise(NULL, bad), "truth")
      }
    }
    for (key in c(api$cor, "residual_rho")) {
      bad <- truth
      bad[[key]][[1L]] <- -1
      expect_error(api$summarise(NULL, bad), "truth")
    }
    for (key in c("n_id", "n_each")) {
      bad <- truth
      bad[[key]] <- 2147483648
      expect_error(api$summarise(NULL, bad), "truth")
    }
    minimal <- truth[setdiff(names(truth), c("n_id", "n_each"))]
    expect_identical(api$summarise(NULL, minimal), api$summarise(NULL, truth))
    attr(dat, "truth") <- list(surface = api$surface)
    expect_error(api$summarise(NULL, dat), "truth")
  }
})

test_that("wave15b mock fits preserve estimates, diagnostics and SE matching", {
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    dat <- api$dgp(3L, 4L, seed = 9L)
    truth <- attr(dat, "truth")
    baseline <- api$summarise(NULL, truth)
    fit <- wave15b_mock(truth, baseline$parameter)
    expect_silent(out <- api$summarise(fit, dat))
    expect_identical(out$parameter, baseline$parameter)
    expect_equal(out$estimate, out$truth, tolerance = 1e-12)
    expect_equal(out$error, rep(0, api$size), tolerance = 1e-12)
    expect_equal(out$std.error, seq_len(api$size) / 100)
    expect_true(all(out$pdHess))
    expect_true(all(out$converged))
    expect_identical(out$nobs, rep(12L, api$size))
    expect_identical(out$parameter[1:4], c("mu1:(Intercept)", "mu1:x",
                                         "mu2:(Intercept)", "mu2:x"))
    if (surface == "mu_sigma_slope") {
      expect_identical(out$parameter[5:8], c("sigma1:(Intercept)", "sigma1:x",
                                           "sigma2:(Intercept)", "sigma2:x"))
    } else {
      expect_identical(out$parameter[5:6], c("sigma1", "sigma2"))
    }
    fit$table <- fit$table[rev(seq_len(api$size)), , drop = FALSE]
    expect_equal(api$summarise(fit, truth)$std.error, out$std.error)
    for (sdr in list(NULL, list(), list(pdHess = NULL), list(pdHess = NA),
                     list(pdHess = FALSE), list(pdHess = 1),
                     list(pdHess = c(TRUE, TRUE)), list(pdHessian = TRUE))) {
      partial <- fit
      partial[["sdr"]] <- sdr
      expect_silent(checked <- api$summarise(partial, truth))
      expect_false(any(checked$pdHess))
      expect_false(anyNA(checked$pdHess))
      expect_equal(checked$estimate, out$estimate)
    }
    for (code in list(NULL, NA_integer_, 1L, "0", c(0, 0), Inf)) {
      partial <- fit
      partial[["opt"]] <- list(convergence = code)
      expect_false(any(api$summarise(partial, truth)$converged))
    }
    fit$warn_nobs <- TRUE
    expect_silent(checked <- api$summarise(fit, truth))
    expect_identical(checked$nobs, rep(12L, api$size))
    fit$fail_nobs <- TRUE
    expect_silent(checked <- api$summarise(fit, truth))
    expect_true(all(is.na(checked$nobs)))
    fit$fail_nobs <- FALSE
    for (n in list(NULL, Inf, NA_real_, -1, 1.5, c(1, 2), "12", TRUE)) {
      fit[["n"]] <- n
      expect_silent(checked <- api$summarise(fit, truth))
      expect_true(all(is.na(checked$nobs)))
    }
  }
})

test_that("wave15b non-finite and partial estimates and SEs become clean missing values", {
  for (surface in wave15b_surfaces) {
    api <- wave15b_load(surface)
    truth <- attr(api$dgp(3L, 4L, seed = 11L), "truth")
    baseline <- api$summarise(NULL, truth)
    valid <- wave15b_mock(truth, baseline$parameter)
    fit <- valid
    fit$coef$mu1[] <- c(Inf, NaN)
    fit$coef$mu2[[1L]] <- -Inf
    fit$coef$sigma1[[1L]] <- -Inf
    fit$coef$sigma2[[1L]] <- if (surface == "mu_sigma_slope") NaN else 1000
    fit$rho <- Inf
    fit$sdpars <- lapply(fit$sdpars, function(x) {
      if (length(x)) x[[1L]] <- Inf
      x
    })
    fit$corpars <- lapply(fit$corpars, function(x) {
      if (length(x)) x[[1L]] <- NaN
      x
    })
    fit$table$std_error[1:4] <- c(Inf, -Inf, NaN, -0.2)
    expect_silent(out <- api$summarise(fit, truth))
    expect_true(all(is.na(out$estimate[c(1:3, 5L, api$size - 1L, api$size)])))
    expect_true(is.na(out$estimate[[if (surface == "mu_sigma_slope") 7L else 6L]]))
    expect_true(all(is.na(out$std.error[1:4])))
    expect_true(all(is.finite(out$std.error[-(1:4)])))
    expect_true(all(is.na(out$error[is.na(out$estimate)])))
    for (key in c("estimate", "std.error", "error")) {
      expect_false(any(is.infinite(out[[key]])))
      expect_false(any(is.nan(out[[key]])))
    }
    partial <- valid
    partial$coef$mu1 <- c(x = 0.2)
    partial$coef$mu2 <- NULL
    partial$coef$sigma1 <- character()
    partial$sdpars <- NULL
    partial$corpars <- NULL
    partial$rho <- NULL
    partial$table <- partial$table[2L, , drop = FALSE]
    expect_silent(out <- api$summarise(partial, truth))
    expect_identical(nrow(out), api$size)
    expect_true(is.na(out$estimate[[1L]]))
    expect_equal(out$estimate[[2L]], 0.2)
    expect_true(all(is.na(out$estimate[3:5])))
    expect_true(all(is.na(out$estimate[(api$size - 3L):api$size])))
    expect_equal(out$std.error[[2L]], 0.02)
    expect_true(all(is.na(out$std.error[-2L])))
    for (table in list(NULL, list(), data.frame(other = 1),
                       data.frame(std_error = "bad"), matrix(1),
                       data.frame(std_error = TRUE))) {
      partial <- valid
      partial[["table"]] <- table
      expect_silent(out <- api$summarise(partial, truth))
      expect_true(all(is.na(out$std.error)))
    }
    partial <- valid
    partial$fail_summary <- TRUE
    expect_silent(out <- api$summarise(partial, truth))
    expect_true(all(is.na(out$std.error)))
    expect_equal(out$estimate, out$truth, tolerance = 1e-12)
  }
})
