# Independent ML check for the balanced Gaussian experiment in #2095.
# For a given log-SD slope, whitening leaves one axis per group with
# variance v + extra and m - 1 axes with variance v. A and D are the respective
# residual sums of squares. extra is the known group variance times sum(weights).
drm_balanced_sd_variance <- function(A, D, groups, k, extra) {
  if (extra == 0) return((A + D) / (groups + k))

  # r = v/(v+extra). The score equation is v(k + groups*r) = D + A*r^2.
  # Solve in [0, 1] and recover v from the score, avoiding extra*r/(1-r)
  # when the group SD is tiny. Three stationary points can occur. Compare all of them.
  roots <- polyroot(c(D, -D - k * extra, A - groups * extra, -A))
  r <- Re(roots[abs(Im(roots)) < 1e-8])
  r <- pmin(1, r[r > 0 & r <= 1 + 1e-8])
  if (!length(r)) stop("Could not resolve the residual variance profile.")
  v <- (D + A * r^2) / (k + groups * r)
  value <- k * log(v) + groups * log(v + extra) + D / v + A / (v + extra)
  v[which.min(value)]
}

# Model: bf(y ~ x + (1 | group), sigma ~ x), no weights. NULL profiles
# over the closed half-line, sd = 0 removes the random effect exactly.
drm_balanced_sd_ml <- function(y, x, group, sd = NULL) {
  finite <- function(z) is.numeric(z) && is.null(dim(z)) && all(is.finite(z))
  if (!is.null(sd) && (!finite(sd) || length(sd) != 1L || sd < 0)) {
    stop("Supply one finite nonnegative group sd or NULL.")
  }
  n <- length(y)
  if (length(x) != n || length(group) != n) {
    stop("Supply y, x and group vectors of the same length.")
  }
  if (!finite(x) || !finite(y)) stop("Supply finite numeric vectors for x and y.")
  if (!is.atomic(group) || !is.null(dim(group)) || anyNA(group)) {
    stop("Supply a group vector without missing values.")
  }
  levels <- unique(group)
  g <- match(group, levels)
  groups <- length(levels)
  if (groups < 2L) stop("Supply at least two groups.")
  ord <- order(g, x)
  grid <- sort(unique(x))
  m <- length(grid)
  if (m < 3L || any(tabulate(g) != m) || any(x[ord] != rep(grid, groups))) {
    stop("Each group needs the same grid of at least three distinct x values.")
  }
  k <- n - groups
  # Work in common units to make the search and the zero decision invariant
  # to a change of response units. Put the Jacobian back into logLik below.
  center <- mean(y)
  unit <- max(abs(y - center))
  if (unit == 0 || !is.finite(unit)) stop("No usable residual variation.")
  Y <- matrix((y[ord] - center) / unit, m, groups)
  bar <- rowMeans(Y)
  origin <- mean(grid)
  span <- max(abs(grid - origin))
  z <- (grid - origin) / span
  if (!finite(z) || (!is.null(sd) && !is.finite((sd / unit)^2 * m * exp(12) * n))) {
    stop("Rescale x or the proposed group sd before profiling.")
  }

  profile <- function(b, detail = FALSE) {
    w <- exp(-2 * b * z)
    W <- sum(w)
    # The intercept absorbs the entire parallel component of the mean
    # residual. Thus GLS reduces to weighted regression of the group average.
    zbar <- sum(w * z) / W
    xdev <- z - zbar
    slope <- sum(w * xdev * bar) / sum(w * xdev^2)
    intercept <- sum(w * bar) / W - slope * zbar
    residual <- Y - (intercept + slope * z)
    along <- drop(crossprod(w, residual)) / W
    A <- W * sum(along^2)
    D <- sum(w * (residual - rep(along, each = m))^2)
    if (!is.finite(D) || D <= .Machine$double.eps^2 * n) {
      stop("Insufficient within-group residual variation.")
    }
    if (is.null(sd)) {
      # Ordered variance MLEs pool if the between-group estimate is smaller.
      gap <- A / groups - D / k
      extra <- max(0, gap)
      v <- if (gap > 0) D / k else (A + D) / n
    } else {
      extra <- W * (sd / unit)^2
      v <- drm_balanced_sd_variance(A, D, groups, k, extra)
    }
    # Rounding the mean of a large, offset grid can leave sum(z) nonzero.
    dev <- 2 * groups * b * sum(z) + k * log(v) + groups * log(v + extra) +
      D / v + A / (v + extra)
    if (!detail) return(dev)
    list(
      loglik = -0.5 * (dev + n * (log(2 * pi) + 2 * log(unit))),
      sd = if (is.null(sd)) unit * sqrt(extra / W) else sd,
      mu = c(center + unit * (intercept - slope * origin / span), unit * slope / span),
      sigma = c(log(unit) + log(v) / 2 - b * origin / span, b / span)
    )
  }

  # The null variance score is local. Search both sides of the null optimum
  # and refine every bracketed minimum, including competing interior modes.
  knots <- seq(-6, 6, by = 0.25)
  dev <- vapply(knots, profile, numeric(1))
  i <- seq.int(2L, length(knots) - 1L)
  minima <- i[dev[i] <= dev[i - 1L] & dev[i] <= dev[i + 1L]]
  candidates <- vapply(minima, function(j) {
    stats::optimize(profile, knots[c(j - 1L, j + 1L)], tol = 1e-10)$minimum
  }, numeric(1))
  values <- vapply(candidates, profile, numeric(1))
  if (!length(values) || min(dev[1L], dev[length(dev)]) <= min(values)) {
    stop("Log-SD slope optimum outside the balanced profile search.")
  }
  profile(candidates[which.min(values)], detail = TRUE)
}

