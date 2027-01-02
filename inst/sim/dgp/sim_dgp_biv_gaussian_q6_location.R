phase18_q6_check_numeric <- function(x, name) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) || any(!is.finite(x))) {
    stop('`', name, '` must be a non-empty finite numeric vector.', call. = FALSE)
  }
  invisible(x)
}

phase18_q6_check_count <- function(x, name, scalar = FALSE) {
  phase18_q6_check_numeric(x, name)
  if ((scalar && length(x) != 1L) || any(x < 2 | x != floor(x) | x > .Machine$integer.max)) {
    stop('`', name, '` must contain positive whole numbers of at least 2',
         if (scalar) ' (one value only)' else '', '.', call. = FALSE)
  }
  invisible(x)
}

phase18_q6_check_correlation <- function(x, name, scalar = FALSE) {
  phase18_q6_check_numeric(x, name)
  if ((scalar && length(x) != 1L) || any(abs(x) >= 1)) {
    stop('`', name, '` must be strictly between -1 and 1 (absolute value below 1)',
         if (scalar) ' (one value only)' else '', '.', call. = FALSE)
  }
  invisible(x)
}

phase18_q6_check_pd <- function(x, name) {
  valid <- is.matrix(x) && is.numeric(x) && nrow(x) == 6L && ncol(x) == 6L &&
    all(is.finite(x)) && isSymmetric(unname(x), tol = 0)
  root <- if (valid) tryCatch(chol(x), error = function(e) NULL) else NULL
  if (is.null(root) || any(!is.finite(root)) || any(diag(root) <= 0)) {
    stop('`', name, '` must define a finite symmetric positive-definite q=6 matrix.', call. = FALSE)
  }
  root
}

phase18_q6_check_draw_args <- function(n_id, n_each, seed, cell_id, replicate) {
  phase18_q6_check_count(n_id, 'n_id', TRUE)
  phase18_q6_check_count(n_each, 'n_each', TRUE)
  if (as.double(n_id) * n_each > .Machine$integer.max || as.double(n_id) * 6 > .Machine$integer.max) {
    stop('`n_id` and `n_each` produce an unsupported simulation size.', call. = FALSE)
  }
  if (!is.null(seed)) {
    phase18_q6_check_numeric(seed, 'seed')
    if (length(seed) != 1L || seed < 1 || seed != trunc(seed) || seed > .Machine$integer.max) {
      stop('`seed` must be NULL or a single positive whole number within the integer range.', call. = FALSE)
    }
  }
  if (length(cell_id) != 1L || !is.null(dim(cell_id)) ||
      !(is.character(cell_id) || identical(cell_id, NA))) {
    stop('`cell_id` must be a single character value or NA.', call. = FALSE)
  }
  if (length(replicate) != 1L || !is.null(dim(replicate)) ||
      !(identical(replicate, NA) || (is.numeric(replicate) && !is.nan(replicate) &&
        (is.na(replicate) || (is.finite(replicate) && replicate == trunc(replicate) &&
          abs(replicate) <= .Machine$integer.max))))) {
    stop('`replicate` must be a single integer-like value or NA.', call. = FALSE)
  }
  invisible(NULL)
}

