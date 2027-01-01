phase18_zob_fe_numeric <- function(x, name, scalar = FALSE) {
  if (!is.numeric(x) || is.object(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x))) {
    stop('`', name, '` must be ', if (scalar) 'a finite numeric scalar.' else 'a non-empty finite numeric vector.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_zob_fe_count <- function(x, name, scalar = TRUE, minimum = 1L) {
  phase18_zob_fe_numeric(x, name, scalar)
  if (any(x < minimum | x != floor(x) | x > .Machine$integer.max)) {
    stop('`', name, '` must contain ', if (minimum == 1L) 'positive' else 'non-negative', ' whole numbers in the integer range.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_zob_fe_pair <- function(x, term, name) {
  phase18_zob_fe_numeric(x, name)
  if (length(x) != 2L || (!is.null(names(x)) &&
      (anyNA(names(x)) || !setequal(names(x), c('(Intercept)', term))))) {
    stop('`', name, '` must contain two coefficients for (Intercept) and ', term, '.', call. = FALSE)
  }
  phase18_named_pair(x, c('(Intercept)', term), name)
}

phase18_zob_fe_metadata <- function(cell_id, replicate, seed = NULL) {
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be a non-empty character scalar or NA_character_.', call. = FALSE)
  }
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_)) {
    phase18_zob_fe_count(replicate, 'replicate')
  }
  if (!is.null(seed)) phase18_zob_fe_count(seed, 'seed', minimum = 0L)
  invisible(TRUE)
}

