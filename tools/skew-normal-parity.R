# Reproduce #1631 with this checkout installed and DRMODELS_JL_PATH set.
# Run "Rscript tools/skew-normal-parity.R out 1" through "out 6", each in
# a fresh process. Then run "Rscript tools/skew-normal-parity.R out report".
# The report also needs sn and glmmTMB. No simulation runs on package load.
library(drmTMB)
for (script in c(
  "R/sim_registry.R", "R/sim_utils.R", "R/sim_runner.R",
  "R/sim_uncertainty.R", "R/sim_bootstrap.R",
  "dgp/sim_dgp_skew_normal_fixed_effect.R",
  "fit/sim_summarise_skew_normal_fixed_effect.R",
  "run/sim_run_skew_normal_fixed_effect_smoke.R",
  "run/sim_summary_skew_normal_fixed_effect_smoke.R"
)) {
  source(system.file("sim", script, package = "drmTMB", mustWork = TRUE))
}

# Both engines estimate six coefficients, including nu:w at the Gaussian null.
design <- phase18_skew_normal_fe_conditions(
  n = c(720L, 1440L), nu_intercept = c(-2.5, 0, 2.5),
  nu_slope = .35, sigma_slope = .2, rho_xw = .2
)
design$nu_slope[design$nu_intercept == 0] <- 0

run_cell <- function(i, directory, reps = 500L) {
  file <- file.path(directory, paste0("cell-", i, ".rds"))
  if (file.exists(file)) stop("Choose an empty directory for a new run.")
  condition <- design[i, , drop = FALSE]
  pair <- lapply(c("tmb", "julia"), function(engine) {
    run <- phase18_run_skew_normal_fe_smoke(
      conditions = condition, n_rep = reps, master_seed = 20261228L + i,
      engine = engine
    )
    list(manifest = phase18_result_manifest(run$results), data = run$summary)
  })
  names(pair) <- c("tmb", "julia")
  saveRDS(list(condition = condition, fits = pair, session = sessionInfo()), file)
}

# All four packages fit the same model only when scale and shape are constant.
# sn's centred gamma1 is skewness. The comparable slant is its direct alpha.
reference_fits <- function(shape) {
  d <- phase18_dgp_skew_normal_fe(
    n = 720L, beta_nu = c(shape, 0), beta_sigma = c(log(.7), 0), seed = 20261228L
  )
  row <- function(method, beta, ll) {
    native <- phase18_skew_normal_fe_public_to_native(
      beta[1] + beta[2] * d$x, exp(beta[3]), beta[4]
    )
    check <- sum(sn::dsn(d$y, xi = native$xi, omega = native$omega,
                         alpha = beta[4], log = TRUE))
    data.frame(true_nu = shape, method = method, mu = beta[[1]], x = beta[[2]],
               log_sigma = beta[[3]], nu = beta[[4]], logLik = as.numeric(ll),
               density_error = abs(as.numeric(ll) - check))
  }
  a <- sn::selm(y ~ x, family = "SN", data = d)
  cp <- coef(a, param.type = "CP")
  dp <- coef(a, param.type = "DP")
  ref <- row("sn", c(cp[1:2], log(cp["s.d."]), dp["alpha"]), sn::logLik(a))

  # A nonzero starting slant avoids the stationary point at symmetry.
  b <- glmmTMB::glmmTMB(
    y ~ x, data = d, family = glmmTMB::skewnormal(), start = list(psi = sign(shape)),
    control = glmmTMB::glmmTMBControl(optimizer = optim, optArgs = list(method = "BFGS"),
                                      optCtrl = list(reltol = 1e-12))
  )
  stopifnot(b$fit$convergence == 0, isTRUE(b$sdr$pdHess))
  fe <- glmmTMB::fixef(b)
  glmm <- row("glmmTMB", c(fe$cond, fe$disp, glmmTMB::family_params(b)), logLik(b))
  drm <- lapply(c("tmb", "julia"), function(engine) {
    fit <- drmTMB(bf(y ~ x, sigma ~ 1, nu ~ 1), family = skew_normal(),
                  data = d, engine = engine)
    stopifnot(is_converged(fit))
    cf <- coef(fit)
    row(engine, c(cf$mu, cf$sigma, cf$nu), logLik(fit))
  })
  rows <- do.call(rbind, c(list(ref, glmm), drm))
  stopifnot(all(rows$density_error < 1e-6),
            all(abs(rows$logLik - ref$logLik) < 1e-6),
            all(vapply(rows[3:6], function(x) max(abs(x - x[1])) < 1e-4, logical(1))))
  rows
}

