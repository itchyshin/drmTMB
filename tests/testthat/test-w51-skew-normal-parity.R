# #1631. The order of Julia coefficient blocks, summary rows and covariance
# rows can all differ. Use the actual public Julia methods without starting Julia.
w51_skew_sim <- function(pkg = find.package("drmTMB")) {
  # A callr child does not inherit the parent session's system.file shim.
  installed <- file.exists(file.path(pkg, "Meta", "package.rds"))
  sim <- if (installed) file.path(pkg, "sim") else file.path(pkg, "inst", "sim")
  env <- new.env(parent = environment())
  for (script in c(
    "R/sim_registry.R", "R/sim_utils.R", "R/sim_runner.R", "R/sim_aggregate.R",
    "R/sim_uncertainty.R", "R/sim_bootstrap.R",
    "dgp/sim_dgp_skew_normal_fixed_effect.R",
    "fit/sim_summarise_skew_normal_fixed_effect.R",
    "run/sim_run_skew_normal_fixed_effect_smoke.R",
    "run/sim_summary_skew_normal_fixed_effect_smoke.R",
    "run/sim_write_skew_normal_fixed_effect_grid.R"
  )) {
    sys.source(file.path(sim, script), env)
  }
  env
}

w51_skew_bridge <- function(dat) {
  truth <- attr(dat, "truth")
  blocks <- list(mu = truth$beta_mu, sigma = truth$beta_sigma, nu = truth$beta_nu)
  theta <- unlist(blocks, use.names = FALSE)
  names(theta) <- c("mu_(Intercept)", "mu_x", "sigma_(Intercept)", "sigma_z",
                    "nu_(Intercept)", "nu_w")
  V <- diag((seq_along(theta) / 100)^2)
  dimnames(V) <- list(names(theta), names(theta))
  structure(list(
    model = list(model_type = "skew_normal"), family = skew_normal(),
    coefficients = blocks[c("mu", "nu", "sigma")],
    coef_vector = rev(theta), vcov = V[c(2:6, 1), c(2:6, 1)],
    nobs = nrow(dat), opt = list(convergence = 0L), logLik = -35,
    uncertainty = list(status = "ok", se = TRUE)
  ), class = "drmTMB_julia")
}

test_that("skew-normal summaries pair the Julia parameter and term by name", {
  s <- w51_skew_sim()
  d <- s$phase18_dgp_skew_normal_fe(60L, seed = 1631L)
  fit <- w51_skew_bridge(d)
  out <- s$phase18_summarise_skew_normal_fe_fit(fit, d)
  expect_identical(out$parameter, c(
    "mu:(Intercept)", "mu:x", "sigma:(Intercept)", "sigma:z", "nu:(Intercept)", "nu:w"
  ))
  expect_equal(out$error, rep(0, 6))
  expect_equal(out$std.error, (1:6) / 100)
  expect_true(all(out$engine == "julia" & out$converged))
  expect_true(all(is.na(out$pdHess)))
  expect_equal(out$logLik, rep(-35, 6))
  expect_true(all(out$bootstrap.status == "not_requested"))
  wald <- s$phase18_add_wald_intervals(out)
  expect_equal(wald$conf.high - out$truth, qnorm(.975) * (1:6) / 100)
  expect_equal(out$truth - wald$conf.low, qnorm(.975) * (1:6) / 100)
})

test_that("a failed Julia fit and unavailable uncertainty stay visible", {
  s <- w51_skew_sim()
  d <- s$phase18_dgp_skew_normal_fe(60L, seed = 1632L)
  fit <- w51_skew_bridge(d)
  fit$opt$convergence <- 1L
  bad <- s$phase18_summarise_skew_normal_fe_fit(fit, d)
  expect_identical(unique(bad$convergence_status), "not_converged")
  expect_true(all(is.finite(bad$std.error)))
  fit$uncertainty$se <- FALSE
  out <- s$phase18_summarise_skew_normal_fe_fit(fit, d)
  expect_false(any(out$converged))
  expect_true(all(is.na(out$std.error)))
  expect_true(all(s$phase18_add_wald_intervals(out)$interval_status == "failed"))

  fit <- w51_skew_bridge(d)
  fit$vcov["nu_w", "nu_w"] <- NA_real_
  se <- s$phase18_skew_normal_fe_fixed_effect_se(fit, c("nu:w", "sigma:z", "other"))
  expect_equal(unname(se), c(NA, .04, NA))
  wrong <- fit
  wrong$nobs <- nrow(d) - 1L
  expect_error(s$phase18_summarise_skew_normal_fe_fit(wrong, d), "observation count")
  wrong <- fit
  wrong$coefficients$mu["extra"] <- 0
  expect_error(s$phase18_summarise_skew_normal_fe_fit(wrong, d), "named mu")
  wrong <- fit
  wrong$logLik <- c(-35, -70)
  expect_error(s$phase18_summarise_skew_normal_fe_fit(wrong, d), "one log likelihood")
  fit$model$model_type <- "student"
  expect_error(s$phase18_summarise_skew_normal_fe_fit(fit, d), "skew_normal")
})

