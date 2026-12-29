# Shared design from #1562. All refits use ML and the same complete rows.
sd_design <- function(groups) {
  data.frame(x = rep(seq(-1, 1, length.out = 10), groups),
             g = factor(rep(seq_len(groups), each = 10L)))
}

sd_data <- function(groups, truth, seed) {
  set.seed(seed)
  d <- sd_design(groups)
  d$y <- .5 * d$x + rnorm(groups, sd = truth)[d$g] + rnorm(nrow(d), sd = exp(.3 * d$x))
  d
}

# The same unit change is applied to the response and candidate SD.
# Restore the density Jacobian before comparing absolute log likelihoods.
sd_free <- function(d, engine = "tmb") {
  unit <- sd(d$y)
  d$y <- d$y / unit
  m <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d, engine = engine)
  stopifnot(!m$REML, nobs(m) == nrow(d))
  list(fit = m, data = d, unit = unit, adjust = nrow(d) * log(unit),
       loglik = as.numeric(logLik(m)) - nrow(d) * log(unit),
       estimate = unname(m$sdpars$mu[[1]]) * unit,
       converged = isTRUE(is_converged(m)))
}

sd_fixed <- function(free, target) {
  d <- free$data
  if (target == 0) {
    m <- drmTMB(bf(y ~ x, sigma ~ x), data = d)
    ll <- as.numeric(logLik(m))
    beta <- m$opt$par
    ok <- is_converged(m)
  } else {
    m <- free$fit
    start <- m$opt$par
    k <- which(names(start) == "log_sd_mu")
    stopifnot(identical(k, 5L), length(start) == 5L)
    expand <- function(b) c(b, log(target / free$unit))
    fn <- function(b) as.numeric(m$obj$fn(expand(b)))
    gr <- function(b) m$obj$gr(expand(b))[-k]
    restricted <- nlminb(start[-k], fn, gr, control = list(rel.tol = 1e-13))
    if (restricted$convergence != 0 || max(abs(gr(restricted$par))) >= 1e-4) {
      restricted <- optim(restricted$par, fn, gr, method = "BFGS",
                          control = list(reltol = 1e-14))
    }
    beta <- restricted$par
    # A relative objective-change stop can precede score convergence on the
    # 300-row designs. Take one Newton step only on a positive-definite
    # nuisance Hessian, and keep it only if both checks improve.
    score <- gr(beta)
    if (restricted$convergence == 0 && max(abs(score)) >= 1e-4) {
      factor <- tryCatch(chol(optimHess(beta, fn, gr)), error = function(e) NULL)
      if (!is.null(factor)) {
        step <- backsolve(factor, forwardsolve(t(factor), score))
        trial <- beta - step
        if (isTRUE(fn(trial) <= fn(beta) && max(abs(gr(trial))) < max(abs(score)))) {
          beta <- trial
        }
      }
    }
    ll <- -fn(beta)
    ok <- restricted$convergence == 0 && max(abs(gr(beta))) < 1e-4
  }
  list(loglik = ll - free$adjust, beta = beta, accepted = isTRUE(ok))
}

# At variance zero the profiled log likelihood has one-sided derivative
# .5 * sum_g [(sum_i w_i r_i)^2 - sum_i w_i]. Use this only to identify
# a boundary optimum when the independently fitted objectives agree.
sd_at_zero <- function(free, zero) {
  d <- free$data
  b <- zero$beta
  w <- exp(-2 * (b[3] + b[4] * d$x))
  r <- d$y - b[1] - b[2] * d$x
  score <- sum(rowsum(w * r, d$g)^2) - sum(w)
  zero$accepted && score <= 0 && abs(free$loglik - zero$loglik) < 1e-7
}

sd_draws <- function(free, beta, target, B) {
  d <- free$data
  mu <- beta[1] + beta[2] * d$x
  sigma <- exp(beta[3] + beta[4] * d$x)
  t(replicate(B, free$unit * (mu + sigma * rnorm(nrow(d))) +
                target * rnorm(nlevels(d$g))[d$g]))
}

sd_cases <- function(groups, truth, seed, B) {
  d <- sd_data(groups, truth, seed)
  free <- sd_free(d)
  zero <- sd_fixed(free, 0)
  boundary <- sd_at_zero(free, zero)
  stopifnot(boundary || free$converged)
  estimate <- if (boundary) 0 else free$estimate
  grid <- sort(unique(c(0, .1, .2, .35, .5, .75, 1.1, estimate)))
  block <- function(target) {
    if (target < 0) {
      b <- if (boundary) zero$beta else free$fit$opt$par[1:4]
      draws <- sd_draws(free, b, estimate, B)
    } else {
      fixed <- if (target == 0) zero else sd_fixed(free, target)
      stopifnot(fixed$accepted, fixed$loglik <= free$loglik + 1e-7)
      if (target == estimate) stopifnot(abs(fixed$loglik - free$loglik) < 1e-7)
      draws <- rbind(d$y, sd_draws(free, fixed$beta, target, B))
    }
    padded <- cbind(draws, matrix(0, nrow(draws), 300L - ncol(draws)))
    colnames(padded) <- paste0("y", 1:300)
    data.frame(groups, sd = target, truth, seed, draw = if (target < 0) seq_len(B) else 0:B,
               padded, row.names = NULL)
  }
  do.call(rbind, lapply(c(grid, -1), block))
}

sd_refit <- function(row, engine) {
  d <- sd_design(row$groups)
  d$y <- as.numeric(row[paste0("y", seq_len(nrow(d)))])
  failed <- function(e) {
    warning("Refit ", row$id, " (", engine, ") failed. ", conditionMessage(e))
    NULL
  }
  free <- tryCatch(sd_free(d, engine), error = failed)
  out <- data.frame(id = row$id, loglik = NA_real_, estimate = NA_real_, converged = FALSE)
  if (!is.null(free)) {
    out$loglik <- free$loglik
    out$estimate <- free$estimate
    out$converged <- free$converged
  }
  if (engine == "julia") return(out)
  out$se_log <- out$constrained <- NA_real_
  out$accepted <- out$boundary <- FALSE
  if (is.null(free)) return(out)
  V <- free$fit$sdr$cov.fixed
  if ("log_sd_mu" %in% rownames(V) && "log_sd_mu" %in% colnames(V)) {
    var_log <- V["log_sd_mu", "log_sd_mu"]
    if (is.finite(var_log) && var_log > 0) out$se_log <- sqrt(var_log)
  }
  fixed <- if (row$sd >= 0) tryCatch(sd_fixed(free, row$sd), error = failed)
  if (!is.null(fixed)) {
    out$constrained <- fixed$loglik
    out$accepted <- fixed$accepted
  }
  if (!free$converged || isTRUE(free$estimate < .001 * free$unit)) {
    zero <- if (row$sd == 0) fixed else tryCatch(sd_fixed(free, 0), error = failed)
    if (!is.null(zero)) out$boundary <- isTRUE(sd_at_zero(free, zero))
  }
  out
}
