phase18_skew_fe_numeric <- function(x, name, scalar = FALSE) {
  if (!is.numeric(x) || is.object(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x))) {
    stop('`', name, '` must be ', if (scalar) 'a finite numeric scalar.' else 'a non-empty finite numeric vector.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_skew_fe_count <- function(x, name, scalar = TRUE, minimum = 1L) {
  phase18_skew_fe_numeric(x, name, scalar)
  if (any(x < minimum | x != floor(x) | x > .Machine$integer.max)) {
    stop('`', name, '` must contain ', if (minimum == 1L) 'positive' else 'non-negative', ' whole numbers in the integer range.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_skew_fe_pair <- function(x, term, name) {
  phase18_skew_fe_numeric(x, name)
  if (length(x) != 2L || (!is.null(names(x)) &&
      (anyNA(names(x)) || !setequal(names(x), c('(Intercept)', term))))) {
    stop('`', name, '` must contain two coefficients for (Intercept) and ', term, '.', call. = FALSE)
  }
  phase18_named_pair(x, c('(Intercept)', term), name)
}

phase18_skew_fe_metadata <- function(cell_id, replicate, seed = NULL) {
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be a non-empty character scalar or NA_character_.', call. = FALSE)
  }
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_)) {
    phase18_skew_fe_count(replicate, 'replicate')
  }
  if (!is.null(seed)) phase18_skew_fe_count(seed, 'seed', minimum = 0L)
  invisible(TRUE)
}

