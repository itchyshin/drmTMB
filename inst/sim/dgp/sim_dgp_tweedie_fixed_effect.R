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

phase18_tweedie_fe_conditions <- function(
  n = c(260L, 520L),
  zero_regime = c('low', 'high'),
  rho_xz = c(0, 0.40)
) {
  phase18_w13_int(n, 'n', TRUE)
  phase18_w13_rho(rho_xz, 'rho_xz', TRUE)
  zero_regime <- phase18_tweedie_fe_zero_regime(zero_regime, several.ok = TRUE)
  regimes <- phase18_tweedie_fe_regime_table()
  regimes <- regimes[match(zero_regime, regimes$zero_regime), , drop = FALSE]
  base <- expand.grid(n = as.integer(n), zero_regime = zero_regime, rho_xz = rho_xz,
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
  out <- merge(base, regimes, by = 'zero_regime', sort = FALSE)
  out[c('n', 'zero_regime', 'target_zero_fraction', 'beta_mu_intercept', 'beta_mu_x',
    'beta_sigma_intercept', 'beta_sigma_z', 'power', 'rho_xz')]
}

phase18_dgp_tweedie_fe <- function(
  n,
  beta_mu = c('(Intercept)' = 0.25, x = 0.35),
  beta_sigma = c('(Intercept)' = -0.65, z = 0.15),
  power = 1.30,
  rho_xz = 0,
  target_zero_fraction = NA_real_,
  zero_regime = NA_character_,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_w13_int(n, 'n')
  beta_mu <- phase18_w13_beta(beta_mu, c('(Intercept)', 'x'), 'beta_mu')
  beta_sigma <- phase18_w13_beta(beta_sigma, c('(Intercept)', 'z'), 'beta_sigma')
  phase18_assert_tweedie_power(power, 'power')
  phase18_w13_rho(rho_xz, 'rho_xz')
  phase18_w13_fraction(target_zero_fraction)
  phase18_w13_regime(zero_regime)
  phase18_w13_metadata(cell_id, replicate, seed)
  baseline <- exp(beta_sigma[['(Intercept)']])
  phase18_w13_positive(baseline, 'sigma_baseline')
  draw <- function() {
    x <- stats::rnorm(n)
    z_noise <- stats::rnorm(n)
    z <- rho_xz * x + sqrt(1 - rho_xz^2) * z_noise
    eta_mu <- unname(beta_mu[['(Intercept)']] + beta_mu[['x']] * x)
    eta_sigma <- unname(beta_sigma[['(Intercept)']] + beta_sigma[['z']] * z)
    mu <- exp(eta_mu)
    sigma <- exp(eta_sigma)
    phi <- sigma^2
    phase18_w13_positive(mu, 'mu')
    phase18_w13_positive(sigma, 'sigma')
    phase18_w13_positive(phi, 'phi')
    phase18_w13_positive(mu^(2 - power) / (phi * (2 - power)), 'Tweedie Poisson rate')
    phase18_w13_positive(phi * (power - 1) * mu^(power - 1), 'Tweedie gamma scale')
    y <- utils::getFromNamespace('rtweedie_compound', 'drmTMB')(n, mu = mu, phi = phi, power = power)
    phase18_w13_num(y, 'y', n)
    if (any(y < 0)) stop('`y` must be non-negative.', call. = FALSE)
    dat <- data.frame(y = y, x = x, z = z, eta_mu = eta_mu, eta_sigma = eta_sigma,
      mu = mu, sigma = sigma, phi = phi, nu = power, response_mean = mu,
      target_zero_fraction = target_zero_fraction, observed_zero_fraction = mean(y == 0),
      zero_regime = zero_regime, cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE)
    attr(dat, 'truth') <- list(surface = 'tweedie_fixed_effect', beta_mu = beta_mu,
      beta_sigma = beta_sigma, beta_nu = c('(Intercept)' = unname(stats::qlogis(power - 1))),
      power = power, n = n, rho_xz = rho_xz, target_zero_fraction = target_zero_fraction,
      zero_regime = zero_regime, sigma_baseline = baseline)
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_tweedie_fe_regime_table <- function() {
  data.frame(zero_regime = c('low', 'high'), target_zero_fraction = c(0.03, 0.25),
    beta_mu_intercept = c(0.25, -0.65), beta_mu_x = c(0.35, 0.30),
    beta_sigma_intercept = c(-0.65, 0.20), beta_sigma_z = c(0.15, 0.12),
    power = c(1.30, 1.55), stringsAsFactors = FALSE)
}

phase18_tweedie_fe_zero_regime <- function(zero_regime, several.ok = FALSE) {
  phase18_w13_flag(several.ok, 'several.ok')
  choices <- phase18_tweedie_fe_regime_table()$zero_regime
  phase18_w13_text(zero_regime, 'zero_regime', several.ok)
  if (any(!zero_regime %in% choices)) stop('`zero_regime` must be ', if (several.ok) 'one or more of ' else 'one of ', paste(choices, collapse = ', '), '.', call. = FALSE)
  unique(unname(zero_regime))
}

phase18_assert_tweedie_power <- function(power, name) {
  phase18_w13_text(name, 'name')
  if (!typeof(power) %in% c('integer', 'double') || is.object(power) || !is.null(dim(power)) ||
      length(power) != 1L || !is.finite(power) || power <= 1 || power >= 2) {
    stop('`', name, '` must be one finite Tweedie power in (1, 2).', call. = FALSE)
  }
  phase18_w13_names(power, name)
  invisible(power)
}