phase18_biv_gaussian_q6_location_conditions <- function(
  n_id = c(72L),
  n_each = c(5L),
  beta_mu1_intercept = 0.12,
  beta_mu1_x = 0.38,
  beta_mu1_z = -0.24,
  beta_mu2_intercept = -0.16,
  beta_mu2_x = -0.30,
  beta_mu2_z = 0.22,
  sigma1 = 0.36,
  sigma2 = 0.43,
  sd_mu1_intercept = 0.30,
  sd_mu1_x = 0.10,
  sd_mu1_z = 0.08,
  sd_mu2_intercept = 0.32,
  sd_mu2_x = 0.10,
  sd_mu2_z = 0.08,
  cor_mu1_intercept_mu1_x = 0.02,
  cor_mu1_intercept_mu1_z = 0.02,
  cor_mu1_intercept_mu2_intercept = 0.04,
  cor_mu1_intercept_mu2_x = 0,
  cor_mu1_intercept_mu2_z = 0,
  cor_mu1_x_mu1_z = 0.02,
  cor_mu1_x_mu2_intercept = 0,
  cor_mu1_x_mu2_x = 0.03,
  cor_mu1_x_mu2_z = 0,
  cor_mu1_z_mu2_intercept = 0,
  cor_mu1_z_mu2_x = 0,
  cor_mu1_z_mu2_z = 0.03,
  cor_mu2_intercept_mu2_x = 0.02,
  cor_mu2_intercept_mu2_z = 0.02,
  cor_mu2_x_mu2_z = 0.02,
  residual_rho = 0.05
) {
  args <- mget(names(formals(sys.function())), envir = environment(), inherits = FALSE)
  phase18_q6_check_count(n_id, 'n_id')
  phase18_q6_check_count(n_each, 'n_each')
  if (as.double(max(n_id)) * max(n_each) > .Machine$integer.max ||
      as.double(max(n_id)) * 6 > .Machine$integer.max ||
      as.double(length(n_id)) * length(n_each) > .Machine$integer.max) {
    stop('`n_id` and `n_each` produce an unsupported simulation or grid size.', call. = FALSE)
  }
  conditions <- expand.grid(
    n_id = as.integer(n_id), n_each = as.integer(n_each),
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  for (name in names(args)[-(1:2)]) {
    value <- args[[name]]
    phase18_q6_check_numeric(value, name)
    if (nrow(conditions) %% length(value) != 0L) {
      stop('`', name, '` length must divide the number of condition rows.', call. = FALSE)
    }
    if ((name %in% c('sigma1', 'sigma2') || startsWith(name, 'sd_')) && any(value <= 0)) {
      stop('`', name, '` values must be positive.', call. = FALSE)
    }
    if (startsWith(name, 'cor_') || name == 'residual_rho') {
      phase18_q6_check_correlation(value, name)
    }
    conditions[[name]] <- value
  }
  cor_fields <- grep('^cor_', names(conditions), value = TRUE)
  sd_fields <- grep('^sd_', names(conditions), value = TRUE)
  for (i in seq_len(nrow(conditions))) {
    cor_mu <- unname(unlist(conditions[i, cor_fields, drop = FALSE], use.names = FALSE))
    sd_mu <- unname(unlist(conditions[i, sd_fields, drop = FALSE], use.names = FALSE))
    corr <- phase18_biv_gaussian_q6_location_cor_matrix(cor_mu)
    phase18_q6_check_pd(corr * outer(sd_mu, sd_mu), 'sd_mu covariance')
  }
  conditions
}

phase18_biv_gaussian_q6_location_sd_names <- function() {
  c(
    'mu1:(1 + x + z | p | id):(Intercept)',
    'mu1:(1 + x + z | p | id):x',
    'mu1:(1 + x + z | p | id):z',
    'mu2:(1 + x + z | p | id):(Intercept)',
    'mu2:(1 + x + z | p | id):x',
    'mu2:(1 + x + z | p | id):z'
  )
}

phase18_biv_gaussian_q6_location_cor_names <- function() {
  c(
    'cor(mu1:(Intercept),mu1:x | p | id)',
    'cor(mu1:(Intercept),mu1:z | p | id)',
    'cor(mu1:(Intercept),mu2:(Intercept) | p | id)',
    'cor(mu1:(Intercept),mu2:x | p | id)',
    'cor(mu1:(Intercept),mu2:z | p | id)',
    'cor(mu1:x,mu1:z | p | id)',
    'cor(mu1:x,mu2:(Intercept) | p | id)',
    'cor(mu1:x,mu2:x | p | id)',
    'cor(mu1:x,mu2:z | p | id)',
    'cor(mu1:z,mu2:(Intercept) | p | id)',
    'cor(mu1:z,mu2:x | p | id)',
    'cor(mu1:z,mu2:z | p | id)',
    'cor(mu2:(Intercept),mu2:x | p | id)',
    'cor(mu2:(Intercept),mu2:z | p | id)',
    'cor(mu2:x,mu2:z | p | id)'
  )
}

phase18_biv_gaussian_q6_named_vector <- function(
  x,
  expected,
  name
) {
  if (!is.numeric(x) || !is.null(dim(x)) || length(x) != length(expected) || any(!is.finite(x))) {
    stop('`', name, '` must be a finite numeric vector of length ', length(expected), '.', call. = FALSE)
  }
  current <- names(x)
  if (is.null(current) || (!anyNA(current) && all(!nzchar(current)))) {
    names(x) <- expected
    return(x)
  }
  if (anyNA(current) || any(!nzchar(current)) || anyDuplicated(current) || !setequal(current, expected)) {
    stop('`', name, '` must be unnamed or named with ', paste(expected, collapse = ', '), '.', call. = FALSE)
  }
  x[expected]
}

phase18_biv_gaussian_q6_location_cor_matrix <- function(cor_mu) {
  cor_mu <- phase18_biv_gaussian_q6_named_vector(
    cor_mu, phase18_biv_gaussian_q6_location_cor_names(), 'cor_mu'
  )
  phase18_q6_check_correlation(cor_mu, 'cor_mu')
  corr <- diag(6L)
  corr[lower.tri(corr)] <- unname(cor_mu)
  corr <- corr + t(corr) - diag(6L)
  phase18_q6_check_pd(corr, 'cor_mu')
  corr
}

phase18_dgp_biv_gaussian_q6_location <- function(
  n_id,
  n_each,
  beta_mu1 = c('(Intercept)' = 0.12, x = 0.38, z = -0.24),
  beta_mu2 = c('(Intercept)' = -0.16, x = -0.30, z = 0.22),
  sigma = c(sigma1 = 0.36, sigma2 = 0.43),
  sd_mu = c(
    'mu1:(1 + x + z | p | id):(Intercept)' = 0.30,
    'mu1:(1 + x + z | p | id):x' = 0.10,
    'mu1:(1 + x + z | p | id):z' = 0.08,
    'mu2:(1 + x + z | p | id):(Intercept)' = 0.32,
    'mu2:(1 + x + z | p | id):x' = 0.10,
    'mu2:(1 + x + z | p | id):z' = 0.08
  ),
  cor_mu = c(
    'cor(mu1:(Intercept),mu1:x | p | id)' = 0.02,
    'cor(mu1:(Intercept),mu1:z | p | id)' = 0.02,
    'cor(mu1:(Intercept),mu2:(Intercept) | p | id)' = 0.04,
    'cor(mu1:(Intercept),mu2:x | p | id)' = 0,
    'cor(mu1:(Intercept),mu2:z | p | id)' = 0,
    'cor(mu1:x,mu1:z | p | id)' = 0.02,
    'cor(mu1:x,mu2:(Intercept) | p | id)' = 0,
    'cor(mu1:x,mu2:x | p | id)' = 0.03,
    'cor(mu1:x,mu2:z | p | id)' = 0,
    'cor(mu1:z,mu2:(Intercept) | p | id)' = 0,
    'cor(mu1:z,mu2:x | p | id)' = 0,
    'cor(mu1:z,mu2:z | p | id)' = 0.03,
    'cor(mu2:(Intercept),mu2:x | p | id)' = 0.02,
    'cor(mu2:(Intercept),mu2:z | p | id)' = 0.02,
    'cor(mu2:x,mu2:z | p | id)' = 0.02
  ),
  residual_rho = 0.05,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_id) || missing(n_each)) {
    stop('`n_id` and `n_each` are required.', call. = FALSE)
  }
  phase18_q6_check_draw_args(n_id, n_each, seed, cell_id, replicate)
  beta_mu1 <- phase18_biv_gaussian_q6_named_vector(beta_mu1, c('(Intercept)', 'x', 'z'), 'beta_mu1')
  beta_mu2 <- phase18_biv_gaussian_q6_named_vector(beta_mu2, c('(Intercept)', 'x', 'z'), 'beta_mu2')
  sigma <- phase18_biv_gaussian_q6_named_vector(sigma, c('sigma1', 'sigma2'), 'sigma')
  if (any(sigma <= 0)) stop('`sigma` values must be positive.', call. = FALSE)
  sd_mu <- phase18_biv_gaussian_q6_named_vector(
    sd_mu, phase18_biv_gaussian_q6_location_sd_names(), 'sd_mu'
  )
  if (any(sd_mu <= 0)) stop('`sd_mu` values must be positive.', call. = FALSE)
  cor_mu <- phase18_biv_gaussian_q6_named_vector(
    cor_mu, phase18_biv_gaussian_q6_location_cor_names(), 'cor_mu'
  )
  phase18_q6_check_correlation(residual_rho, 'residual_rho', TRUE)
  corr <- phase18_biv_gaussian_q6_location_cor_matrix(cor_mu)
  phase18_q6_check_pd(corr * outer(sd_mu, sd_mu), 'sd_mu covariance')
  root <- phase18_q6_check_pd(corr, 'cor_mu')

  draw <- function() {
    id <- factor(rep(seq_len(n_id), each = n_each))
    n <- length(id)
    x_base <- seq(-1, 1, length.out = n_each)
    x <- rep(x_base, times = n_id)
    z <- rep(x_base^2 - mean(x_base^2), times = n_id)
    random_normal <- matrix(stats::rnorm(n_id * 6L), n_id, 6L)
    b <- sweep(random_normal %*% root, 2L, sd_mu, `*`)
    if (any(!is.finite(b))) stop('Non-finite simulated random effects.', call. = FALSE)
    e1 <- stats::rnorm(n)
    e2 <- residual_rho * e1 + sqrt(1 - residual_rho^2) * stats::rnorm(n)
    mu1 <- unname(
      beta_mu1[['(Intercept)']] + beta_mu1[['x']] * x + beta_mu1[['z']] * z +
        b[id, 1L] + b[id, 2L] * x + b[id, 3L] * z
    )
    mu2 <- unname(
      beta_mu2[['(Intercept)']] + beta_mu2[['x']] * x + beta_mu2[['z']] * z +
        b[id, 4L] + b[id, 5L] * x + b[id, 6L] * z
    )
    dat <- data.frame(
      y1 = mu1 + sigma[['sigma1']] * e1,
      y2 = mu2 + sigma[['sigma2']] * e2,
      x = x, z = z, id = id, mu1 = mu1, mu2 = mu2,
      sigma1 = sigma[['sigma1']], sigma2 = sigma[['sigma2']],
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    fields <- c('y1', 'y2', 'x', 'z', 'mu1', 'mu2', 'sigma1', 'sigma2')
    if (!all(vapply(dat[fields], function(x) all(is.finite(x)), logical(1L)))) {
      stop('Non-finite simulated values in the q6 location DGP.', call. = FALSE)
    }
    attr(dat, 'truth') <- list(
      surface = 'biv_gaussian_q6_location', beta_mu1 = beta_mu1, beta_mu2 = beta_mu2,
      sigma = sigma, sd_mu = sd_mu, cor_mu = cor_mu,
      residual_rho = c(rho12 = unname(residual_rho)), n_id = n_id, n_each = n_each
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}
