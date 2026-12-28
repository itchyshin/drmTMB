# Experimental Gaussian ML profile for #2095. Both engines retain the fixed
# designs (or their recipe) and one ordinary group SD. Reconstruct the marginal
# likelihood independently of the engine's log-SD floor and conditional modes.
drm_group_sd_design <- function(object) {
  julia <- inherits(object, "drmTMB_julia")
  if (!(julia || inherits(object, "drmTMB")) ||
      !identical(object$model$model_type, "gaussian") ||
      !identical(object$estimator, "ML") || isTRUE(object$REML) ||
      !is.null(object$penalty) || !is.null(object$priors) ||
      isTRUE(object$fit_failed) || isTRUE(object$model$has_known_v) ||
      !isTRUE(all(object$model$weights == 1))) {
    stop("Use an unweighted Gaussian ML fit without priors, penalties or known variances.")
  }
  ri <- drm_julia_conditional_gaussian_ri_spec(object$formula, "gaussian")
  entries <- object$formula$entries
  if (is.null(ri) || !identical(ri$dpar, "mu") ||
      !all(vapply(entries, function(e) e$dpar %in% c("mu", "sigma"), logical(1L))) ||
      length(object$sdpars$mu) != 1L || isTRUE(object$model$missing_predictor$enabled)) {
    stop("Fit one ordinary random intercept in mu and fixed effects in sigma.")
  }
  data <- object$data
  if (!is.data.frame(data) || !ri$group %in% names(data) || anyNA(data[[ri$group]])) {
    stop("Refit retaining the training rows and their group labels.")
  }
  group <- data[[ri$group]]
  if (julia) {
    mu <- drm_julia_predict_entry(object, "mu")
    sigma <- drm_julia_predict_entry(object, "sigma")
    y <- data[[mu$response]]
    X <- drm_julia_predict_design(object, mu, data)
    Z <- drm_julia_predict_design(object, sigma, data)
  } else {
    y <- object$model$y
    X <- as.matrix(object$model$X$mu)
    Z <- as.matrix(object$model$X$sigma)
  }
  beta <- object$coefficients$mu
  gamma <- object$coefficients$sigma
  sd <- unname(object$sdpars$mu)
  if (!is.numeric(y) || !is.null(dim(y)) || length(y) != length(group) || any(!is.finite(y)) ||
      nrow(X) != length(y) || nrow(Z) != length(y) ||
      !ncol(X) || !ncol(Z) ||
      !identical(colnames(X), names(beta)) || !identical(colnames(Z), names(gamma)) ||
      any(!is.finite(c(X, Z, beta, gamma, sd))) || sd < 0 ||
      qr(X)$rank != ncol(X) || qr(Z)$rank != ncol(Z) ||
      length(unique(group)) < 2L || !anyDuplicated(group)) {
    stop("Use finite, aligned training rows, replicated groups and full-rank designs.")
  }
  # The first distinct label owns the first group shock, even with unused
  # factor levels or a different factor order in the two engines.
  d <- list(y = y, X = X, Z = Z, group = match(group, unique(group)),
            band = if (!julia) object$control$logsigma_clamp)
  # A bridge can send 'boundary' and converged = FALSE for the same fit.
  # Keep both classifications. Only a verified zero can rescue such a fit.
  status <- convergence_status(object)
  engine_status <- if (julia) object$bridge[["convergence_status"]] else status
  if (is.null(engine_status)) engine_status <- status
  native_degenerate <- !julia && identical(status, "degenerate") &&
    isTRUE(object$opt$convergence == 0)
  if (!engine_status %in% c("converged", "boundary") && !native_degenerate) {
    stop("The source fit did not converge. Inspect its diagnostics before profiling.")
  }
  ll <- as.numeric(object$logLik)
  check <- drm_group_sd_eval(d, gamma, sd^2, beta)
  if (length(ll) != 1L || !is.finite(ll) || !is.finite(check$nll) ||
      abs(check$nll + ll) > 1e-6) {
    stop("The retained design and coefficients do not reproduce the fitted likelihood.")
  }
  list(design = d, gamma = gamma, sd = sd, logLik = ll,
       status = status, engine_status = engine_status)
}