# Compare paired engine reports for one response vector. A failed interior
# fit or constrained refit stays unresolved. At a verified zero the log-SD
# Hessian is singular by construction. Keep that raw status for sensitivity
# checks, but use the closed-domain estimate in the numerical comparison.
drm_balanced_sd_refit <- function(y, x, group, free, sd = NULL, fixed = NULL) {
  report <- function(z) {
    if (!is.data.frame(z) || !nrow(z) ||
        !all(c("loglik", "converged") %in% names(z)) ||
        !is.numeric(z$loglik) || !is.null(dim(z$loglik)) ||
        !is.logical(z$converged) || !is.null(dim(z$converged))) {
      stop("Each report needs rows of numeric loglik and logical converged values.")
    }
  }
  report(free)
  if (is.null(sd) != is.null(fixed)) {
    stop("Supply the candidate sd and fixed reports together.")
  }
  if (!is.null(fixed)) report(fixed)
  tol <- 1e-6
  agrees <- function(values, reference) {
    all(is.finite(values)) && all(abs(values - reference) <= tol)
  }
  fit <- drm_balanced_sd_ml(y, x, group)
  boundary <- fit$sd == 0
  ok <- agrees(free$loglik, fit$loglik) && !anyNA(free$converged) &&
    (boundary || all(free$converged))
  lr <- NA_real_
  if (!is.null(sd)) {
    constrained <- drm_balanced_sd_ml(y, x, group, sd)
    lr <- 2 * (fit$loglik - constrained$loglik)
    # The R bridge can supply only the free fit. Bound the error for every
    # pairing, including that fit, without recycling reports of unequal size.
    observed <- 2 * outer(free$loglik, fixed$loglik, "-")
    ok <- ok && isTRUE(all(fixed$converged)) && lr >= -tol &&
      agrees(fixed$loglik, constrained$loglik) && agrees(observed, lr) &&
      all(observed >= -tol)
  }
  list(status = if (!ok) "unresolved" else if (boundary) "boundary" else "interior",
       sd = if (ok) fit$sd else NA_real_,
       lr = if (ok) max(0, lr) else NA_real_,
       free = free, fixed = fixed)
}
