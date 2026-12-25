phase18_prop_fe_numeric <- function(x, name, scalar = FALSE) {
  if (!is.numeric(x) || is.object(x) || !is.null(dim(x)) ||
      !length(x) || (scalar && length(x) != 1L) || any(!is.finite(x))) {
    stop('`', name, '` must be ', if (scalar) 'a finite numeric scalar.' else 'a non-empty finite numeric vector.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_prop_fe_count <- function(x, name, scalar = TRUE, minimum = 1L) {
  phase18_prop_fe_numeric(x, name, scalar)
  if (any(x < minimum | x != floor(x) | x > .Machine$integer.max)) {
    stop('`', name, '` must contain ', if (minimum == 1L) 'positive' else 'non-negative', ' whole numbers in the integer range.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_prop_fe_pair <- function(x, term, name) {
  phase18_prop_fe_numeric(x, name)
  if (length(x) != 2L || (!is.null(names(x)) &&
      (anyNA(names(x)) || !setequal(names(x), c('(Intercept)', term))))) {
    stop('`', name, '` must contain two coefficients for (Intercept) and ', term, '.', call. = FALSE)
  }
  phase18_named_pair(x, c('(Intercept)', term), name)
}

phase18_prop_fe_metadata <- function(cell_id, replicate, seed = NULL) {
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be a non-empty character scalar or NA_character_.', call. = FALSE)
  }
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_)) {
    phase18_prop_fe_count(replicate, 'replicate')
  }
  if (!is.null(seed)) phase18_prop_fe_count(seed, 'seed', minimum = 0L)
  invisible(TRUE)
}

phase18_proportion_fe_conditions <- function(
  family = c('beta', 'beta_binomial'),
  n = c(160L, 480L),
  trial_min = c(8L, 20L),
  trial_max = c(12L, 30L),
  beta_mu_intercept = -0.20,
  beta_mu_x = 0.60,
  beta_sigma_intercept = c(-0.90, -0.55),
  beta_sigma_z = c(0, 0.25),
  rho_xz = c(0, 0.60)
) {
  family <- phase18_proportion_fe_family(family, several.ok = TRUE)
  phase18_prop_fe_count(n, 'n', scalar = FALSE)
  phase18_prop_fe_numeric(beta_mu_intercept, 'beta_mu_intercept', TRUE)
  phase18_prop_fe_numeric(beta_mu_x, 'beta_mu_x', TRUE)
  phase18_prop_fe_numeric(beta_sigma_intercept, 'beta_sigma_intercept')
  phase18_prop_fe_numeric(beta_sigma_z, 'beta_sigma_z')
  phase18_prop_fe_numeric(rho_xz, 'rho_xz')
  for (rho in rho_xz) assert_phase18_correlation(rho, 'rho_xz')
  if (length(trial_min) != length(trial_max)) {
    stop('`trial_min` and `trial_max` must have the same length.', call. = FALSE)
  }
  valid_trials <- function(x) {
    is.numeric(x) && !is.object(x) && is.null(dim(x)) && length(x) > 0L &&
      all(is.finite(x)) && all(x >= 1 & x <= .Machine$integer.max & x == floor(x))
  }
  if (!valid_trials(trial_min) || !valid_trials(trial_max) || any(trial_max < trial_min)) {
    stop('`trial_min` and `trial_max` must define positive integer ranges.', call. = FALSE)
  }
  trial_min <- as.integer(trial_min)
  trial_max <- as.integer(trial_max)
  base <- expand.grid(
    n = as.integer(n), beta_sigma_intercept = beta_sigma_intercept,
    beta_sigma_z = beta_sigma_z, rho_xz = rho_xz,
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  base$beta_mu_intercept <- beta_mu_intercept
  base$beta_mu_x <- beta_mu_x
  pieces <- list()
  if ('beta' %in% family) {
    beta_rows <- base
    beta_rows$family <- 'beta'
    beta_rows$trial_min <- NA_integer_
    beta_rows$trial_max <- NA_integer_
    pieces$beta <- beta_rows
  }
  if ('beta_binomial' %in% family) {
    trial_bands <- data.frame(trial_min = trial_min, trial_max = trial_max)
    beta_binomial_rows <- merge(base, trial_bands, all = TRUE, sort = FALSE)
    beta_binomial_rows$family <- 'beta_binomial'
    pieces$beta_binomial <- beta_binomial_rows
  }
  out <- do.call(rbind, pieces)
  row.names(out) <- NULL
  out[c('family', 'n', 'trial_min', 'trial_max', 'beta_mu_intercept',
        'beta_mu_x', 'beta_sigma_intercept', 'beta_sigma_z', 'rho_xz')]
}

phase18_dgp_proportion_fe <- function(
  n,
  family = c('beta', 'beta_binomial'),
  beta_mu = c('(Intercept)' = -0.20, x = 0.60),
  beta_sigma = c('(Intercept)' = -0.90, z = 0.25),
  rho_xz = 0,
  trial_min = 8L,
  trial_max = 12L,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n)) stop('`n` must be a positive whole number.', call. = FALSE)
  phase18_prop_fe_count(n, 'n')
  assert_positive_whole_number(n, 'n')
  if (missing(family)) family <- 'beta'
  family <- phase18_proportion_fe_family(family)
  beta_mu <- phase18_prop_fe_pair(beta_mu, 'x', 'beta_mu')
  beta_sigma <- phase18_prop_fe_pair(beta_sigma, 'z', 'beta_sigma')
  phase18_prop_fe_numeric(rho_xz, 'rho_xz', TRUE)
  assert_phase18_correlation(rho_xz, 'rho_xz')
  phase18_prop_fe_metadata(cell_id, replicate, seed)
  # The registry uses a pair of missing trial bounds for continuous beta cells.
  missing_bound <- function(x) {
    is.numeric(x) && !is.object(x) && is.null(dim(x)) && length(x) == 1L && is.na(x) && !is.nan(x)
  }
  if (identical(family, 'beta_binomial') || !missing_bound(trial_min) || !missing_bound(trial_max)) {
    phase18_assert_trial_range(trial_min, trial_max)
  }
  draw <- function() {
    x <- stats::rnorm(n)
    z_noise <- stats::rnorm(n)
    z <- rho_xz * x + sqrt(1 - rho_xz^2) * z_noise
    eta_mu <- unname(beta_mu[['(Intercept)']] + beta_mu[['x']] * x)
    eta_sigma <- unname(beta_sigma[['(Intercept)']] + beta_sigma[['z']] * z)
    mu <- stats::plogis(eta_mu)
    sigma <- exp(eta_sigma)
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
    if (identical(family, 'beta')) {
      prop <- stats::rbeta(n, shape1 = alpha, shape2 = beta_shape)
      if (any(!is.finite(prop))) stop('Beta draws must be finite.', call. = FALSE)
      dat <- data.frame(
        prop = prop, x = x, z = z, eta_mu = eta_mu, eta_sigma = eta_sigma,
        mu = mu, sigma = sigma, phi = phi, alpha = alpha, beta_shape = beta_shape,
        family = family, cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
      )
    } else {
      # sample(k, ...) samples from 1:k, not the singleton range k:k.
      trials <- if (trial_min == trial_max) {
        rep.int(as.integer(trial_min), n)
      } else {
        sample(seq.int(trial_min, trial_max), n, replace = TRUE)
      }
      latent_p <- stats::rbeta(n, shape1 = alpha, shape2 = beta_shape)
      if (any(!is.finite(latent_p) | latent_p < 0 | latent_p > 1)) {
        stop('Latent beta probabilities must be finite and in [0, 1].', call. = FALSE)
      }
      success <- stats::rbinom(n, size = trials, prob = latent_p)
      failure <- trials - success
      dat <- data.frame(
        success = success, failure = failure, trials = trials,
        observed_prop = success / trials, latent_p = latent_p, x = x, z = z,
        eta_mu = eta_mu, eta_sigma = eta_sigma, mu = mu, sigma = sigma,
        phi = phi, alpha = alpha, beta_shape = beta_shape, family = family,
        cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
      )
    }
    attr(dat, 'truth') <- list(
      surface = 'proportion_fixed_effect', family = family, beta_mu = beta_mu,
      beta_sigma = beta_sigma, n = n, rho_xz = rho_xz,
      trial_min = if (identical(family, 'beta_binomial')) trial_min else NA_integer_,
      trial_max = if (identical(family, 'beta_binomial')) trial_max else NA_integer_
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_proportion_fe_family <- function(family, several.ok = FALSE) {
  choices <- c('beta', 'beta_binomial')
  if (!is.logical(several.ok) || length(several.ok) != 1L || !is.null(dim(several.ok)) || is.na(several.ok)) {
    stop('`several.ok` must be a single non-missing logical value.', call. = FALSE)
  }
  if (missing(family) || !is.character(family) || !is.null(dim(family)) ||
      !length(family) || anyNA(family) || any(!family %in% choices) ||
      (!several.ok && length(family) != 1L)) {
    stop('`family` must be ', if (several.ok) 'one or more of ' else 'one of ',
         paste(choices, collapse = ', '), '.', call. = FALSE)
  }
  unique(family)
}

phase18_assert_trial_range <- function(trial_min, trial_max) {
  valid <- function(x) {
    is.numeric(x) && !is.object(x) && is.null(dim(x)) && length(x) == 1L &&
      is.finite(x) && x >= 1 && x <= .Machine$integer.max && x == floor(x)
  }
  if (missing(trial_min) || missing(trial_max) || !valid(trial_min) ||
      !valid(trial_max) || trial_max < trial_min) {
    stop('`trial_min` and `trial_max` must define one positive integer range.', call. = FALSE)
  }
  invisible(TRUE)
}
