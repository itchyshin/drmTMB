# Experimental conditional calibration for #1562. The model is exactly
# bf(y ~ x + (1 | g), sigma ~ x), unweighted Gaussian ML. Each slope is
# a proposed coefficient of x in log(sigma), not a residual SD.
#
# At slope b, multiply y by W = diag(exp(-b*x)). Conditional on the group
# intercepts the errors now have covariance exp(2*a) I. The whitened mean
# lies in span(W [group indicators, x]). Given the projection on that span
# and the residual length, the residual direction is uniform, independently
# of a, the mean coefficients and the group variance. This remains true
# after integrating the intercepts. Projecting fresh spherical normals thus
# gives exchangeable replicates under the null, even at zero group variance.
drm_sigma_slope_draws <- function(data, slope, z) {
  # A common shift of x rescales all whitened coordinates by one constant.
  x <- data$x - mean(data$x)
  w <- exp(-slope * x)
  if (any(!is.finite(w) | w == 0) || any(!is.finite(w * data$y))) {
    stop("Cannot whiten the data at this slope. Check the units of x.")
  }
  g <- factor(data$g)
  X <- cbind(stats::model.matrix(~ 0 + g), x)
  design <- qr(w * X)
  if (design$rank != ncol(X)) {
    stop("The group and x design lacks full rank. Check within-group variation.")
  }
  if (nrow(X) - design$rank < 2L) {
    stop("Need at least two residual dimensions after accounting for groups and x.")
  }
  wy <- w * data$y
  residual <- qr.resid(design, wy)
  radius <- sqrt(sum(residual^2))
  if (!is.finite(radius) || radius <= .Machine$double.eps * nrow(X) * sqrt(sum(wy^2))) {
    stop("No usable residual variation. Check the response and design.")
  }
  directions <- qr.resid(design, z)
  lengths <- sqrt(colSums(directions^2))
  if (any(!is.finite(lengths) | lengths == 0)) {
    stop("Cannot normalise a residual direction.")
  }
  (wy - residual + sweep(directions, 2L, radius / lengths, "*")) / w
}

drm_sigma_slope_lr <- function(nll, null_nll) {
  lr <- 2 * (null_nll - nll)
  if (!is.finite(lr) || lr < -1e-8) {
    stop("The constrained fit improved on the full fit or returned a non-finite value.")
  }
  max(0, lr)
}

# Use the native profile solver and the same start policy for observed and
# rotated responses. No warm starts from the observed response.
drm_sigma_slope_refit <- function(data, slope) {
  fit <- drmTMB(
    bf(y ~ x + (1 | g), sigma ~ x), family = stats::gaussian(),
    data = data, engine = "tmb", REML = FALSE
  )
  status <- convergence_status(fit)
  if (!status %in% c("converged", "boundary")) {
    stop("Unusable full fit: ", status)
  }
  targets <- profile_targets(fit, ready_only = TRUE)
  target <- targets[targets$parm == "fixef:sigma:x", , drop = FALSE]
  pos <- profile_target_opt_positions(fit, target)
  if (length(pos) != 1L || is.na(pos)) {
    stop("Could not locate the fitted fixef:sigma:x profile target.")
  }
  drm_pin_tmb_object_to_optimum(fit$obj, fit$opt, fit$tmb_state)
  solver <- profile_endpoint_evaluator(
    fit, pos, profile_endpoint_inner_control(profile_fit_nlminb_control(fit))
  )
  null <- solver$evaluate(slope, solver$start_free)
  # At variance zero the gradient in log SD vanishes even if the variance
  # score points into the interior. Fixing the slope can move the optimum
  # off that boundary. Restart at a group SD comparable to the residual
  # SD of a group mean, in the units of this response.
  log_sigma <- null$par[["beta_sigma"]] + slope * mean(data$x)
  start_sd <- log_sigma - log(nrow(data) / nlevels(data$g)) / 2
  if (null$par[["log_sd_mu"]] < start_sd + log(1e-3)) {
    start <- null$par
    start[["log_sd_mu"]] <- start_sd
    retry <- solver$evaluate(slope, start)
    if (retry$nll < null$nll) null <- retry
  }
  null_nll <- null$nll
  nll <- fit$opt$objective
  data.frame(status = status, estimate = fit$opt$par[[pos]], nll = nll,
             null_nll = null_nll, lr = drm_sigma_slope_lr(nll, null_nll),
             message = "")
}

