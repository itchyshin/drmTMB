# Paired ML experiment for drmTMB #2095. Only the ten-by-ten design in #1562.
sd_example <- function() {
  withr::local_seed(20261227L, .rng_kind = "Mersenne-Twister", .rng_normal_kind = "Inversion")
  g <- factor(rep(seq_len(10), each = 10))
  x <- rep(seq(-1, 1, length.out = 10), 10)
  y <- .5 * x + rnorm(10, sd = .1)[g] + rnorm(length(g), sd = exp(.3 * x))
  data.frame(y, x, g)
}

sd_fit <- function(dat, engine = "tmb", zero = FALSE) {
  form <- if (zero) bf(y ~ x, sigma ~ x) else bf(y ~ x + (1 | g), sigma ~ x)
  drmTMB(form, family = gaussian(), data = dat, engine = engine, REML = FALSE)
}

sd_constrain <- function(fit, dat, target) {
  if (length(target) != 1L || !is.numeric(target) || !is.finite(target) || target < 0) {
    stop("Expected one finite, non-negative group SD")
  }
  if (target == 0) {
    zero <- sd_fit(dat, zero = TRUE)
    return(list(loglik = as.numeric(logLik(zero)), par = unname(zero$opt$par),
                status = convergence_status(zero)))
  }
  theta <- fit$opt$par
  if (!identical(names(theta), c("beta_mu", "beta_mu", "beta_sigma", "beta_sigma", "log_sd_mu"))) {
    stop("Expected two mean and two log-scale coefficients and one log_sd_mu")
  }
  # Fix only the log group SD. Re-optimise both mean and both residual SD terms.
  full <- function(b) c(b, log(target))
  gradient <- function(b) fit$obj$gr(full(b))[1:4]
  opt <- optim(unname(theta[1:4]), function(b) fit$obj$fn(full(b)), gradient,
               method = "BFGS", control = list(reltol = 1e-13))
  ok <- opt$convergence == 0L && max(abs(gradient(opt$par))) < 1e-4
  list(loglik = -opt$value, par = opt$par,
       status = if (ok) "converged" else "failed")
}

sd_tail <- function(observed, draws) {
  if (length(observed) != 1L || !is.finite(observed) || observed < 0) {
    stop("Invalid observed likelihood ratio")
  }
  if (!length(draws) || any(draws < 0, na.rm = TRUE)) stop("Invalid LR draws")
  ok <- is.finite(draws)
  failed <- sum(!ok)
  # Worst-case bounds: assign all failed pairs first below, then above the observation.
  exceed <- sum(draws[ok] >= observed)
  lower <- (1 + exceed) / (1 + length(draws))
  upper <- (1 + exceed + failed) / (1 + length(draws))
  data.frame(lower, upper, failed,
             include = if (lower > .05) TRUE else if (upper <= .05) FALSE else NA)
}

sd_estimate <- function(rows) {
  valid <- rows$status %in% c("converged", "boundary")
  if (any(valid & (!is.finite(rows$loglik) | !is.finite(rows$sd) | rows$sd < 0))) {
    stop("Invalid SD or non-finite likelihood in successful refit")
  }
  estimate <- rows$sd
  estimate[!valid] <- NA_real_
  boundary <- rows$status %in% "boundary"
  if (any(boundary)) {
    # A finite log SD can only approach zero. Check the exact reduced model
    # and the one-sided variance score before treating the estimate as zero.
    b <- rows[boundary, ]
    ok <- with(b, sd < 1e-4 & is.finite(zero_score) & zero_score <= 0 &
                 is.finite(zero_loglik) & abs(loglik - zero_loglik) <= 5e-8)
    estimate[boundary] <- ifelse(ok, 0, NA_real_)
  }
  estimate
}

sd_lr <- function(rows, estimate = sd_estimate(rows)) {
  valid <- is.finite(estimate) & rows$fixed_status %in% "converged"
  boundary <- valid & rows$status == "boundary"
  free <- rows$loglik
  if (any(boundary)) free[boundary] <- rows$zero_loglik[boundary]
  lr <- 2 * (free - rows$fixed_loglik)
  if (any(valid & !is.finite(lr))) stop("Non-finite constrained likelihood")
  if (any(valid & lr < -1e-7)) stop("Constrained fit improved the unrestricted likelihood")
  lr[!valid] <- NA_real_
  pmax(lr, 0)
}

