# Make the response bank once. Both engines read exactly the same rows.
library(drmTMB)

design <- function(groups) {
  data.frame(g = factor(rep(seq_len(groups), each = 10L)),
             x = rep(seq(-1, 1, length.out = 10L), groups))
}

# Return fitted nuisance coefficients in the original units for simulation.
pilot_fit <- function(d, target, engine = "tmb", observed = FALSE) {
  u <- sd(d$y)
  stopifnot(is.finite(u), u > 0)
  d$y <- d$y / u
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d, engine = engine)
  jac <- nrow(d) * log(u)
  ans <- list(ll = as.numeric(logLik(fit)) - jac, sd = fit$sdpars$mu[[1]] * u,
              ok = is_converged(fit), fixed_ll = NA_real_, fixed_ok = NA,
              se = NA_real_)
  if (engine == "julia") return(ans)
  b <- fit$opt$par
  stopifnot(identical(names(b), c("beta_mu", "beta_mu", "beta_sigma",
                                 "beta_sigma", "log_sd_mu")))
  if (observed) {
    v <- fit$sdr$cov.fixed[5L, 5L]
    if (isTRUE(fit$sdr$pdHess) && isTRUE(v > 0)) ans$se <- sqrt(v)
  }
  if (target < 0) return(ans)
  if (target == 0) {
    null <- drmTMB(bf(y ~ x, sigma ~ x), data = d)
    ans$fixed_ok <- is_converged(null)
    ans$fixed_ll <- as.numeric(logLik(null)) - jac
    nuisance <- null$opt$par
  } else {
    # Keep the log group SD fixed while reoptimising both linear predictors.
    theta <- function(z) c(z, log(target / u))
    value <- function(z) as.numeric(fit$obj$fn(theta(z)))
    score <- function(z) fit$obj$gr(theta(z))[1:4]
    opt <- nlminb(b[1:4], value, score, control = list(rel.tol = 1e-13))
    if (opt$convergence != 0 || max(abs(score(opt$par))) >= 1e-4) {
      opt <- optim(opt$par, value, score, method = "BFGS", control = list(reltol = 1e-14))
    }
    nuisance <- opt$par
    if (max(abs(score(nuisance))) >= 1e-4) {
      H <- optimHess(nuisance, value, score)
      trial <- nuisance - solve(H, score(nuisance))
      if (value(trial) <= value(nuisance)) nuisance <- trial
    }
    ans$fixed_ll <- -value(nuisance) - jac
    ans$fixed_ok <- opt$convergence == 0 && max(abs(score(nuisance))) < 1e-4
  }
  if (observed) {
    restore <- function(z) unname(c(z[1:2] * u, z[3] + log(u), z[4]))
    ans$free <- restore(b)
    ans$fixed <- restore(nuisance)
  }
  ans
}

# This small pilot audits stopping decisions. It is not a coverage study.
prepare <- function(out, B = 39L, reps = 2L) {
  cases <- expand.grid(groups = c(10L, 30L), truth = c(0, .1, .5), rep = seq_len(reps))
  blocks <- list()
  for (i in seq_len(nrow(cases))) {
    d <- design(cases$groups[i])
    truth <- cases$truth[i]
    set.seed(692900L + i)
    draw <- function(b, s) {
      b[1] + b[2] * d$x + s * rnorm(nlevels(d$g))[d$g] +
        exp(b[3] + b[4] * d$x) * rnorm(nrow(d))
    }
    d$y <- draw(c(0, .5, 0, .3), truth)
    z <- pilot_fit(d, 0, observed = TRUE)
    # One-sided derivative with respect to group variance, evaluated at zero.
    w <- exp(-2 * (z$fixed[3] + z$fixed[4] * d$x))
    r <- d$y - z$fixed[1] - z$fixed[2] * d$x
    boundary <- sum(rowsum(w * r, d$g)^2) <= sum(w) && abs(z$ll - z$fixed_ll) < 1e-7
    stopifnot(z$fixed_ok, z$ok || boundary)
    estimate <- if (boundary) 0 else z$sd
    for (s in unique(c(0, truth, .1, estimate, -1))) {
      if (s < 0) {
        y <- replicate(B, draw(if (boundary) z$fixed else z$free, estimate))
        index <- seq_len(B)
      } else {
        fit <- if (s == 0) z else pilot_fit(d, s, observed = TRUE)
        stopifnot(fit$fixed_ok, fit$fixed_ll <= z$ll + 1e-7)
        if (s == estimate) stopifnot(abs(z$ll - fit$fixed_ll) < 1e-7)
        y <- matrix(d$y, ncol = 1L)
        if (s %in% c(0, truth)) y <- cbind(y, replicate(B, draw(fit$fixed, s)))
        index <- seq_len(ncol(y)) - 1L
      }
      responses <- cbind(t(y), matrix(0, ncol(y), 300L - nrow(y)))
      colnames(responses) <- paste0("y", seq_len(300))
      blocks[[length(blocks) + 1L]] <- data.frame(
        cases[i, , drop = FALSE][rep(1, length(index)), ], draw = index,
        target = s, optimum = index == 0L & s == estimate, responses, row.names = NULL
      )
    }
  }
  dat <- do.call(rbind, blocks)
  dat$id <- seq_len(nrow(dat))
  write.csv(dat[c("id", "groups", "target", paste0("y", 1:300))],
            file.path(out, "input.csv"), row.names = FALSE, quote = FALSE)
  write.csv(dat[c("id", "groups", "truth", "rep", "target", "draw", "optimum")],
            file.path(out, "index.csv"), row.names = FALSE)
}