# Row zero is the observation. Count numerical ties in the upper tail.
# A failed draw can contribute either zero or one hit, never a smaller B.
drm_sigma_slope_tail <- function(lr, level) {
  draws <- lr[-1L]
  failed <- sum(!is.finite(draws))
  if (!is.finite(lr[1L])) {
    return(data.frame(failed = failed, hits = NA_integer_, p = NA_real_,
                      p_min = 0, p_max = 1, mc_low = NA_real_, mc_high = NA_real_,
                      decision = "unresolved"))
  }
  hits <- sum(is.finite(draws) & draws >= lr[1L] - 1e-10)
  lo <- (1 + hits) / length(lr)
  hi <- (1 + hits + failed) / length(lr)
  decision <- if (1 - hi >= level) {
    "reject"
  } else if (1 - lo < level) {
    "retain"
  } else {
    "unresolved"
  }
  # The exact 95% binomial interval quantifies simulation noise in the
  # conditional tail probability. It is separate from the missing-draw bounds.
  mc <- if (failed) c(NA_real_, NA_real_) else stats::binom.test(hits, length(draws))$conf.int
  data.frame(failed = failed, hits = hits, p = if (failed) NA_real_ else lo,
             p_min = lo, p_max = hi, mc_low = mc[1L], mc_high = mc[2L],
             decision = decision)
}

# Internal, opt-in grid inversion. Keep the tested points and the complete
# refit record. Filling gaps between retained slopes would imply untested
# coverage, particularly when fits fail or the set is disconnected.
drm_sigma_slope_calibration <- function(data, slopes, B, level = 0.95) {
  numeric_vector <- function(x) is.numeric(x) && is.null(dim(x)) && all(is.finite(x))
  if (!numeric_vector(B) || length(B) != 1L || B < 1 || B != floor(B) ||
      B >= .Machine$integer.max) {
    stop("B must be a positive whole number of draws.")
  }
  if (!numeric_vector(level) || length(level) != 1L || level <= 0 || level >= 1) {
    stop("level must be a single probability strictly between zero and one.")
  }
  if (!numeric_vector(slopes) || !length(slopes) || anyDuplicated(slopes)) {
    stop("Supply distinct finite numeric slopes on the log SD scale.")
  }
  if (!is.data.frame(data) || !all(c("y", "x", "g") %in% names(data)) ||
      !numeric_vector(data$y) || !numeric_vector(data$x)) {
    stop("Supply a data frame containing finite numeric y and x and a group column g.")
  }
  if (!is.atomic(data$g) || !is.null(dim(data$g)) || anyNA(data$g) ||
      (is.numeric(data$g) && any(!is.finite(data$g)))) {
    stop("Supply a group vector g without missing labels.")
  }
  data <- data.frame(y = data$y, x = data$x, g = factor(data$g))
  if (nlevels(data$g) < 2L) stop("The model requires at least two groups.")

  # Common normal draws reduce Monte Carlo noise between nearby grid points.
  z <- matrix(stats::rnorm(nrow(data) * as.double(B)), nrow(data), B)
  points <- lapply(slopes, function(b) {
    Y <- cbind(data$y, drm_sigma_slope_draws(data, b, z))
    rows <- lapply(seq_len(ncol(Y)), function(i) {
      data$y <- Y[, i]
      tryCatch(drm_sigma_slope_refit(data, b), error = function(e) {
        data.frame(status = "failed", estimate = NA_real_, nll = NA_real_,
                   null_nll = NA_real_, lr = NA_real_, message = conditionMessage(e))
      })
    })
    refits <- data.frame(slope = b, draw = 0:B, do.call(rbind, rows))
    # At the null the likelihood depends on y only through the quantities
    # held fixed above. A material discrepancy invalidates the comparison.
    ok <- is.finite(refits$null_nll)
    if (any(ok) && diff(range(refits$null_nll[ok])) > 1e-6) {
      refits$status[ok] <- "inconsistent"
      refits$message[ok] <- "Constrained likelihood changed across rotations."
      refits$lr[ok] <- NA_real_
    }
    grid <- data.frame(slope = b, level = level, B = B, lr = refits$lr[1L],
                       drm_sigma_slope_tail(refits$lr, level))
    list(grid = grid, refits = refits)
  })
  list(grid = do.call(rbind, lapply(points, `[[`, "grid")),
       refits = do.call(rbind, lapply(points, `[[`, "refits")))
}
