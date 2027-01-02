phase18_nbinom2_mu_re_check <- function(x, label, count = FALSE, positive = FALSE, scalar = FALSE, keys = NULL) {
  if (!typeof(x) %in% c('integer', 'double') || is.object(x) || !is.null(dim(x)) || !length(x) || (scalar && length(x) != 1L) || any(!is.finite(x))) stop('`', label, '` must contain finite numeric values.', call. = FALSE)
  if (count && any(x < 1 | x != floor(x) | x > .Machine$integer.max)) stop('`', label, '` must contain positive whole numbers.', call. = FALSE)
  if (positive && any(x <= 0)) stop('`', label, '` values must be positive.', call. = FALSE)
  if (!is.null(keys)) {
    if (length(x) != length(keys) || anyDuplicated(names(x)) || !setequal(names(x), keys)) stop('Invalid parameter names for `', label, '`.', call. = FALSE)
    x <- x[keys]
  }
  x
}

phase18_nbinom2_mu_re_conditions <- function(
  n_group = c(36L, 48L),
  n_per_group = c(9L, 12L),
  sd_intercept = 0.40,
  sd_x = 0.28,
  beta_mu_intercept = 0.30,
  beta_mu_x = -0.22,
  beta_sigma_intercept = -0.75,
  beta_sigma_z = 0.15
) {
  check <- phase18_nbinom2_mu_re_check
  args <- list(n_group = n_group, n_per_group = n_per_group, sd_intercept = sd_intercept, sd_x = sd_x, beta_mu_intercept = beta_mu_intercept, beta_mu_x = beta_mu_x, beta_sigma_intercept = beta_sigma_intercept, beta_sigma_z = beta_sigma_z)
  for (key in names(args)) check(args[[key]], key, count = startsWith(key, 'n_'), positive = startsWith(key, 'sd_'))
  if (as.double(max(n_group)) * max(n_per_group) > .Machine$integer.max || prod(lengths(args)) > .Machine$integer.max) stop('Condition dimensions are too large.', call. = FALSE)
  args$n_group <- as.integer(n_group)
  args$n_per_group <- as.integer(n_per_group)
  expand.grid(args, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
}

phase18_dgp_nbinom2_mu_re <- function(
  n_group,
  n_per_group,
  beta_mu = c('(Intercept)' = 0.30, x = -0.22),
  beta_sigma = c('(Intercept)' = -0.75, z = 0.15),
  sd = c('(Intercept)' = 0.40, x = 0.28),
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  check <- phase18_nbinom2_mu_re_check
  check(n_group, 'n_group', count = TRUE, scalar = TRUE)
  check(n_per_group, 'n_per_group', count = TRUE, scalar = TRUE)
  if (as.double(n_group) * n_per_group > .Machine$integer.max) stop('Sample size is too large.', call. = FALSE)
  if (!is.null(seed)) {
    check(seed, 'seed', scalar = TRUE)
    if (seed < 0 || seed != floor(seed) || seed > .Machine$integer.max) stop('`seed` must be a non-negative whole number.', call. = FALSE)
  }
  if (!is.character(cell_id) || is.object(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(trimws(cell_id)))) stop('Invalid `cell_id`.', call. = FALSE)
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_)) check(replicate, 'replicate', count = TRUE, scalar = TRUE)
  keys <- c('(Intercept)', 'x')
  beta_mu <- check(beta_mu, 'beta_mu', keys = keys)
  beta_sigma <- check(beta_sigma, 'beta_sigma', keys = c('(Intercept)', 'z'))
  sd <- check(sd, 'sd', positive = TRUE, keys = keys)
  draw <- function() {
    n <- n_group * n_per_group
    id <- factor(rep(seq_len(n_group), each = n_per_group))
    x <- rep(seq(-1, 1, length.out = n_per_group), times = n_group)
    z <- rep(seq(-0.8, 0.8, length.out = n_per_group), times = n_group)
    b0 <- stats::rnorm(n_group, sd = sd[['(Intercept)']])
    bx <- stats::rnorm(n_group, sd = sd[['x']])
    eta_mu <- unname(beta_mu[['(Intercept)']] + beta_mu[['x']] * x + b0[id] + bx[id] * x)
    eta_sigma <- unname(beta_sigma[['(Intercept)']] + beta_sigma[['z']] * z)
    mu <- check(exp(eta_mu), 'mu', positive = TRUE)
    sigma <- check(exp(eta_sigma), 'sigma', positive = TRUE)
    size <- check(1 / sigma^2, 'size', positive = TRUE)
    count <- stats::rnbinom(n, size = size, mu = mu)
    if (any(!is.finite(count) | count > .Machine$integer.max)) stop('Invalid simulated counts.', call. = FALSE)
    dat <- data.frame(count = as.integer(count), x = x, z = z, id = id, eta_mu = eta_mu, mu = mu, sigma = sigma, cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE)
    attr(dat, 'truth') <- list(surface = 'nbinom2_mu_random_effect', beta_mu = beta_mu, beta_sigma = beta_sigma, sd = stats::setNames(sd, c('(1 | id)', '(0 + x | id)')), n_group = n_group, n_per_group = n_per_group)
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}