# Each group's covariance is D + v 11'. After whitening by D, only the
# weighted group mean changes, by a factor sqrt(h), h = 1/(1 + v sum(w)).
# Centre first to avoid subtracting two large quadratic forms. QR profiles
# the mean coefficients exactly. The envelope theorem gives the scores in
# log residual SD coefficients and *variance*, including the derivative at 0.
drm_group_sd_eval <- function(d, gamma, variance, beta = NULL) {
  if (!is.finite(variance) || variance < 0) stop("Invalid group variance.")
  eta <- drop(d$Z %*% gamma)
  w <- exp(-2 * eta)
  g <- d$group
  by_group <- function(x) rowsum(x, g, reorder = FALSE)
  W <- drop(by_group(w))
  h <- 1 / (1 + variance * W)
  A <- cbind(d$X, d$y)
  if (variance > 0) {
    centre <- (by_group(w * A) / W)[g, , drop = FALSE]
    A <- (A - centre) + sqrt(h[g]) * centre
  }
  A <- sqrt(w) * A
  X <- A[, seq_len(ncol(d$X)), drop = FALSE]
  y <- A[, ncol(A)]
  if (is.null(beta)) {
    fit <- stats::lm.fit(X, y, singular.ok = FALSE)
    beta <- fit$coefficients
    rss <- sum(fit$residuals^2)
  } else {
    rss <- sum((y - X %*% beta)^2)
  }
  nll <- sum(eta) + (length(g) * log(2 * pi) + sum(log1p(variance * W)) +
                      rss) / 2
  residual <- d$y - drop(d$X %*% beta)
  means <- drop(by_group(w * residual)) / W
  error <- (residual - means[g]) + (h * means)[g]
  scale_score <- 1 - w * (variance * h[g] + error^2)
  var_score <- sum(W * h - (W * h * means)^2) / 2
  list(nll = nll, beta = beta, gamma = gamma, sd = unname(sqrt(variance)),
       gradient = c(drop(crossprod(d$Z, scale_score)), var_score))
}

# A free variance can attain zero. Work in units of the residual variance
# per average group, so the one-sided score has comparable units on refits.
drm_group_sd_refit <- function(d, gamma, sd, free = FALSE) {
  k <- seq_along(gamma)
  unit <- exp(2 * mean(d$Z %*% gamma)) * max(d$group) / length(d$y)
  # An almost-zero initial variance can pass a projected-step tolerance
  # without ever visiting zero, even with a large positive derivative.
  start <- c(gamma, if (free) max(1, sd^2 / unit))
  lower <- c(rep(-Inf, length(k)), if (free) 0)
  evaluate <- function(par) {
    # L-BFGS-B can undershoot its bound by a few ulps in a line search.
    # Only project round-off in the scaled coordinate, never a supplied SD.
    v <- sd^2
    if (free) {
      scaled <- par[length(par)]
      if (scaled < -64 * .Machine$double.eps) stop("Variance step outside its bound.")
      v <- max(0, scaled) * unit
    }
    drm_group_sd_eval(d, par[k], v)
  }
  gradient <- function(par) {
    score <- evaluate(par)$gradient
    c(score[k], if (free) score[length(score)] * unit)
  }
  solve_from <- function(initial) {
    stats::optim(initial, function(par) evaluate(par)$nll, gradient,
                 method = "L-BFGS-B", lower = lower,
                 control = list(factr = 100, pgtol = 1e-5))
  }
  opt <- solve_from(start)
  # A one-sided derivative at zero only rules out *local* improvements.
  # Small groups can carry most of the between-group variation. Give them
  # equal weight in a second start and compare with the exact zero model.
  if (free && length(unique(tabulate(d$group))) > 1L) {
    residual <- stats::lm.fit(d$X, d$y)$residuals
    means <- drop(rowsum(residual, d$group, reorder = FALSE)) / tabulate(d$group)
    for (v in c(0, stats::var(means))) {
      other <- solve_from(c(gamma, v / unit))
      if (other$value < opt$value) opt <- other
    }
  }
  fit <- evaluate(opt$par)
  score <- gradient(opt$par)
  if (free && fit$sd == 0) score[length(score)] <- min(0, score[length(score)])
  eta <- drop(d$Z %*% fit$gamma)
  if (!is.finite(fit$nll) || any(!is.finite(score)) || max(abs(score)) > 1e-4 ||
      opt$convergence != 0L) {
    stop(sprintf("Group SD refit failed (optimizer code %d, maximum absolute score %.3g).",
                 opt$convergence, max(abs(score))))
  }
  if (length(d$band) == 2L && any(eta < d$band[1] | eta > d$band[2])) {
    stop("Residual log SD left the fitted model's clamp band.")
  }
  fit
}

drm_group_sd_lr <- function(free, fixed) {
  difference <- fixed$nll - free$nll
  if (difference < -1e-7) stop("Constrained likelihood improved on the unrestricted fit.")
  # Treat numerical equality at the MLE as a tie, including a reduced fit.
  if (abs(difference) <= 1e-9) 0 else max(0, 2 * difference)
}

