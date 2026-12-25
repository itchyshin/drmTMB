phase18_q8_check_numeric <- function(x, name) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) || any(!is.finite(x))) {
    stop('`', name, '` must be a non-empty finite numeric vector.', call. = FALSE)
  }
  invisible(x)
}

phase18_q8_check_count <- function(x, name, scalar = FALSE) {
  phase18_q8_check_numeric(x, name)
  if ((scalar && length(x) != 1L) || any(x < 2 | x != floor(x) | x > .Machine$integer.max)) {
    stop('`', name, '` must contain positive whole numbers of at least 2',
         if (scalar) ' (one value only)' else '', '.', call. = FALSE)
  }
  invisible(x)
}

phase18_q8_check_correlation <- function(x, name, scalar = FALSE) {
  phase18_q8_check_numeric(x, name)
  if ((scalar && length(x) != 1L) || any(abs(x) >= 1)) {
    stop('`', name, '` must be strictly between -1 and 1 (absolute value below 1)',
         if (scalar) ' (one value only)' else '', '.', call. = FALSE)
  }
  invisible(x)
}

phase18_q8_check_pd <- function(x, name) {
  valid <- is.matrix(x) && is.numeric(x) && nrow(x) == 8L && ncol(x) == 8L &&
    all(is.finite(x)) && isSymmetric(unname(x), tol = 0)
  root <- if (valid) tryCatch(chol(x), error = function(e) NULL) else NULL
  if (is.null(root) || any(!is.finite(root)) || any(diag(root) <= 0)) {
    stop('`', name, '` must define a finite symmetric positive-definite q=8 matrix.', call. = FALSE)
  }
  root
}

