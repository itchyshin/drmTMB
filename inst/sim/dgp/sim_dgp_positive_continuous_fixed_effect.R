if (!exists('phase18_w13_num', mode = 'function', inherits = TRUE)) {
  (function(target_env) {
    guard <- 'phase18_wave13b_guards.R'
    local_path <- character()
    for (frame in rev(sys.frames())) {
      for (key in c('ofile', 'file')) {
        p <- tryCatch(frame[[key]], error = function(e) NULL)
        if (is.character(p) && length(p) == 1L && !is.na(p) && nzchar(p)) {
          local_path <- c(local_path, file.path(dirname(p), '..', 'R', guard))
        }
      }
    }
    paths <- c(local_path, file.path('inst', 'sim', 'R', guard),
      file.path('..', '..', 'inst', 'sim', 'R', guard),
      system.file('sim', 'R', guard, package = 'drmTMB'))
    found <- paths[file.exists(paths)]
    if (!length(found)) stop('Cannot locate ', guard, ' in the simulation source tree or installed drmTMB package.', call. = FALSE)
    sys.source(found[[1L]], envir = target_env)
  })(environment())
}

phase18_positive_continuous_fe_conditions <- function(
  family = c('lognormal', 'gamma'),
  n = c(180L, 480L),
  beta_mu_intercept = 0.20,
  beta_mu_x = 0.45,
  beta_sigma_intercept = c(-0.75, -0.45),
  beta_sigma_z = c(0, 0.25),
  rho_xz = c(0, 0.50)
) {
  family <- phase18_positive_continuous_fe_family(family, several.ok = TRUE)
  phase18_w13_int(n, 'n', TRUE)
  phase18_w13_num(beta_mu_intercept, 'beta_mu_intercept')
  phase18_w13_num(beta_mu_x, 'beta_mu_x')
  phase18_w13_num(beta_sigma_intercept, 'beta_sigma_intercept', NULL)
  phase18_w13_num(beta_sigma_z, 'beta_sigma_z', NULL)
  phase18_w13_rho(rho_xz, 'rho_xz', TRUE)
  base <- expand.grid(family = family, n = as.integer(n),
    beta_sigma_intercept = beta_sigma_intercept, beta_sigma_z = beta_sigma_z,
    rho_xz = rho_xz, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
  base$beta_mu_intercept <- beta_mu_intercept
  base$beta_mu_x <- beta_mu_x
  base[c('family', 'n', 'beta_mu_intercept', 'beta_mu_x', 'beta_sigma_intercept', 'beta_sigma_z', 'rho_xz')]
}

phase18_dgp_positive_continuous_fe <- function(
  n,
  family = c('lognormal', 'gamma'),
  beta_mu = c('(Intercept)' = 0.20, x = 0.45),
  beta_sigma = c('(Intercept)' = -0.75, z = 0.25),
  rho_xz = 0,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_w13_int(n, 'n')
  if (missing(family)) family <- 'lognormal'
  family <- phase18_positive_continuous_fe_family(family)
  beta_mu <- phase18_w13_beta(beta_mu, c('(Intercept)', 'x'), 'beta_mu')
  beta_sigma <- phase18_w13_beta(beta_sigma, c('(Intercept)', 'z'), 'beta_sigma')
  phase18_w13_rho(rho_xz, 'rho_xz')
  phase18_w13_metadata(cell_id, replicate, seed)
  draw <- function() {
    x <- stats::rnorm(n)
    z_noise <- stats::rnorm(n)
    z <- rho_xz * x + sqrt(1 - rho_xz^2) * z_noise
    eta_mu <- unname(beta_mu[['(Intercept)']] + beta_mu[['x']] * x)
    eta_sigma <- unname(beta_sigma[['(Intercept)']] + beta_sigma[['z']] * z)
    phase18_w13_num(eta_mu, 'eta_mu', n)
    phase18_w13_num(eta_sigma, 'eta_sigma', n)
    sigma <- exp(eta_sigma)
    phase18_w13_positive(sigma, 'sigma')
    if (identical(family, 'lognormal')) {
      mu <- eta_mu
      response_mean <- exp(mu + 0.5 * sigma^2)
      phase18_w13_positive(response_mean, 'response_mean')
      y <- stats::rlnorm(n, meanlog = mu, sdlog = sigma)
    } else {
      mu <- exp(eta_mu)
      shape <- 1 / sigma^2
      scale <- mu * sigma^2
      phase18_w13_positive(mu, 'mu')
      phase18_w13_positive(shape, 'shape')
      phase18_w13_positive(scale, 'scale')
      response_mean <- mu
      y <- stats::rgamma(n, shape = shape, scale = scale)
    }
    phase18_w13_positive(y, 'y')
    dat <- data.frame(y = y, x = x, z = z, eta_mu = eta_mu, eta_sigma = eta_sigma,
      mu = mu, sigma = sigma, response_mean = response_mean, family = family,
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE)
    attr(dat, 'truth') <- list(surface = 'positive_continuous_fixed_effect', family = family,
      beta_mu = beta_mu, beta_sigma = beta_sigma, n = n, rho_xz = rho_xz)
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_positive_continuous_fe_family <- function(family, several.ok = FALSE) {
  phase18_w13_flag(several.ok, 'several.ok')
  choices <- c('lognormal', 'gamma')
  phase18_w13_text(family, 'family', several.ok)
  if (any(!family %in% choices)) stop('`family` must be ', if (several.ok) 'one or more of ' else 'one of ', paste(choices, collapse = ', '), '.', call. = FALSE)
  unique(unname(family))
}
