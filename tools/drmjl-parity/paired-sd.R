# #2095. From the drmTMB root, with this revision installed alongside JuliaCall:
# DRMTMB_JULIA_TESTS=true DRMODELS_JL_PATH=/path/to/DRModels.jl \
#   Rscript tools/drmjl-parity/paired-sd.R /path/to/results
# The reference below uses DRModels.jl 05c6645776d318d7c86ab35b9517b23bce32d121.
# The public bridge supports the unrestricted and zero models. Positive
# constrained points use the direct Julia solver, never a bridge surrogate.
library(drmTMB)
fixture <- "tests/testthat/fixtures/drmjl-parity/paired-sd"
source(file.path(fixture, "refits.R"))

sd_direct <- function(d, target) {
  JuliaCall::julia_call("PairedSD.profile", d$y, d$x, as.integer(d$g), target)
}

sd_bridge <- function(d, target) {
  f <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d, engine = "julia", REML = FALSE)
  zero <- NA_real_
  if (target == 0) {
    z <- drmTMB(bf(y ~ x, sigma ~ x), data = d, engine = "julia", REML = FALSE)
    if (!is_converged(z)) stop("Bridge zero-SD ML fit failed.")
    zero <- as.numeric(logLik(z))
  }
  # Keep the public status in every row. The stored numeric likelihood is
  # diagnostic on bridge refusals and never used to calibrate a test.
  ll <- as.numeric(f$logLik)
  stopifnot(inherits(f, "drmTMB_julia"), identical(f$bridge$estim_method, "ML"),
            isTRUE(ll == f$bridge$ml_loglik))
  list(ll = ll, sd = f$sdpars$mu[["g"]],
       status = convergence_status(f), transport = f$bridge$convergence_status,
       optimizer_code = f$opt$convergence, fixed = zero)
}

sd_native <- function(d, target) {
  f <- sd_tmb(d)
  fixed <- sd_constrain(d, f, target)
  zero_ll <- score <- NA_real_
  if (f$status == "boundary") {
    z <- if (target == 0) fixed else sd_constrain(d, f, 0)
    zero_ll <- z$ll
    score <- sd_zero_score(d, z$beta)
  }
  list(ll = f$ll, sd = f$sd, status = f$status, fixed = fixed$ll, beta = fixed$beta,
       zero_ll = zero_ll, score = score)
}

# A failed fit keeps its row and error. Never pair two independently filtered
# vectors by position or remove a failed pair from the bootstrap denominator.
sd_row <- function(fun, d, target, draw) {
  start <- proc.time()[["elapsed"]]
  out <- tryCatch({
    ans <- fun(d, target)
    beta <- if (is.null(ans$beta)) rep(NA_real_, 4) else as.numeric(ans$beta)
    transport <- if (is.null(ans$transport)) NA_character_ else ans$transport
    code <- if (is.null(ans$optimizer_code)) NA_integer_ else ans$optimizer_code
    zero_ll <- if (is.null(ans$zero_ll)) NA_real_ else ans$zero_ll
    score <- if (is.null(ans$score)) NA_real_ else ans$score
    lr <- if (is.na(ans$fixed)) NA_real_ else
      tryCatch(sd_lr(ans$ll, ans$fixed), error = function(e) conditionMessage(e))
    error <- if (is.character(lr)) lr else ""
    if (nzchar(error)) lr <- NA_real_
    data.frame(status = ans$status, transport, code, ll = ans$ll, sd = ans$sd, fixed = ans$fixed,
               mu0 = beta[1], mu1 = beta[2], sigma0 = beta[3], sigma1 = beta[4],
               zero_ll, score, lr, error)
  }, error = function(e) {
    data.frame(status = "failed", transport = NA_character_, code = NA_integer_,
               ll = NA_real_, sd = NA_real_, fixed = NA_real_,
               mu0 = NA_real_, mu1 = NA_real_, sigma0 = NA_real_, sigma1 = NA_real_,
               zero_ll = NA_real_, score = NA_real_, lr = NA_real_, error = conditionMessage(e))
  })
  data.frame(target, draw, out, seconds = proc.time()[["elapsed"]] - start)
}

sd_batch <- function(d, grid, responses) {
  engines <- list(TMB = sd_native, Julia = sd_direct, bridge = sd_bridge)
  rows <- vector("list", length(grid))
  for (i in seq_along(grid)) {
    Y <- cbind(d$y, responses[[i]])
    rows[[i]] <- do.call(rbind, lapply(seq_len(ncol(Y)), function(j) {
      nd <- d
      nd$y <- Y[, j]
      do.call(rbind, lapply(names(engines), function(engine) {
        data.frame(engine, sd_row(engines[[engine]], nd, grid[i], j - 1L))
      }))
    }))
  }
  do.call(rbind, rows)
}