sd_join <- function(r, other, suffix) {
  keys <- c("target", "draw")
  for (x in list(r, other)) {
    if (anyDuplicated(x[keys]) || any(!is.finite(x$target)) || any(x$target < 0) ||
        any(!is.finite(x$draw)) || any(x$draw < 0 | x$draw != floor(x$draw))) {
      stop("Invalid refit keys")
    }
  }
  both <- merge(r, other, by = keys, suffixes = c("", suffix))
  if (!nrow(r) || nrow(both) != nrow(r) || nrow(both) != nrow(other)) {
    stop("Unpaired refit keys")
  }
  both
}

sd_compare <- function(r, julia, bridge = NULL) {
  r$estimate <- sd_estimate(r)
  julia$estimate <- sd_estimate(julia)
  r$lr <- sd_lr(r, r$estimate)
  julia$lr <- sd_lr(julia, julia$estimate)
  both <- sd_join(r, julia, "_jl")
  both$status_match <- with(both, status == status_jl & fixed_status == fixed_status_jl)
  # Compare the free fit even when the constrained refit failed (and vice versa).
  free <- with(both, status %in% c("converged", "boundary") &
                 status_jl %in% c("converged", "boundary"))
  fixed <- with(both, fixed_status == "converged" & fixed_status_jl == "converged")
  check <- function(mask, gap, limit, label) {
    bad <- which(mask & (!is.finite(gap) | abs(gap) > limit))
    if (length(bad)) {
      i <- bad[1]
      stop(label, " discrepancy at SD ", both$target[i], ", draw ", both$draw[i])
    }
  }
  check(free, both$loglik - both$loglik_jl, 1e-6, "Free log likelihood")
  check(fixed, both$fixed_loglik - both$fixed_loglik_jl, 1e-6, "Fixed log likelihood")
  check(is.finite(both$lr) & is.finite(both$lr_jl),
        (both$lr - both$lr_jl) / 2, 1e-6, "Profile log likelihood")
  # At a boundary, finite log SDs can approach zero at different rates.
  tol <- ifelse(both$status == "boundary", 1e-4, 1e-6)
  check(free, both$sd - both$sd_jl, tol, "Group SD")

  if (!is.null(bridge)) {
    both <- sd_join(both, bridge, "_bridge")
    # Even if the public status differs, compare values from a completed
    # Julia fit. The sensitivity analysis still withholds mismatched draws.
    ok <- both$status_bridge %in% c("converged", "boundary")
    if ("wire" %in% names(both)) ok <- ok | both$wire %in% c("converged", "boundary")
    zero <- both$target == 0
    check(free & ok, both$loglik - both$loglik_bridge, 1e-6, "R bridge log likelihood")
    if (any(ok & (!is.finite(both$sd_bridge) | both$sd_bridge < 0))) stop("Invalid bridge SD")
    check(free & ok, both$sd - both$sd_bridge, tol, "R bridge SD")
    check(zero & fixed & both$fixed_status_bridge == "converged",
          both$fixed_loglik - both$fixed_loglik_bridge, 1e-6, "R bridge zero log likelihood")
    both$status_match <- with(both, status_match & status == status_bridge &
                                (!zero | fixed_status == fixed_status_bridge))
  }
  both$status_match <- both$status_match %in% TRUE
  unresolved <- !is.finite(both$lr) | !is.finite(both$lr_jl) | !both$status_match
  both$lr[unresolved] <- both$lr_jl[unresolved] <- NA_real_
  both
}

sd_invert <- function(rows) {
  grid <- sort(unique(rows$target))
  draws <- 0:max(rows$draw)
  do.call(rbind, lapply(grid, function(target) {
    one <- rows[rows$target == target, ]
    if (!identical(sort(as.integer(one$draw)), draws)) stop("Missing or repeated draw")
    data.frame(target, sd_tail(one$lr[one$draw == 0], one$lr[one$draw > 0]))
  }))
}

