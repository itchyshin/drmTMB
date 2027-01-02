# Ten groups of ten from #1562. Pin the same observed response as #2210.
sd_fixture <- function() {
  g <- factor(rep(seq_len(10L), each = 10L))
  x <- rep(seq(-1, 1, length.out = 10L), 10L)
  y <- withr::with_seed(20261227, {
    .5 * x + rnorm(10L, sd = .1)[g] + rnorm(length(x), sd = exp(.3 * x))
  })
  data.frame(y, x, g)
}

sd_tmb <- function(d) {
  f <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d, REML = FALSE,
              control = drm_control(keep_tmb_object = TRUE))
  list(fit = f, status = convergence_status(f), ll = as.numeric(logLik(f)),
       sd = f$sdpars$mu[["(1 | g)"]], beta = unname(unlist(fixef(f)[c("mu", "sigma")])))
}

sd_constrain <- function(d, free, target) {
  if (length(target) != 1L || !is.finite(target) || target < 0) {
    stop("The group SD must be finite and nonnegative.")
  }
  # No finite log SD represents zero. Remove the term and refit both formulas.
  if (target == 0) {
    z <- drmTMB(bf(y ~ x, sigma ~ x), data = d, REML = FALSE)
    if (!is_converged(z)) stop("Zero-SD ML fit failed.")
    return(list(ll = as.numeric(logLik(z)), sd = 0, beta = unname(unlist(fixef(z)))))
  }
  f <- free$fit
  k <- which(names(f$opt$par) == "log_sd_mu")
  stopifnot(length(k) == 1L, identical(names(f$opt$par)[-k],
                                      rep(c("beta_mu", "beta_sigma"), each = 2L)))
  # Use the actual endpoint solver, including its gradient and convergence checks.
  solver <- drmTMB:::profile_endpoint_evaluator(
    f, k, drmTMB:::profile_endpoint_inner_control(drmTMB:::profile_fit_nlminb_control(f))
  )
  at <- solver$evaluate(log(target), solver$start_free)
  list(ll = -at$nll, sd = target, beta = unname(at$par))
}

# Common normal draws across candidates. Each column is one complete response
# vector, shared verbatim by TMB, direct Julia and the public R bridge.
sd_responses <- function(d, model, B) {
  X <- cbind(1, d$x)
  mu <- drop(X %*% model$beta[1:2])
  sigma <- exp(drop(X %*% model$beta[3:4]))
  withr::with_seed(2095L, {
    replicate(B, mu + model$sd * rnorm(nlevels(d$g))[d$g] + sigma * rnorm(nrow(d)))
  })
}

sd_lr <- function(ll, fixed) {
  lr <- 2 * (ll - fixed)
  if (!is.finite(lr)) stop("Both log likelihoods must be finite.")
  if (lr < -1e-7) stop("Constrained fit improves on unrestricted ML.")
  if (lr <= 1e-7) 0 else lr
}

sd_tail <- function(observed, draws, alpha = .05) {
  if (!length(draws)) stop("At least one bootstrap draw is required.")
  stopifnot(is.finite(observed), observed >= 0, !any(draws < 0, na.rm = TRUE))
  ok <- is.finite(draws)
  failed <- sum(!ok)
  hits <- sum(draws[ok] >= observed)
  lower <- (1 + hits) / (1 + length(draws))
  upper <- (1 + hits + failed) / (1 + length(draws))
  keep <- if (lower > alpha) TRUE else if (upper <= alpha) FALSE else NA
  data.frame(hits, failed, lower, upper, keep)
}

# Number accepted runs on the ordered candidate grid. A rejected or
# unresolved test breaks a run, even if the next point is accepted.
sd_runs <- function(keep) {
  inside <- keep %in% TRUE
  group <- cumsum(inside & !c(FALSE, head(inside, -1L)))
  group[!inside] <- NA_integer_
  group
}