test_that("skew-normal recovery uses public means, log SDs and signed slants", {
  s <- w51_skew_sim()
  d <- s$phase18_dgp_skew_normal_fe(720L, beta_nu = c(-2.5, .35), seed = 20261228L)
  fit <- s$phase18_fit_skew_normal_fe(d, data.frame(id = 1L))
  z <- s$phase18_summarise_skew_normal_fe_fit(fit, d)
  expect_identical(unique(z$convergence_status), "converged")
  expect_true(all(z$converged & z$pdHess))
  expect_equal(z$std.error, unname(sqrt(diag(vcov(fit)))[z$parameter]), tolerance = 1e-10)
  b <- setNames(z$estimate, z$parameter)
  mu <- b[["mu:(Intercept)"]] + b[["mu:x"]] * d$x
  sigma <- exp(b[["sigma:(Intercept)"]] + b[["sigma:z"]] * d$z)
  nu <- b[["nu:(Intercept)"]] + b[["nu:w"]] * d$w
  expect_equal(unname(predict(fit, dpar = "mu")), mu, tolerance = 1e-10)
  expect_equal(unname(predict(fit, dpar = "sigma")), sigma, tolerance = 1e-10)
  expect_equal(unname(predict(fit, dpar = "nu")), nu, tolerance = 1e-10)
  expect_lt(mean(nu), 0)
  shift <- sqrt(2 / pi) * nu / sqrt(1 + nu^2)
  omega <- sigma / sqrt(1 - shift^2)
  u <- (d$y - mu) / omega + shift
  ll <- sum(log(2) + dnorm(u, log = TRUE) + pnorm(nu * u, log.p = TRUE) - log(omega))
  expect_lt(abs(unique(z$logLik) - ll), 1e-7)
})

test_that("Julia simulation refuses unsupported refits before fitting", {
  s <- w51_skew_sim()
  run <- s$phase18_run_skew_normal_fe_smoke
  for (bad in list("j", "other", NA_character_, c("tmb", "julia"), NULL)) {
    expect_error(run(engine = bad), "engine")
  }
  expect_error(run(engine = "julia", bootstrap_nsim = 1), "bootstrap")
  expect_error(run(engine = "julia", profile_parameters = "mu:x"), "profile")
  expect_error(run(engine = "julia", backend = "multicore", cores = 2), "multicore")
  d <- s$phase18_dgp_skew_normal_fe(60L, seed = 1633L)
  fit <- w51_skew_bridge(d)
  expect_error(s$phase18_summarise_skew_normal_fe_fit(fit, d, bootstrap_nsim = 1), "bootstrap")
  refit <- s$phase18_skew_normal_fe_bootstrap_refit(d)
  expect_error(refit(fit, list(sim_1 = d$y), 1L), "bootstrap")
})

test_that("paired skew-normal evidence matches seed, replicate and all six terms", {
  s <- w51_skew_sim()
  d <- s$phase18_dgp_skew_normal_fe(60L, seed = 1634L)
  x <- s$phase18_summarise_skew_normal_fe_fit(w51_skew_bridge(d), d, "cell", 1L)
  manifest <- data.frame(cell_id = "cell", replicate = 1:2, seed = 1634:1635,
                         status = c("ok", "error"))
  r <- list(manifest = manifest, data = transform(x, engine = "tmb"))
  j <- list(manifest = manifest[2:1, ], data = x[6:1, ])
  compare <- s$phase18_skew_normal_fe_agreement
  a <- compare(r, j)
  expect_equal(a$attempted, 2)
  expect_equal(a$paired, 1)
  expect_equal(a$tmb_errors, 1)
  expect_equal(a$julia_errors, 1)
  expect_equal(a$coef_match, 1)
  expect_equal(a$se_match, 1)
  expect_equal(a$status_match, 1)
  expect_equal(a$logLik_match, 1)

  bad <- j
  bad$data$std.error[1] <- NA_real_
  bad$data$estimate[2] <- bad$data$estimate[2] + .01
  bad$data$logLik <- -36
  bad$data$convergence_status <- "degenerate"
  a <- compare(r, bad)
  expect_equal(a$se_match, 0)
  expect_equal(a$coef_match, 0)
  expect_equal(a$status_match, 0)
  expect_equal(a$logLik_match, 0)
  bad <- j
  bad$manifest$seed[1] <- 9L
  expect_error(compare(r, bad), "seeds")
  bad <- j
  bad$data$parameter[2] <- bad$data$parameter[1]
  expect_error(compare(r, bad), "distinct")
  bad <- j
  bad$data$truth[1] <- 0
  expect_error(compare(r, bad), "truth")
})