phase18_zero_one_beta_fe_conditions <- function(
  n = c(260L, 520L),
  beta_mu_intercept = -0.20,
  beta_mu_x = 0.60,
  beta_sigma_intercept = c(-0.90, -0.55),
  beta_sigma_z = c(0, 0.20),
  beta_zoi_intercept = c(-1.60, -1.05),
  beta_zoi_w = 0.35,
  beta_coi_intercept = 0.10,
  beta_coi_v = -0.35,
  rho_xz = c(0, 0.40)
) {
  phase18_zob_fe_count(n, 'n', scalar = FALSE)
  phase18_zob_fe_numeric(beta_mu_intercept, 'beta_mu_intercept', TRUE)
  phase18_zob_fe_numeric(beta_mu_x, 'beta_mu_x', TRUE)
  phase18_zob_fe_numeric(beta_sigma_intercept, 'beta_sigma_intercept')
  phase18_zob_fe_numeric(beta_sigma_z, 'beta_sigma_z')
  phase18_zob_fe_numeric(beta_zoi_intercept, 'beta_zoi_intercept')
  phase18_zob_fe_numeric(beta_zoi_w, 'beta_zoi_w', TRUE)
  phase18_zob_fe_numeric(beta_coi_intercept, 'beta_coi_intercept', TRUE)
  phase18_zob_fe_numeric(beta_coi_v, 'beta_coi_v', TRUE)
  phase18_zob_fe_numeric(rho_xz, 'rho_xz')
  for (rho in rho_xz) assert_phase18_correlation(rho, 'rho_xz')
  base <- expand.grid(
    n = as.integer(n), beta_sigma_intercept = beta_sigma_intercept,
    beta_sigma_z = beta_sigma_z, beta_zoi_intercept = beta_zoi_intercept,
    rho_xz = rho_xz, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  base$beta_mu_intercept <- beta_mu_intercept
  base$beta_mu_x <- beta_mu_x
  base$beta_zoi_w <- beta_zoi_w
  base$beta_coi_intercept <- beta_coi_intercept
  base$beta_coi_v <- beta_coi_v
  base[c('n', 'beta_mu_intercept', 'beta_mu_x', 'beta_sigma_intercept',
         'beta_sigma_z', 'beta_zoi_intercept', 'beta_zoi_w',
         'beta_coi_intercept', 'beta_coi_v', 'rho_xz')]
}

phase18_dgp_zero_one_beta_fe <- function(
  n,
  beta_mu = c('(Intercept)' = -0.20, x = 0.60),
  beta_sigma = c('(Intercept)' = -0.90, z = 0.20),
  beta_zoi = c('(Intercept)' = -1.30, w = 0.35),
  beta_coi = c('(Intercept)' = 0.10, v = -0.35),
  rho_xz = 0,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n)) stop('`n` must be a positive whole number.', call. = FALSE)
  phase18_zob_fe_count(n, 'n')
  assert_positive_whole_number(n, 'n')
  beta_mu <- phase18_zob_fe_pair(beta_mu, 'x', 'beta_mu')
  beta_sigma <- phase18_zob_fe_pair(beta_sigma, 'z', 'beta_sigma')
  beta_zoi <- phase18_zob_fe_pair(beta_zoi, 'w', 'beta_zoi')
  beta_coi <- phase18_zob_fe_pair(beta_coi, 'v', 'beta_coi')
  phase18_zob_fe_numeric(rho_xz, 'rho_xz', TRUE)
  assert_phase18_correlation(rho_xz, 'rho_xz')
  phase18_zob_fe_metadata(cell_id, replicate, seed)
  draw <- function() {
    x <- stats::rnorm(n)
    z_noise <- stats::rnorm(n)
    w_noise <- stats::rnorm(n)
    v_noise <- stats::rnorm(n)
    z <- rho_xz * x + sqrt(1 - rho_xz^2) * z_noise
    w <- rho_xz * x + sqrt(1 - rho_xz^2) * w_noise
    v <- rho_xz * x + sqrt(1 - rho_xz^2) * v_noise
    eta_mu <- unname(beta_mu[['(Intercept)']] + beta_mu[['x']] * x)
    eta_sigma <- unname(beta_sigma[['(Intercept)']] + beta_sigma[['z']] * z)
    eta_zoi <- unname(beta_zoi[['(Intercept)']] + beta_zoi[['w']] * w)
    eta_coi <- unname(beta_coi[['(Intercept)']] + beta_coi[['v']] * v)
    mu <- stats::plogis(eta_mu)
    sigma <- exp(eta_sigma)
    zoi <- stats::plogis(eta_zoi)
    coi <- stats::plogis(eta_coi)
    phi <- 1 / sigma^2
    alpha <- mu * phi
    beta_shape <- (1 - mu) * phi
    if (any(!is.finite(eta_mu) | !is.finite(mu) | mu <= 0 | mu >= 1)) {
      stop('`beta_mu` must yield finite means strictly between zero and one.', call. = FALSE)
    }
    if (any(!is.finite(sigma) | sigma <= 0 | !is.finite(phi) | phi <= 0)) {
      stop('`beta_sigma` must yield finite positive sigma and precision phi.', call. = FALSE)
    }
    if (any(!is.finite(alpha) | alpha <= 0 | !is.finite(beta_shape) | beta_shape <= 0)) {
      stop('Beta shape parameters must be finite and positive.', call. = FALSE)
    }
    if (any(!is.finite(eta_zoi) | !is.finite(zoi) | zoi < 0 | zoi > 1)) {
      stop('`beta_zoi` must yield finite boundary mass probabilities in [0, 1].', call. = FALSE)
    }
    if (any(!is.finite(eta_coi) | !is.finite(coi) | coi < 0 | coi > 1)) {
      stop('`beta_coi` must yield finite conditional probabilities in [0, 1].', call. = FALSE)
    }
    prop <- stats::rbeta(n, shape1 = alpha, shape2 = beta_shape)
    if (any(!is.finite(prop))) stop('Beta draws must be finite.', call. = FALSE)
    boundary <- stats::runif(n) < zoi
    prop[boundary] <- as.numeric(stats::runif(sum(boundary)) < coi[boundary])
    response_mean <- (1 - zoi) * mu + zoi * coi
    dat <- data.frame(
      prop = prop, x = x, z = z, w = w, v = v, eta_mu = eta_mu,
      eta_sigma = eta_sigma, eta_zoi = eta_zoi, eta_coi = eta_coi,
      mu = mu, sigma = sigma, zoi = zoi, coi = coi,
      response_mean = response_mean, phi = phi, alpha = alpha,
      beta_shape = beta_shape, cell_id = cell_id, replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, 'truth') <- list(
      surface = 'zero_one_beta_fixed_effect', beta_mu = beta_mu,
      beta_sigma = beta_sigma, beta_zoi = beta_zoi, beta_coi = beta_coi,
      n = n, rho_xz = rho_xz
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}
