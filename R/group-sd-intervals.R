# Internal comparison for the Gaussian group SD experiment (#2095).
# NA is an unresolved decision. Runs and their spans describe tested grid
# points only: never join separated components or extrapolate past the grid.
drm_sd_grid_set <- function(grid, inside) {
  components <- function(keep) {
    starts <- which(keep & !c(FALSE, keep[-length(keep)]))
    ends <- which(keep & !c(keep[-1L], FALSE))
    data.frame(lower = grid[starts], upper = grid[ends])
  }
  definite <- components(!is.na(inside) & inside)
  possible <- components(is.na(inside) | inside)
  span <- function(x) sum(x$upper - x$lower)
  list(definite = definite, possible = possible,
       span = c(definite = span(definite), possible = span(possible)),
       right_edge = !isFALSE(inside[[length(grid)]]))
}

# Each column of null_lr contains paired likelihood ratios from responses
# simulated under THAT constrained fit. bootstrap_sd comes from separate
# draws under the unrestricted fit. Preserve failed draws as NA in both.
drm_group_sd_intervals <- function(grid, lr, null_lr, bootstrap_sd, estimate,
                                   se_log, level = .95, tol = 1e-8) {
  vector_ok <- function(x) is.numeric(x) && is.null(dim(x))
  scalar <- function(x) vector_ok(x) && length(x) == 1L && is.finite(x)
  if (!vector_ok(grid) || length(grid) < 2L || any(!is.finite(grid)) ||
      grid[1] != 0 || any(diff(grid) <= 0)) {
    stop("The SD grid must start at zero and increase strictly through finite values.")
  }
  if (!vector_ok(lr) || length(lr) != length(grid)) {
    stop("Supply one observed likelihood ratio per grid point.")
  }
  if (!is.matrix(null_lr) || !is.numeric(null_lr) || nrow(null_lr) == 0L ||
      ncol(null_lr) != length(grid)) {
    stop("Supply one nonempty column of null likelihood ratios per grid point.")
  }
  if (!vector_ok(bootstrap_sd) || !length(bootstrap_sd) ||
      any(bootstrap_sd < 0, na.rm = TRUE)) {
    stop("Supply nonnegative bootstrap SDs, retaining failed draws as NA.")
  }
  if (!scalar(estimate) || estimate < 0) stop("Supply a finite nonnegative SD estimate.")
  if (!vector_ok(se_log) || length(se_log) != 1L) {
    stop("Supply one log SD standard error or NA_real_.")
  }
  if (!scalar(level) || level <= 0 || level >= 1) stop("Use a level between zero and one.")
  if (!scalar(tol) || tol < 0) stop("Use a finite nonnegative LR tolerance.")

  # Numerical noise at the optimum is harmless. A material improvement
  # by the constrained model invalidates the LR and needs investigation.
  improved <- function(x) is.finite(x) & x < -tol
  clean <- function(x) {
    x[!is.finite(x) | improved(x)] <- NA_real_
    pmax(x, 0)
  }
  points <- data.frame(sd = grid, lr = clean(lr), improved = improved(lr),
                       draw_improved = colSums(improved(null_lr)))
  null <- clean(null_lr)
  points$failed <- colSums(is.na(null))
  delta <- sweep(null, 2L, points$lr, "-")
  points$tail <- colSums(delta >= -tol, na.rm = TRUE)
  points$tail[is.na(points$lr)] <- NA_integer_
  denom <- nrow(null) + 1
  upper <- 1 + points$tail + points$failed
  # At the optimum even a missing nonnegative LR must count as a tie or larger.
  lower <- ifelse(points$lr <= tol, denom, 1 + points$tail)
  points$p_min <- lower / denom
  points$p_max <- upper / denom

  # Reject at p <= alpha. Compare in count space to avoid rounding a
  # nominal .05 cutoff just below 2/40 (or .1 just below 1/10).
  alpha <- 1 - level
  cutoff <- alpha * denom
  cutoff <- floor(cutoff + 4 * .Machine$double.eps * denom)
  points$calibrated <- ifelse(lower > cutoff, TRUE, ifelse(upper <= cutoff, FALSE, NA))
  points$profile <- points$lr <= stats::qchisq(level, df = 1)

  # Empirical inverse CDF (type 1). Replacing all missing estimates by
  # zero or infinity gives the sharp bounds for each order statistic.
  missing <- !is.finite(bootstrap_sd)
  # Guard integer ranks too: (1 - .95) / 2 * 40 rounds just above 1.
  n <- length(bootstrap_sd)
  ranks <- pmax(1, ceiling(n * (c(alpha / 2, 1 - alpha / 2) - 4 * .Machine$double.eps)))
  quantiles <- function(fill) sort(replace(bootstrap_sd, missing, fill))[ranks]
  low <- quantiles(0)
  high <- quantiles(Inf)
  percentile <- c(lower_min = low[1], lower_max = high[1],
                  upper_min = low[2], upper_max = high[2])
  points$percentile <- ifelse(grid < low[1] | grid > high[2], FALSE,
                              ifelse(grid >= high[1] & grid <= low[2], TRUE, NA))

  wald <- c(lower = NA_real_, upper = NA_real_)
  if (estimate > 0 && is.finite(se_log) && se_log > 0) {
    z <- stats::qnorm(alpha / 2, lower.tail = FALSE)
    limits <- exp(log(estimate) + c(-z, z) * se_log)
    if (all(is.finite(limits)) && limits[1] > 0) wald[] <- limits
  }
  points$wald <- grid >= wald[1] & grid <= wald[2]
  methods <- c("wald", "profile", "percentile", "calibrated")
  list(points = points, sets = lapply(points[methods], function(x) drm_sd_grid_set(grid, x)),
       endpoints = list(wald = wald, percentile = percentile),
       bootstrap_failed = sum(missing))
}