phase18_q8_check_draw_args <- function(n_id, n_each, seed, cell_id, replicate) {
  phase18_q8_check_count(n_id, 'n_id', TRUE)
  phase18_q8_check_count(n_each, 'n_each', TRUE)
  if (as.double(n_id) * n_each > .Machine$integer.max || as.double(n_id) * 8 > .Machine$integer.max) {
    stop('`n_id` and `n_each` produce an unsupported simulation size.', call. = FALSE)
  }
  if (!is.null(seed)) {
    phase18_q8_check_numeric(seed, 'seed')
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

phase18_biv_gaussian_q8_endpoint_conditions <- function(
  n_id = c(48L),
  n_each = c(10L),
  beta_mu1_intercept = 0.12,
  beta_mu1_x = 0.28,
  beta_mu2_intercept = -0.10,
  beta_mu2_x = -0.22,
  sigma1 = 0.42,
  sigma2 = 0.48,
  beta_sigma1_x = 0.05,
  beta_sigma2_x = -0.04,
  sd_mu1_intercept = 0.34,
  sd_mu1_x = 0.16,
  sd_mu2_intercept = 0.36,
  sd_mu2_x = 0.15,
  sd_sigma1_intercept = 0.16,
  sd_sigma1_x = 0.07,
  sd_sigma2_intercept = 0.17,
  sd_sigma2_x = 0.06,
  cor_base = 0.02,
  cor_mu_intercept = 0.12,
  cor_mu_x = 0.10,
  cor_sigma_intercept = 0.09,
  cor_sigma_x = 0.08,
  cor_mu1_sigma1_intercept = -0.06,
  cor_mu1_sigma1_x = 0.05,
  residual_rho = 0.08
) {
  args <- mget(names(formals(sys.function())), envir = environment(), inherits = FALSE)
  phase18_q8_check_count(n_id, 'n_id')
  phase18_q8_check_count(n_each, 'n_each')
  if (as.double(max(n_id)) * max(n_each) > .Machine$integer.max ||
      as.double(max(n_id)) * 8 > .Machine$integer.max ||
      as.double(length(n_id)) * length(n_each) > .Machine$integer.max) {
    stop('`n_id` and `n_each` produce an unsupported simulation or grid size.', call. = FALSE)
  }
  conditions <- expand.grid(
    n_id = as.integer(n_id), n_each = as.integer(n_each),
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  for (name in names(args)[-(1:2)]) {
    value <- args[[name]]
    phase18_q8_check_numeric(value, name)
    if (nrow(conditions) %% length(value) != 0L) {
      stop('`', name, '` length must divide the number of condition rows.', call. = FALSE)
    }
    if ((name %in% c('sigma1', 'sigma2') || startsWith(name, 'sd_')) && any(value <= 0)) {
      stop('`', name, '` values must be positive.', call. = FALSE)
    }
    if (startsWith(name, 'cor_') || name == 'residual_rho') {
      phase18_q8_check_correlation(value, name)
    }
    conditions[[name]] <- value
  }
  cor_fields <- grep('^cor_', names(conditions), value = TRUE)
  sd_fields <- grep('^sd_', names(conditions), value = TRUE)
  for (i in seq_len(nrow(conditions))) {
    correlations <- do.call(phase18_biv_gaussian_q8_endpoint_correlations,
                            as.list(conditions[i, cor_fields, drop = FALSE]))
    sd_all <- unname(unlist(conditions[i, sd_fields, drop = FALSE], use.names = FALSE))
    corr <- phase18_biv_gaussian_q8_endpoint_cor_matrix(correlations)
    phase18_q8_check_pd(corr * outer(sd_all, sd_all), 'random-effect covariance')
  }
  conditions
}

phase18_biv_gaussian_q8_endpoint_sd_mu_names <- function() {
  c(
    'mu1:(1 + x | p | id):(Intercept)',
    'mu1:(1 + x | p | id):x',
    'mu2:(1 + x | p | id):(Intercept)',
    'mu2:(1 + x | p | id):x'
  )
}

phase18_biv_gaussian_q8_endpoint_sd_sigma_names <- function() {
  c(
    'sigma1:(1 + x | p | id):(Intercept)',
    'sigma1:(1 + x | p | id):x',
    'sigma2:(1 + x | p | id):(Intercept)',
    'sigma2:(1 + x | p | id):x'
  )
}

phase18_biv_gaussian_q8_endpoint_member_dpars <- function() {
  c('mu1', 'mu1', 'mu2', 'mu2', 'sigma1', 'sigma1', 'sigma2', 'sigma2')
}

phase18_biv_gaussian_q8_endpoint_member_coefs <- function() {
  rep(c('(Intercept)', 'x'), times = 4L)
}

phase18_biv_gaussian_q8_endpoint_cor_label <- function(
  from_dpar,
  from_coef,
  to_dpar,
  to_coef
) {
  paste0('cor(', from_dpar, ':', from_coef, ',', to_dpar, ':', to_coef, ' | p | id)')
}

phase18_biv_gaussian_q8_endpoint_cor_names <- function() {
  dpar <- phase18_biv_gaussian_q8_endpoint_member_dpars()
  coef <- phase18_biv_gaussian_q8_endpoint_member_coefs()
  pairs <- utils::combn(seq_along(dpar), 2L)
  vapply(
    seq_len(ncol(pairs)),
    function(j) {
      pair <- pairs[, j]
      phase18_biv_gaussian_q8_endpoint_cor_label(
        dpar[[pair[[1L]]]],
        coef[[pair[[1L]]]],
        dpar[[pair[[2L]]]],
        coef[[pair[[2L]]]]
      )
    },
    character(1L)
  )
}

phase18_biv_gaussian_q8_endpoint_named_vector <- function(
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

phase18_biv_gaussian_q8_endpoint_correlations <- function(
  cor_base = 0.02,
  cor_mu_intercept = 0.12,
  cor_mu_x = 0.10,
  cor_sigma_intercept = 0.09,
  cor_sigma_x = 0.08,
  cor_mu1_sigma1_intercept = -0.06,
  cor_mu1_sigma1_x = 0.05
) {
  args <- mget(names(formals(sys.function())), envir = environment(), inherits = FALSE)
  for (name in names(args)) phase18_q8_check_correlation(args[[name]], name, TRUE)
  out <- stats::setNames(rep(unname(cor_base), 28L), phase18_biv_gaussian_q8_endpoint_cor_names())
  label <- phase18_biv_gaussian_q8_endpoint_cor_label
  out[[label('mu1', '(Intercept)', 'mu2', '(Intercept)')]] <- cor_mu_intercept
  out[[label('mu1', 'x', 'mu2', 'x')]] <- cor_mu_x
  out[[label('sigma1', '(Intercept)', 'sigma2', '(Intercept)')]] <- cor_sigma_intercept
  out[[label('sigma1', 'x', 'sigma2', 'x')]] <- cor_sigma_x
  out[[label('mu1', '(Intercept)', 'sigma1', '(Intercept)')]] <- cor_mu1_sigma1_intercept
  out[[label('mu1', 'x', 'sigma1', 'x')]] <- cor_mu1_sigma1_x
  out
}

phase18_biv_gaussian_q8_endpoint_cor_matrix <- function(cor_re_cov) {
  cor_re_cov <- phase18_biv_gaussian_q8_endpoint_named_vector(
    cor_re_cov, phase18_biv_gaussian_q8_endpoint_cor_names(), 'cor_re_cov'
  )
  phase18_q8_check_correlation(cor_re_cov, 'cor_re_cov')
  corr <- diag(8L)
  pairs <- utils::combn(seq_len(8L), 2L)
  for (j in seq_len(ncol(pairs))) {
    pair <- pairs[, j]
    corr[pair[[1L]], pair[[2L]]] <- cor_re_cov[[j]]
    corr[pair[[2L]], pair[[1L]]] <- cor_re_cov[[j]]
  }
  phase18_q8_check_pd(corr, 'cor_re_cov')
  corr
}

phase18_dgp_biv_gaussian_q8_endpoint <- function(
  n_id,
  n_each,
  beta_mu1 = c('(Intercept)' = 0.12, x = 0.28),
  beta_mu2 = c('(Intercept)' = -0.10, x = -0.22),
  beta_sigma1 = c('(Intercept)' = log(0.42), x = 0.05),
  beta_sigma2 = c('(Intercept)' = log(0.48), x = -0.04),
  sd_mu = c(
    'mu1:(1 + x | p | id):(Intercept)' = 0.34,
    'mu1:(1 + x | p | id):x' = 0.16,
    'mu2:(1 + x | p | id):(Intercept)' = 0.36,
    'mu2:(1 + x | p | id):x' = 0.15
  ),
  sd_sigma = c(
    'sigma1:(1 + x | p | id):(Intercept)' = 0.16,
    'sigma1:(1 + x | p | id):x' = 0.07,
    'sigma2:(1 + x | p | id):(Intercept)' = 0.17,
    'sigma2:(1 + x | p | id):x' = 0.06
  ),
  cor_re_cov = phase18_biv_gaussian_q8_endpoint_correlations(),
  residual_rho = 0.08,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_id) || missing(n_each)) {
    stop('`n_id` and `n_each` are required.', call. = FALSE)
  }
  phase18_q8_check_draw_args(n_id, n_each, seed, cell_id, replicate)
  fixed <- c('(Intercept)', 'x')
  beta_mu1 <- phase18_biv_gaussian_q8_endpoint_named_vector(beta_mu1, fixed, 'beta_mu1')
  beta_mu2 <- phase18_biv_gaussian_q8_endpoint_named_vector(beta_mu2, fixed, 'beta_mu2')
  beta_sigma1 <- phase18_biv_gaussian_q8_endpoint_named_vector(beta_sigma1, fixed, 'beta_sigma1')
  beta_sigma2 <- phase18_biv_gaussian_q8_endpoint_named_vector(beta_sigma2, fixed, 'beta_sigma2')
  baseline_sigma <- exp(c(beta_sigma1[['(Intercept)']], beta_sigma2[['(Intercept)']]))
  if (any(!is.finite(baseline_sigma)) || any(baseline_sigma <= 0)) {
    stop('`beta_sigma1` and `beta_sigma2` must define positive finite baseline sigma values.', call. = FALSE)
  }
  sd_mu <- phase18_biv_gaussian_q8_endpoint_named_vector(
    sd_mu, phase18_biv_gaussian_q8_endpoint_sd_mu_names(), 'sd_mu'
  )
  sd_sigma <- phase18_biv_gaussian_q8_endpoint_named_vector(
    sd_sigma, phase18_biv_gaussian_q8_endpoint_sd_sigma_names(), 'sd_sigma'
  )
  if (any(sd_mu <= 0)) stop('`sd_mu` values must be positive.', call. = FALSE)
  if (any(sd_sigma <= 0)) stop('`sd_sigma` values must be positive.', call. = FALSE)
  cor_re_cov <- phase18_biv_gaussian_q8_endpoint_named_vector(
    cor_re_cov, phase18_biv_gaussian_q8_endpoint_cor_names(), 'cor_re_cov'
  )
  phase18_q8_check_correlation(residual_rho, 'residual_rho', TRUE)
  corr <- phase18_biv_gaussian_q8_endpoint_cor_matrix(cor_re_cov)
  sd_all <- c(sd_mu, sd_sigma)
  phase18_q8_check_pd(corr * outer(sd_all, sd_all), 'random-effect covariance')
  root <- phase18_q8_check_pd(corr, 'cor_re_cov')

  draw <- function() {
    id <- factor(rep(seq_len(n_id), each = n_each))
    n <- length(id)
    x_base <- seq(-1, 1, length.out = n_each)
    x <- rep(x_base, times = n_id)
    random_normal <- matrix(stats::rnorm(n_id * 8L), n_id, 8L)
    b <- sweep(random_normal %*% root, 2L, sd_all, `*`)
    if (any(!is.finite(b))) stop('Non-finite simulated random effects.', call. = FALSE)
    log_sigma1 <- beta_sigma1[['(Intercept)']] + beta_sigma1[['x']] * x +
      b[id, 5L] + b[id, 6L] * x
    log_sigma2 <- beta_sigma2[['(Intercept)']] + beta_sigma2[['x']] * x +
      b[id, 7L] + b[id, 8L] * x
    sigma1_obs <- exp(log_sigma1)
    sigma2_obs <- exp(log_sigma2)
    if (any(!is.finite(sigma1_obs)) || any(!is.finite(sigma2_obs)) ||
        any(sigma1_obs <= 0) || any(sigma2_obs <= 0)) {
      stop('Simulated sigma values must be positive and finite.', call. = FALSE)
    }
    e1 <- stats::rnorm(n)
    e2 <- residual_rho * e1 + sqrt(1 - residual_rho^2) * stats::rnorm(n)
    mu1 <- unname(beta_mu1[['(Intercept)']] + beta_mu1[['x']] * x +
                    b[id, 1L] + b[id, 2L] * x)
    mu2 <- unname(beta_mu2[['(Intercept)']] + beta_mu2[['x']] * x +
                    b[id, 3L] + b[id, 4L] * x)
    dat <- data.frame(
      y1 = mu1 + sigma1_obs * e1, y2 = mu2 + sigma2_obs * e2,
      x = x, id = id, mu1 = mu1, mu2 = mu2,
      sigma1 = sigma1_obs, sigma2 = sigma2_obs,
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    fields <- c('y1', 'y2', 'x', 'mu1', 'mu2', 'sigma1', 'sigma2')
    if (!all(vapply(dat[fields], function(x) all(is.finite(x)), logical(1L)))) {
      stop('Non-finite simulated values in the q8 endpoint DGP.', call. = FALSE)
    }
    attr(dat, 'truth') <- list(
      surface = 'biv_gaussian_q8_endpoint', beta_mu1 = beta_mu1, beta_mu2 = beta_mu2,
      beta_sigma1 = beta_sigma1, beta_sigma2 = beta_sigma2,
      sd_mu = sd_mu, sd_sigma = sd_sigma, cor_re_cov = cor_re_cov,
      residual_rho = c(rho12 = unname(residual_rho)), n_id = n_id, n_each = n_each
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}
