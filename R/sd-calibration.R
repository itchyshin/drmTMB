# Fixed-budget decisions for Gaussian random-intercept SD experiments (#2095).
# A refit callback reads the i-th preassigned response, never a replacement
# for a failed fit. NA is an unresolved result, including a materially better
# constrained likelihood. Keep the full planned denominator even on early exit.
drm_sd_lr <- function(free, fixed, tol = 1e-6) {
  if (length(free) != length(fixed)) stop("Log likelihoods must have equal length.")
  if (!is.numeric(tol) || length(tol) != 1L || !is.finite(tol) || tol < 0) {
    stop("tol must be a nonnegative finite number.")
  }
  lr <- 2 * (free - fixed)
  lr[!is.finite(lr) | lr < -tol] <- NA_real_
  pmax(0, lr)
}

drm_sd_budget <- function(B, alpha) {
  if (!is.numeric(B) || length(B) != 1L || !is.finite(B) ||
      B < 1 || B != floor(B) || B >= .Machine$integer.max) {
    stop("B must be a positive integer below the integer limit.")
  }
  if (!is.numeric(alpha) || length(alpha) != 1L || !is.finite(alpha) ||
      alpha <= 0 || alpha >= 1) {
    stop("alpha must lie strictly between zero and one.")
  }
}

drm_sd_draw <- function(x, label = "refit") {
  if (length(x) != 1L || !(is.numeric(x) || identical(x, NA)) ||
      (!is.na(x) && (!is.finite(x) || x < 0))) {
    stop(label, " must be one nonnegative finite number or NA.")
  }
  x
}

# Bounds enclose the final plus-one p-value for every completion of both
# failed and as-yet unseen draws. They are not a sequential estimate of p.
drm_sd_calibrate <- function(observed, B, refit, alpha = .05, tol = 1e-6) {
  drm_sd_budget(B, alpha)
  drm_sd_draw(observed, "observed")
  if (!is.numeric(tol) || length(tol) != 1L || !is.finite(tol) || tol < 0) {
    stop("tol must be a nonnegative finite number.")
  }
  used <- failed <- 0L
  # Subtracting a confidence level from one can move an integer cutoff
  # just below the intended count. A probability of one always exceeds alpha.
  cutoff <- min(B, floor((B + 1) * (alpha + 4 * .Machine$double.eps)))
  hits <- 0
  repeat {
    if (is.na(observed)) {
      bounds <- c(NA_real_, NA_real_)
      include <- NA
    } else if (observed <= tol) {
      bounds <- c(1, 1)
      include <- TRUE
    } else {
      counts <- 1 + hits + c(0, B - used + failed)
      bounds <- counts / (B + 1)
      include <- if (counts[1] > cutoff) TRUE else if (counts[2] <= cutoff) FALSE else NA
    }
    if (!is.na(include) || is.na(observed) || used == B) break
    used <- used + 1L
    lr <- drm_sd_draw(refit(used))
    if (is.na(lr)) failed <- failed + 1L else hits <- hits + (lr >= observed - tol)
  }
  list(include = include, used = used, failed = failed, bounds = bounds)
}

# Invert both closed type-1 percentile endpoints without sorting or fitting
# a separate response bank per target. x_(k) <= s iff at least k draws <= s.
# At zero even an unresolved SD cannot be strictly below the target.
drm_sd_percentile <- function(target, B, refit, alpha = .05) {
  drm_sd_budget(B, alpha)
  if (!is.numeric(target) || !length(target) || any(!is.finite(target)) || any(target < 0)) {
    stop("Supply finite nonnegative target SDs.")
  }
  # Keep exact type-1 ranks when 1 - level rounds slightly upward.
  fuzz <- 4 * .Machine$double.eps
  lo <- max(1, ceiling(B * (alpha / 2 - fuzz)))
  hi <- ceiling(B * (1 - alpha / 2 - fuzz))
  below <- at_most <- numeric(length(target))
  failed <- 0L
  for (i in seq_len(B)) {
    s <- drm_sd_draw(refit(i))
    if (is.na(s)) {
      failed <- failed + 1L
    } else {
      below <- below + (s < target)
      at_most <- at_most + (s <= target)
    }
    unknown <- B - i + failed
    inside <- at_most >= lo & below + unknown * (target > 0) < hi
    outside <- at_most + unknown < lo | below >= hi
    include <- ifelse(inside, TRUE, ifelse(outside, FALSE, NA))
    if (!anyNA(include)) break
  }
  list(include = include, used = i, failed = failed)
}

# Inputs are aligned by dataset, with separate calls for each design cell.
# Report the complete-pair estimate and its Monte Carlo SE alongside bounds
# on the all-attempt contrast. Never count an unavailable interval as a miss.
drm_sd_paired <- function(x, y) {
  if (!is.logical(x) || !is.logical(y) || !length(x) || length(x) != length(y) ||
      !is.null(dim(x)) || !is.null(dim(y)) || anyDuplicated(names(x)) ||
      !identical(names(x), names(y))) {
    stop("Supply paired logical decisions in the same dataset order.")
  }
  delta <- x - y
  known <- delta[!is.na(delta)]
  n <- length(known)
  list(attempted = length(x), available = n,
       estimate = if (n) mean(known) else NA_real_,
       mcse = if (n > 1) stats::sd(known) / sqrt(n) else NA_real_,
       lower = mean(replace(x, is.na(x), FALSE) - replace(y, is.na(y), TRUE)),
       upper = mean(replace(x, is.na(x), TRUE) - replace(y, is.na(y), FALSE)))
}

# Independent boundary check for the balanced design of #1562 only. After
# removing the group intercept, log residual SD = a + b*x. At each b, solve
# weighted least squares for the mean and exp(2*a) = weighted RSS/n. Since
# sum(x)=0, minimising that RSS also maximises the concentrated likelihood.
drm_sd_zero_fit <- function(y) {
  n <- length(y)
  if (!is.numeric(y) || n < 20L || n %% 10L || any(!is.finite(y))) {
    stop("Supply complete groups of ten responses from the balanced design.")
  }
  u <- stats::sd(y)
  if (!is.finite(u) || u <= 0) return(NULL)
  y <- y / u
  x <- rep(seq(-1, 1, length.out = 10L), n / 10L)
  X <- cbind(1, x)
  rss <- function(b) {
    w <- exp(-2 * b * x)
    sum(w * stats::lm.wfit(X, y, w)$residuals^2)
  }
  opt <- stats::optimize(rss, c(-5, 5), tol = 1e-10)
  v <- opt$objective / n
  # A slope on the search edge or an unidentified residual scale cannot
  # certify a boundary. The pilot uses a true slope of 0.3.
  if (abs(opt$minimum) >= 4.99 || !is.finite(v) || v <= .Machine$double.eps) return(NULL)
  w <- exp(-2 * opt$minimum * x) / v
  r <- stats::lm.wfit(X, y, w)$residuals
  # Score is with respect to group variance in sample-SD units.
  list(ll = -n * ((log(2 * pi * v) + 1) / 2 + log(u)),
       score = (sum(colSums(matrix(w * r, 10L))^2) - sum(w)) / 2)
}