# Each response occupies one row. Reuse the same normal draws across targets.
sd_responses <- function(dat, fit, grid, B) {
  withr::local_seed(20261228L, .rng_kind = "Mersenne-Twister", .rng_normal_kind = "Inversion")
  z <- matrix(rnorm((nlevels(dat$g) + nrow(dat)) * B), ncol = B)
  u <- z[as.integer(dat$g), , drop = FALSE]
  e <- z[nlevels(dat$g) + seq_len(nrow(dat)), , drop = FALSE]
  X <- cbind(1, dat$x)
  estimate <- unname(fit$sdpars$mu["(1 | g)"])
  do.call(rbind, lapply(grid, function(target) {
    # At the MLE use unrestricted draws for the percentile interval too.
    if (target == estimate) {
      b <- fit$opt$par[1:4]
    } else {
      fixed <- sd_constrain(fit, dat, target)
      if (fixed$status != "converged") stop("No constrained optimum for simulation")
      b <- fixed$par
    }
    mu <- as.numeric(X %*% b[1:2])
    sigma <- exp(as.numeric(X %*% b[3:4]))
    cbind(target, 0:B, rbind(dat$y, t(mu + target * u + sigma * e)))
  }))
}

sd_refit <- function(dat, target, engine = "tmb") {
  fit <- sd_fit(dat, engine)
  status <- convergence_status(fit)
  zero_loglik <- zero_score <- NA_real_
  if (engine == "tmb") {
    fixed <- sd_constrain(fit, dat, target)
    if (status == "boundary") {
      zero <- if (target == 0) fixed else sd_constrain(fit, dat, 0)
      if (zero$status == "converged") {
        zero_loglik <- zero$loglik
        X <- cbind(1, dat$x)
        w <- exp(-2 * drop(X %*% zero$par[3:4]))
        e <- dat$y - drop(X %*% zero$par[1:2])
        zero_score <- (sum(rowsum(w * e, dat$g)^2) - sum(w)) / 2
      }
    }
  } else if (target == 0) {
    zero <- sd_fit(dat, engine, zero = TRUE)
    fixed <- list(loglik = as.numeric(logLik(zero)), status = convergence_status(zero))
  } else {
    # The public bridge has no fixed-positive-SD refit. Never impute that result.
    fixed <- list(loglik = NA_real_, status = "unavailable")
  }
  row <- data.frame(loglik = as.numeric(logLik(fit)), sd = unname(fit$sdpars$mu),
                    status, fixed_loglik = fixed$loglik, fixed_status = fixed$status)
  if (engine == "julia") {
    row$wire <- as.character(fit$bridge[["convergence_status"]])
  } else {
    row$zero_loglik <- zero_loglik
    row$zero_score <- zero_score
  }
  row
}

sd_percentile <- function(pairs, target) {
  boot <- pairs[pairs$target == target & pairs$draw > 0, ]
  if (!nrow(boot)) stop("No unrestricted bootstrap draws")
  # Never take quantiles of only the successful subset.
  if (anyNA(boot$estimate) || anyNA(boot$estimate_jl)) return(c(NA_real_, NA_real_))
  bounds <- function(x) as.numeric(quantile(x, c(.025, .975), type = 7))
  r <- bounds(boot$estimate)
  j <- bounds(boot$estimate_jl)
  if (max(abs(r - j)) > 1e-6) stop("Percentile interval discrepancy")
  r
}

# Cancel the leading O(h^2) error of the central difference of the TMB score.
# Keep the package's own Wald interval alongside this numerical diagnostic.
sd_wald_check <- function(fit, h = .001) {
  H <- function(step) {
    optimHess(fit$opt$par, fit$obj$fn, fit$obj$gr,
              control = list(ndeps = rep(step, length(fit$opt$par))))
  }
  coarse <- H(h)
  fine <- H(h / 2)
  se <- function(info) sqrt(chol2inv(chol(info))[5, 5])
  c(coarse = se(coarse), refined = se((4 * fine - coarse) / 3))
}