refit <- function(out, engine) {
  dat <- read.csv(file.path(out, "input.csv"))
  idx <- read.csv(file.path(out, "index.csv"))
  stopifnot(identical(dat$id, idx$id))
  rows <- lapply(seq_len(nrow(dat)), function(i) {
    d <- design(dat$groups[i])
    d$y <- as.numeric(dat[i, 3 + seq_len(nrow(d))])
    start <- proc.time()[["elapsed"]]
    result <- tryCatch(pilot_fit(d, dat$target[i], engine, idx$draw[i] == 0),
      error = function(e) {
        message("Refit ", i, " failed: ", conditionMessage(e))
        list(ll = NA_real_, sd = NA_real_, ok = FALSE, fixed_ll = NA_real_,
             fixed_ok = FALSE, se = NA_real_)
      })
    data.frame(id = i, ll = result$ll, sd = result$sd, ok = as.integer(result$ok),
               fixed_ll = result$fixed_ll, fixed_ok = as.integer(result$fixed_ok),
               se = result$se, elapsed = proc.time()[["elapsed"]] - start)
  })
  write.csv(do.call(rbind, rows), file.path(out, paste0(engine, ".csv")), row.names = FALSE)
}

# Run on demand, without reading the exhaustive results or using Julia.
# Emit one calibration decision per point and a shared percentile count
# per dataset. The input bank fixes the order before any early exit.
early <- function(out) {
  source("R/sd-calibration.R")
  dat <- read.csv(file.path(out, "input.csv"))
  idx <- read.csv(file.path(out, "index.csv"))
  stopifnot(identical(dat$id, idx$id), identical(dat$target, idx$target),
            identical(dat$groups, idx$groups))
  read_draw <- function(i) {
    d <- design(dat$groups[i])
    d$y <- as.numeric(dat[i, 3 + seq_len(nrow(d))])
    fit <- tryCatch(pilot_fit(d, dat$target[i]), error = function(e) {
      message("Refit ", i, " failed: ", conditionMessage(e))
      NULL
    })
    if (is.null(fit)) return(NA_real_)
    if (fit$sd <= 1e-4 * sd(d$y)) {
      zero <- drm_sd_zero_fit(d$y)
      if (is.null(zero) || zero$score > 0 || abs(zero$ll - fit$ll) > 1e-7) return(NA_real_)
      fit$sd <- 0
    } else if (!fit$ok) return(NA_real_)
    if (dat$target[i] < 0) return(fit$sd)
    if (!fit$fixed_ok) return(NA_real_)
    drm_sd_lr(fit$ll, fit$fixed_ll)
  }
  rows <- list()
  for (ids in split(idx$id, interaction(idx$groups, idx$truth, idx$rep))) {
    targets <- unique(c(0, idx$truth[ids[1]]))
    boot <- ids[idx$target[ids] < 0]
    B <- length(boot)
    stopifnot(identical(idx$draw[boot], seq_len(B)))
    pct <- drm_sd_percentile(targets, B, function(i) read_draw(boot[i]))
    for (s in targets) {
      block <- ids[idx$target[ids] == s]
      stopifnot(identical(idx$draw[block], 0:B))
      a <- drm_sd_calibrate(read_draw(block[1]), B, function(i) read_draw(block[i + 1L]))
      rows[[length(rows) + 1L]] <- data.frame(
        idx[block[1], c("groups", "truth", "rep", "target")],
        calibrated = a$include, used = a$used, percentile = pct$include[targets == s],
        percentile_used = pct$used
      )
    }
  }
  write.csv(do.call(rbind, rows), file.path(out, "early.csv"), row.names = FALSE)
}

args <- commandArgs(TRUE)
stopifnot(length(args) == 2L, dir.exists(args[2L]))
switch(match.arg(args[1], c("prepare", "early", "tmb", "julia")),
       prepare = prepare(args[2]), early = early(args[2]),
       tmb = refit(args[2], "tmb"), julia = refit(args[2], "julia"))