test_that("paired grids preserve both engines' files and reject stale settings", {
  s <- w51_skew_sim()
  directory <- withr::local_tempdir()
  cell <- s$phase18_skew_normal_fe_conditions(
    n = 720L, nu_intercept = 2.5, nu_slope = .35, sigma_slope = .2, rho_xw = .2
  )
  native <- s$phase18_write_skew_normal_fe_grid_outputs(directory, cell, n_rep = 1L)
  # Exercise the real writer, registry, summary and methods without JuliaCall.
  s$drmTMB <- function(..., data, engine) {
    stopifnot(engine == "julia")
    w51_skew_bridge(data)
  }
  bridge <- s$phase18_write_skew_normal_fe_grid_outputs(
    directory, cell, n_rep = 1L, engine = "julia"
  )
  expect_false(identical(native$result_dir, bridge$result_dir))
  expect_false(identical(native$table_dir, bridge$table_dir))
  expect_identical(native$summary$manifest$seed, bridge$summary$manifest$seed)
  expect_identical(unique(read.csv(native$paths$replicate_csv)$engine), "tmb")
  expect_identical(unique(read.csv(bridge$paths$replicate_csv)$engine), "julia")
  expect_equal(bridge$summary$wald_coverage$n_interval, rep(1L, 6))
  expect_true(all(is.na(bridge$summary$aggregate$pdHess_rate)))
  expect_equal(bridge$summary$aggregate$bias, rep(0, 6))
  s$drmTMB <- function(...) stop("cache miss")
  run <- function(conditions = cell, seed = 20260618L, ...) {
    s$phase18_run_skew_normal_fe_smoke(
      conditions = conditions, n_rep = 1L, master_seed = seed,
      result_dir = native$result_dir, ...
    )
  }
  expect_true(run(engine = "julia")$results[[1]]$skipped)
  expect_true(run()$results[[1]]$skipped)
  expect_error(run(seed = 42L), "Cached")
  expect_error(run(transform(cell, beta_mu_x = -.4)), "Cached")
  expect_error(run(bootstrap_nsim = 2L), "Cached")
  expect_error(run(engine = "julia", backend = c(a = "multicore")), "multicore")
})

test_that("a skew-normal grid resumes after a failed replicate", {
  s <- w51_skew_sim()
  directory <- withr::local_tempdir()
  calls <- 0L
  s$drmTMB <- function(..., data, engine) {
    calls <<- calls + 1L
    if (calls == 1L) stop("forced failure")
    w51_skew_bridge(data)
  }
  cell <- s$phase18_skew_normal_fe_conditions(
    n = 60L, nu_intercept = 2.5, nu_slope = .35, sigma_slope = .2, rho_xw = .2
  )
  run <- function(conditions = cell) {
    s$phase18_run_skew_normal_fe_smoke(
      conditions = conditions, n_rep = 2L, result_dir = directory, engine = "julia"
    )
  }
  status <- function(x) unname(vapply(x$results, `[[`, "", "status"))
  first <- run()
  expect_identical(status(first), c("error", "ok"))
  again <- run()
  expect_identical(calls, 2L)
  expect_true(all(vapply(again$results, `[[`, TRUE, "skipped")))
  expect_identical(status(again), c("error", "ok"))
  expect_identical(again$summary, first$summary)
  # The failed replicate still refuses a resume under other settings.
  unlink(s$phase18_result_path(
    file.path(directory, "julia"), first$registry$seeds$cell_id[[2L]], 2L
  ))
  expect_error(run(transform(cell, beta_mu_x = -.4)), "Cached")
})

test_that("a live skew-normal pair agrees on likelihood, estimates and Wald limits", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("callr")
  # Keep JuliaCall in its own process. Source the exact simulation scripts
  # from the package under test even when running under pkgload.
  out <- callr::r(function(load_sim, jl_path, pkg) {
    if (file.exists(file.path(pkg, "DESCRIPTION")) && dir.exists(file.path(pkg, "R")) &&
        !file.exists(file.path(pkg, "Meta", "package.rds"))) {
      pkgload::load_all(pkg, quiet = TRUE)
    } else {
      library(drmTMB, lib.loc = dirname(pkg))
    }
    # Resolve the fitting functions from the package attached in this child.
    environment(load_sim) <- globalenv()
    options(drmTMB.DRModels.jl.path = jl_path)
    s <- load_sim(pkg)
    data <- s$phase18_dgp_skew_normal_fe(720L, beta_nu = c(2.5, .35), seed = 20261228L)
    lapply(c("tmb", "julia"), function(engine) {
      fit <- s$phase18_fit_skew_normal_fe(data, data.frame(id = 1L), engine)
      z <- s$phase18_summarise_skew_normal_fe_fit(fit, data)
      s$phase18_add_wald_intervals(z)
    })
  }, args = list(w51_skew_sim, drm_test_drmjl_path(), find.package("drmTMB")))
  r <- out[[1]]
  j <- out[[2]]
  expect_identical(r$parameter, j$parameter)
  expect_identical(unique(r$engine), "tmb")
  expect_identical(unique(j$engine), "julia")
  expect_true(all(r$convergence_status == "converged" & j$convergence_status == "converged"))
  expect_lt(max(abs(r$logLik - j$logLik)), 1e-4)
  expect_lt(max(abs(r$estimate - j$estimate)), 1e-4)
  expect_lt(max(abs(r$std.error - j$std.error) / pmax(r$std.error, j$std.error)), 1e-3)
  expect_lt(max(abs(r$conf.low - j$conf.low)), 1e-4)
  expect_lt(max(abs(r$conf.high - j$conf.high)), 1e-4)
})