# Recovery conditions on public convergence. Coverage per attempted dataset
# also counts errors, nonconvergence and unavailable intervals as misses.
recovery <- function(run) {
  x <- phase18_add_wald_intervals(run$data, interval_scale = "formula_coefficient")
  attempted <- nrow(run$manifest)
  do.call(rbind, lapply(split(x, x$parameter), function(z) {
    good <- z$convergence_status %in% "converged" & is.finite(z$error)
    errors <- z$error[good]
    available <- good & z$interval_status == "ok"
    hit <- available & z$conf.low <= z$truth & z$truth <= z$conf.high
    p <- sum(hit) / attempted
    data.frame(
      engine = z$engine[1], parameter = z$parameter[1], truth = z$truth[1],
      attempted = attempted, usable = sum(good), intervals = sum(available),
      bias = if (length(errors)) mean(errors) else NA_real_,
      bias_mcse = if (length(errors)) phase18_mcse_mean(errors) else NA_real_,
      rmse = if (length(errors)) sqrt(mean(errors^2)) else NA_real_,
      rmse_mcse = if (length(errors)) phase18_mcse_rmse(errors) else NA_real_,
      covered = sum(hit), coverage = p, coverage_mcse = sqrt(p * (1 - p) / attempted),
      conditional_coverage = if (any(available)) sum(hit) / sum(available) else NA_real_
    )
  }))
}

# Evaluate the public coefficients independently on the original data. This
# distinguishes a likelihood discrepancy from two different fitted solutions.
check_density <- function(cell) {
  fits <- cell$fits
  one <- function(x, d) {
    b <- setNames(x$estimate, x$parameter)
    mu <- b[["mu:(Intercept)"]] + d$x * b[["mu:x"]]
    sigma <- exp(b[["sigma:(Intercept)"]] + d$z * b[["sigma:z"]])
    nu <- b[["nu:(Intercept)"]] + d$w * b[["nu:w"]]
    native <- phase18_skew_normal_fe_public_to_native(mu, sigma, nu)
    sum(sn::dsn(d$y, xi = native$xi, omega = native$omega, alpha = nu, log = TRUE))
  }
  tmb <- split(fits$tmb$data, fits$tmb$data$replicate)
  julia <- split(fits$julia$data, fits$julia$data$replicate)
  seeds <- with(fits$tmb$manifest, setNames(seed, replicate))
  rows <- lapply(intersect(names(tmb), names(julia)), function(k) {
    d <- phase18_dgp_skew_normal_fe_cell(cell$condition, seeds[[k]], "check", as.integer(k))
    a <- one(tmb[[k]], d)
    b <- one(julia[[k]], d)
    c(tmb_error = abs(a - tmb[[k]]$logLik[1]), julia_error = abs(b - julia[[k]]$logLik[1]),
      difference = a - b)
  })
  z <- do.call(rbind, rows)
  if (!length(rows) || any(!is.finite(z))) stop("Missing paired density evidence.")
  data.frame(max_density_error = max(z[, c("tmb_error", "julia_error")]),
             tmb_higher = sum(z[, "difference"] > 1e-4),
             julia_higher = sum(z[, "difference"] < -1e-4),
             max_logLik_gap = max(abs(z[, "difference"])))
}

report <- function(directory) {
  cells <- lapply(seq_len(nrow(design)), function(i) {
    cell <- readRDS(file.path(directory, paste0("cell-", i, ".rds")))
    stopifnot(identical(cell$condition, design[i, , drop = FALSE]))
    fits <- cell$fits
    id <- cell$condition[c("n", "nu_intercept", "nu_slope")]
    agreement <- phase18_skew_normal_fe_agreement(fits$tmb, fits$julia)
    list(agreement = cbind(id, agreement, check_density(cell)),
         recovery = cbind(id, rbind(recovery(fits$tmb), recovery(fits$julia)), row.names = NULL))
  })
  for (table in c("agreement", "recovery")) {
    out <- do.call(rbind, lapply(cells, "[[", table))
    write.csv(out, file.path(directory, paste0(table, ".csv")), row.names = FALSE)
  }
  refs <- rbind(reference_fits(-2.5), reference_fits(2.5))
  write.csv(refs, file.path(directory, "comparators.csv"), row.names = FALSE)
}

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2L || !args[2] %in% c(seq_len(nrow(design)), "report")) {
  stop("Supply an output directory and a cell number (1 to 6) or report.")
}
dir.create(args[1], showWarnings = FALSE, recursive = TRUE)
if (args[2] == "report") report(args[1]) else run_cell(as.integer(args[2]), args[1])