sd_report <- function(rows, grid, B, free, out) {
  save_table <- function(x, file) write.csv(x, file.path(out, file), row.names = FALSE)
  save_table(rows, "refits.csv")
  pairs <- sd_compare(rows, grid, B)
  save_table(pairs, "pairs.csv")
  print(with(rows, table(engine, status)))
  print(with(pairs, table(julia, bridge)))
  print(aggregate(seconds ~ engine, rows[rows$draw > 0, ], median))
  print(vapply(pairs[c("ll_delta", "fixed_delta", "lr_delta", "sd_delta", "beta_delta")],
               function(x) max(abs(x)), numeric(1)))
  r <- sd_calibrate(pairs, "r_lr")
  j <- sd_calibrate(pairs, "j_lr")
  save_table(r, "calibrated-tmb.csv")
  save_table(j, "calibrated-julia.csv")
  print(r)
  # The bridge status comparison is separate from the TMB/direct Julia
  # calibration. Retain disagreements in pairs.csv even when likelihoods agree.
  mismatch <- !pairs$status_match
  if (any(mismatch)) {
    message(sum(mismatch), " public bridge statuses differ from direct Julia. See pairs.csv.")
  }
  stopifnot(all(pairs$usable), all(pairs$bridge_match), all(pairs$transport_match),
            all(!mismatch | (pairs$julia == "boundary" & pairs$bridge == "not_converged")),
            identical(r$hits, j$hits), identical(r$keep, j$keep),
            r$lr[r$target == free$sd] == 0, j$lr[j$target == free$sd] == 0)
  # The unrestricted simulation uses the same response matrix as the test
  # at the MLE. Percentiles include scored, verified exact zeros.
  boot <- pairs[pairs$target == free$sd & pairs$draw > 0L, ]
  pct <- sd_percentile(boot$tmb_sd)
  julia_pct <- JuliaCall::julia_call("PairedSD.percentile", boot$julia_sd)
  stopifnot(length(julia_pct) == 2L, max(abs(pct - julia_pct)) <= 1e-6)

  target <- "sd:mu:(1 | g)"
  wald <- confint(free$fit, parm = target, method = "wald")
  prof <- confint(free$fit, parm = target, method = "profile")
  cutoff <- qchisq(.95, df = 1)
  stopifnot(all((j$lr <= cutoff) == (grid >= prof$lower & grid <= prof$upper)))
  results <- data.frame(
    method = c("Wald", "profile", "percentile TMB", "percentile Julia"),
    lower = c(wald$lower, prof$lower, pct[1], julia_pct[1]),
    upper = c(wald$upper, prof$upper, pct[2], julia_pct[2]),
    status = c(wald$conf.status, prof$conf.status, "paired", "paired")
  )
  stopifnot(nrow(wald) == 1L, nrow(prof) == 1L, prof$profile.boundary,
            prof$lower == 0, identical(wald$conf.status, "wald_at_boundary"))
  print(results)
  save_table(results, "intervals.csv")
  # Refresh the small offline test reference in the output directory only.
  ref <- subset(rows, engine == "Julia" & draw <= 1L,
                select = c(target, draw, status, ll, sd, fixed, mu0, mu1, sigma0, sigma1))
  save_table(ref, "julia.csv")
}

run_paired_sd <- function(out) {
  if (!dir.exists(out)) dir.create(out, recursive = TRUE)
  d <- sd_fixture()
  cold_tmb <- system.time(free <- sd_tmb(d))
  cold_bridge <- system.time(bridge <- sd_bridge(d, 0))
  JuliaCall::julia_source("tools/drmjl-parity/paired-sd.jl")
  cold_julia <- system.time(direct <- sd_direct(d, .1))
  timing <- data.frame(TMB = cold_tmb[["elapsed"]], bridge_with_startup = cold_bridge[["elapsed"]],
                       direct_after_startup = cold_julia[["elapsed"]])
  print(timing)
  write.csv(timing, file.path(out, "startup.csv"), row.names = FALSE)
  stopifnot(free$status == "converged", direct$status == free$status,
            bridge$status == free$status, abs(free$ll - bridge$ll) <= 1e-6,
            abs(free$ll - direct$ll) <= 1e-6, free$sd > 0, free$sd < .1)

  B <- 39L
  grid <- c(0, free$sd, .1, .3, .5, .7)
  responses <- lapply(grid, function(s) {
    null <- if (s == free$sd) free else sd_constrain(d, free, s)
    sd_responses(d, null, B)
  })
  rows <- sd_batch(d, grid, responses)
  sd_report(rows, grid, B, free, out)
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 1L) stop("Supply one output directory for the paired results.")
  run_paired_sd(args[[1L]])
}