phase18_skew_normal_fe_conditions <- function(
  n = c(720L, 1440L),
  nu_intercept = c(-1.20, 1.20),
  nu_slope = c(0, 0.35),
  sigma_slope = c(0.15, 0.30),
  rho_xw = c(0, 0.40),
  beta_mu_intercept = 0.20,
  beta_mu_x = 0.40,
  beta_sigma_intercept = log(0.70)
) {
  phase18_skew_fe_count(n, 'n', scalar = FALSE)
  phase18_skew_fe_numeric(nu_intercept, 'nu_intercept')
  phase18_skew_fe_numeric(nu_slope, 'nu_slope')
  phase18_skew_fe_numeric(sigma_slope, 'sigma_slope')
  phase18_skew_fe_numeric(rho_xw, 'rho_xw')
  for (rho in rho_xw) assert_phase18_correlation(rho, 'rho_xw')
  phase18_skew_fe_numeric(beta_mu_intercept, 'beta_mu_intercept', TRUE)
  phase18_skew_fe_numeric(beta_mu_x, 'beta_mu_x', TRUE)
  phase18_skew_fe_numeric(beta_sigma_intercept, 'beta_sigma_intercept', TRUE)
  if (!is.finite(exp(beta_sigma_intercept)) || exp(beta_sigma_intercept) <= 0) {
    stop('`beta_sigma_intercept` must yield a finite positive baseline sigma.', call. = FALSE)
  }
  conditions <- expand.grid(
    n = as.integer(n), nu_intercept = nu_intercept, nu_slope = nu_slope,
    sigma_slope = sigma_slope, rho_xw = rho_xw,
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  conditions$beta_mu_intercept <- beta_mu_intercept
  conditions$beta_mu_x <- beta_mu_x
  conditions$beta_sigma_intercept <- beta_sigma_intercept
  conditions
}

phase18_dgp_skew_normal_fe <- function(
  n,
  beta_mu = c('(Intercept)' = 0.20, x = 0.40),
  beta_sigma = c('(Intercept)' = log(0.70), z = 0.20),
  beta_nu = c('(Intercept)' = 1.20, w = 0.35),
  rho_xw = 0,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n)) stop('`n` must be a positive whole number.', call. = FALSE)
  phase18_skew_fe_count(n, 'n')
  assert_positive_whole_number(n, 'n')
  beta_mu <- phase18_skew_fe_pair(beta_mu, 'x', 'beta_mu')
  beta_sigma <- phase18_skew_fe_pair(beta_sigma, 'z', 'beta_sigma')
  beta_nu <- phase18_skew_fe_pair(beta_nu, 'w', 'beta_nu')
  phase18_skew_fe_numeric(rho_xw, 'rho_xw', TRUE)
  assert_phase18_correlation(rho_xw, 'rho_xw')
  phase18_skew_fe_metadata(cell_id, replicate, seed)
  sigma_baseline <- exp(beta_sigma[['(Intercept)']])
  if (!is.finite(sigma_baseline) || sigma_baseline <= 0) {
    stop('`beta_sigma` must yield a finite positive baseline sigma.', call. = FALSE)
  }
  draw <- function() {
    x <- stats::rnorm(n)
    w_noise <- stats::rnorm(n)
    w <- rho_xw * x + sqrt(1 - rho_xw^2) * w_noise
    z <- stats::rnorm(n)
    mu <- unname(beta_mu[['(Intercept)']] + beta_mu[['x']] * x)
    log_sigma <- unname(beta_sigma[['(Intercept)']] + beta_sigma[['z']] * z)
    sigma <- exp(log_sigma)
    nu <- unname(beta_nu[['(Intercept)']] + beta_nu[['w']] * w)
    native <- phase18_skew_normal_fe_public_to_native(mu, sigma, nu)
    y <- native$xi + native$omega * (
      native$delta * abs(stats::rnorm(n)) + sqrt(1 - native$delta^2) * stats::rnorm(n)
    )
    if (any(!is.finite(y))) stop('Skew-normal response draws must be finite.', call. = FALSE)
    dat <- data.frame(
      y = y, x = x, z = z, w = w, eta_mu = mu, eta_sigma = log_sigma,
      eta_nu = nu, mu = mu, sigma = sigma, nu = nu, native_xi = native$xi,
      native_omega = native$omega, native_delta = native$delta,
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    attr(dat, 'truth') <- list(
      surface = 'skew_normal_fixed_effect', beta_mu = beta_mu,
      beta_sigma = beta_sigma, beta_nu = beta_nu, n = n, rho_xw = rho_xw,
      sigma_baseline = sigma_baseline, nu_baseline = beta_nu[['(Intercept)']]
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_skew_normal_fe_public_to_native <- function(mu, sigma, nu) {
  if (missing(mu) || missing(sigma) || missing(nu)) {
    stop('`mu`, `sigma` and `nu` are required.', call. = FALSE)
  }
  phase18_skew_fe_numeric(mu, 'mu')
  phase18_skew_fe_numeric(sigma, 'sigma')
  phase18_skew_fe_numeric(nu, 'nu')
  sizes <- c(length(mu), length(sigma), length(nu))
  if (any(sizes != 1L & sizes != max(sizes))) {
    stop('`mu`, `sigma` and `nu` must have equal lengths or be scalars.', call. = FALSE)
  }
  if (any(sigma <= 0)) stop('`sigma` must be strictly positive.', call. = FALSE)
  delta <- nu / sqrt(1 + nu^2)
  # Avoid overflow of nu^2 for extreme but finite shape coefficients.
  large <- abs(nu) > sqrt(.Machine$double.xmax)
  if (any(large)) delta[large] <- sign(nu[large]) / sqrt(1 + (1 / nu[large])^2)
  native_mean <- delta * sqrt(2 / pi)
  native_sd <- sqrt(1 - native_mean^2)
  xi <- mu - sigma * native_mean / native_sd
  omega <- sigma / native_sd
  if (any(!is.finite(xi)) || any(!is.finite(omega) | omega <= 0) ||
      any(!is.finite(delta) | abs(delta) > 1)) {
    stop('`mu`, `sigma` and `nu` must produce finite native skew-normal parameters and positive omega.', call. = FALSE)
  }
  list(xi = xi, omega = omega, delta = delta)
}