# Failed draws could all fall below the observed LR or all tie/exceed it.
# Invert the test only where both extremes imply the same decision.
drm_group_sd_tail <- function(observed, draws, level) {
  missing <- !is.finite(draws)
  unresolved <- sum(missing)
  count <- 1 + sum(draws[!missing] >= observed)
  total <- length(draws) + 1
  # Every likelihood ratio is nonnegative, even when the refit is missing.
  lower <- if (observed == 0) 1 else count / total
  upper <- (count + unresolved) / total
  # Compare the complementary *counts* to level. Subtracting .9 from one
  # rounds down and would include a p-value exactly equal to .1.
  decision <- if (observed == 0 || (total - count) / total < level) {
    "include"
  } else if ((total - count - unresolved) / total >= level) {
    "exclude"
  } else {
    "unresolved"
  }
  data.frame(lower, upper, unresolved, decision)
}

drm_group_sd_bootstrap <- function(d, fixed, innovations) {
  n <- length(d$y)
  mu <- drop(d$X %*% fixed$beta)
  sigma <- exp(drop(d$Z %*% fixed$gamma))
  y <- mu + sigma * innovations[seq_len(n), , drop = FALSE] +
    fixed$sd * innovations[n + d$group, , drop = FALSE]
  one <- function(i) {
    d$y <- y[, i]
    result <- data.frame(draw = i, sd = NA_real_, free_ll = NA_real_,
                         fixed_ll = NA_real_, lr = NA_real_, error = NA_character_)
    tryCatch({
      null <- drm_group_sd_refit(d, fixed$gamma, fixed$sd)
      result$fixed_ll <- -null$nll
      alt <- drm_group_sd_refit(d, null$gamma, fixed$sd, free = TRUE)
      result$free_ll <- -alt$nll
      result$sd <- alt$sd
      result$lr <- drm_group_sd_lr(alt, null)
      result
    }, error = function(e) {
      result$error <- conditionMessage(e)
      result
    })
  }
  do.call(rbind, lapply(seq_len(ncol(y)), one))
}

# One column per independent draw: n observation shocks then G group shocks
# in first-appearance order. Reuse these standard normals across candidates.
# Keep one row per candidate, including unresolved gaps in the confidence set.
drm_group_sd_profile <- function(object, sd, innovations = NULL, level = .95) {
  if (!is.numeric(sd) || !length(sd) || !is.null(dim(sd)) ||
      any(!is.finite(sd^2)) || any(sd < 0) || anyDuplicated(sd)) {
    stop("Supply distinct finite nonnegative group SDs.")
  }
  if (!is.numeric(level) || length(level) != 1L || !is.finite(level) ||
      level <= 0 || level >= 1) stop("Use a confidence level strictly between 0 and 1.")
  source <- drm_group_sd_design(object)
  d <- source$design
  n <- length(d$y)
  if (!is.null(innovations) &&
      (!is.matrix(innovations) || !is.numeric(innovations) || ncol(innovations) < 1L ||
       nrow(innovations) != n + max(d$group) || any(!is.finite(innovations)))) {
    stop("Supply a finite innovations matrix with n + G rows and one column per draw.")
  }
  free <- drm_group_sd_refit(d, source$gamma, source$sd, free = TRUE)
  if (!source$status %in% c("boundary", "converged") && free$sd != 0) {
    stop("The independent refit did not confirm a boundary at zero.")
  }
  if (abs(free$nll + source$logLik) > 1e-6) {
    stop("The unrestricted refit disagrees with the fitted log likelihood.")
  }
  fits <- lapply(sd, function(s) drm_group_sd_refit(d, free$gamma, s))
  lr <- vapply(fits, function(fixed) drm_group_sd_lr(free, fixed), numeric(1L))
  profile <- data.frame(sd, logLik = -vapply(fits, `[[`, numeric(1L), "nll"), lr)
  draws <- NULL
  if (!is.null(innovations)) {
    draws <- lapply(fits, drm_group_sd_bootstrap, d = d, innovations = innovations)
    tails <- Map(function(obs, x) drm_group_sd_tail(obs, x$lr, level), lr, draws)
    profile <- cbind(profile, do.call(rbind, tails))
  }
  list(estimate = free$sd, logLik = -free$nll, profile = profile,
       source_status = source$status, engine_status = source$engine_status,
       mu = do.call(rbind, lapply(fits, `[[`, "beta")),
       sigma = do.call(rbind, lapply(fits, `[[`, "gamma")), draws = draws)
}