# Reconcile by candidate AND draw before reducing anything to an interval.
# The bridge exposes no positive-SD constrained solve. Check it at zero
# and compare every unrestricted fit, keeping its two status signals apart.
sd_compare <- function(rows, grid, B) {
  key <- c("target", "draw")
  expected <- expand.grid(draw = 0:B, target = grid)
  get_rows <- function(engine) {
    x <- rows[rows$engine == engine, ]
    i <- order(x$target, x$draw)
    x <- x[i, ]
    if (anyDuplicated(x[key]) || !identical(x$target, expected$target) ||
        !identical(x$draw, expected$draw)) {
      stop("Missing, duplicate or unexpected refit key for ", engine)
    }
    x
  }
  r <- get_rows("TMB")
  j <- get_rows("Julia")
  b <- get_rows("bridge")
  beta <- c("mu0", "mu1", "sigma0", "sigma1")
  beta_delta <- apply(abs(as.matrix(r[beta]) - as.matrix(j[beta])), 1L, max)
  point <- c("converged", "boundary")
  boundary <- r$status %in% "boundary" & j$status %in% "boundary"
  zero <- boundary & is.finite(r$score) & r$score <= 0 &
    is.finite(r$zero_ll) & abs(2 * (r$zero_ll - r$ll)) < 1e-7 &
    abs(2 * (r$zero_ll - j$ll)) < 1e-7
  numeric_match <- function(x, y) is.finite(x) & is.finite(y) & abs(x - y) <= 1e-6
  match_lr <- numeric_match(r$ll, j$ll) & numeric_match(r$fixed, j$fixed) &
    numeric_match(r$lr, j$lr)
  # A boundary ML point can enter the LR statistic without a Wald SE.
  # Neither an unmatched fit nor a failed solve counts as a non-exceedance.
  valid_sd <- is.finite(r$sd) & is.finite(j$sd) & r$sd >= 0 & j$sd >= 0 &
    ifelse(boundary, zero, r$sd > 0 & j$sd > 0 & numeric_match(r$sd, j$sd))
  usable <- match_lr & valid_sd & is.finite(beta_delta) & beta_delta <= 1e-6 &
    r$status %in% point & j$status %in% point & r$status == j$status
  bridge_match <- numeric_match(b$ll, j$ll) & numeric_match(b$sd, j$sd) &
    (b$target != 0 | numeric_match(b$fixed, j$fixed))
  data.frame(r[key], usable, tmb = r$status, julia = j$status, bridge = b$status,
             transport = b$transport, bridge_match,
             status_match = b$status == j$status, transport_match = b$transport == j$status,
             tmb_sd = ifelse(usable, ifelse(zero, 0, r$sd), NA_real_),
             julia_sd = ifelse(usable, ifelse(zero, 0, j$sd), NA_real_),
             beta_delta = unname(beta_delta), ll_delta = r$ll - j$ll, fixed_delta = r$fixed - j$fixed,
             lr_delta = r$lr - j$lr, sd_delta = r$sd - j$sd,
             r_lr = ifelse(usable, r$lr, NA_real_),
             j_lr = ifelse(usable, j$lr, NA_real_))
}

sd_calibrate <- function(pairs, column) {
  grid <- sort(unique(pairs$target))
  out <- do.call(rbind, lapply(grid, function(s) {
    part <- pairs[pairs$target == s, ]
    lr <- part[[column]]
    at <- lr[part$draw == 0L]
    if (!is.finite(at)) stop("Unresolved observed profile at SD ", s)
    data.frame(target = s, lr = at, sd_tail(at, lr[part$draw != 0L]))
  }))
  out$component <- sd_runs(out$keep)
  out
}

# A tiny reported SD alone cannot establish a boundary maximum. For each
# boundary draw verify the likelihood at zero AND the one-sided score for
# v = SD^2. At v=0, dV/dv = 11' within each group, with V=diag(sigma^2).
sd_zero_score <- function(d, beta) {
  X <- cbind(1, d$x)
  w <- exp(-2 * drop(X %*% beta[3:4]))
  score <- rowsum(w * (d$y - drop(X %*% beta[1:2])), d$g)
  (sum(score^2) - sum(w)) / 2
}

# Type 8 on the response scale for the comparison, including the exact
# point mass at zero. Do not interpolate between log(0) and finite log SDs.
sd_percentile <- function(draws) {
  if (!length(draws) || any(!is.finite(draws)) || any(draws < 0)) {
    stop("Percentile interval needs every planned SD draw.")
  }
  stats::quantile(draws, c(.025, .975), type = 8, names = FALSE)
}
