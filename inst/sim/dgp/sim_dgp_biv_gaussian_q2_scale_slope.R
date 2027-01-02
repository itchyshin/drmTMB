phase18_biv_gaussian_q2_scale_slope_validate_numeric <- function(x, name, size = NULL) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (!is.null(size) && length(x) != size) || any(!is.finite(x))) {
    stop('`', name, '` must be a non-empty finite numeric vector',
         if (!is.null(size)) paste0(' of length ', size) else '', '.', call. = FALSE)
  }
  invisible(x)
}

phase18_biv_gaussian_q2_scale_slope_validate_count <- function(x, name, scalar = FALSE) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x)) ||
      any(x < 2 | x != trunc(x) | x > .Machine$integer.max)) {
    stop('`', name, '` must contain ',
         if (scalar) 'a single positive whole number' else 'positive whole numbers',
         ' >= 2 within the integer range.', call. = FALSE)
  }
  invisible(x)
}

phase18_biv_gaussian_q2_scale_slope_validate_correlation <- function(x, name) {
  if (!is.numeric(x) || !is.null(dim(x)) || length(x) != 1L ||
      !is.finite(x) || abs(x) >= 1) {
    stop('`', name, '` must be a finite numeric scalar with absolute value below 1 ',
         '(strictly between -1 and 1).', call. = FALSE)
  }
  invisible(x)
}

phase18_biv_gaussian_q2_scale_slope_chol <- function(sd_sigma, cor_sigma) {
  phase18_biv_gaussian_q2_scale_slope_validate_numeric(sd_sigma, 'sd_sigma', 2L)
  if (any(sd_sigma <= 0)) {
    stop('`sd_sigma` values must be positive.', call. = FALSE)
  }
  phase18_biv_gaussian_q2_scale_slope_validate_correlation(cor_sigma, 'cor_sigma')
  corr <- matrix(c(1, cor_sigma, cor_sigma, 1), 2L, 2L)
  covariance <- corr * outer(as.numeric(sd_sigma), as.numeric(sd_sigma))
  check_chol <- function(x, label) {
    if (any(!is.finite(x)) || !isSymmetric(x)) {
      stop('The random-effect ', label, ' matrix must be finite and symmetric.',
           call. = FALSE)
    }
    result <- tryCatch(chol(x), error = function(e) NULL)
    if (is.null(result) || any(!is.finite(result)) || any(diag(result) <= 0)) {
      stop('`sd_sigma` and `cor_sigma` must define a positive-definite random-effect ',
           label, ' matrix.', call. = FALSE)
    }
    result
  }
  factor <- check_chol(corr, 'correlation')
  check_chol(covariance, 'covariance')
  factor
}

phase18_biv_gaussian_q2_scale_slope_conditions <- function(
  n_id = c(48L),
  n_each = c(12L),
  beta_mu1_intercept = 0.20,
  beta_mu1_x = 0.45,
  beta_mu2_intercept = -0.10,
  beta_mu2_x = -0.35,
  sigma1 = 0.38,
  sigma2 = 0.52,
  beta_sigma1_x = 0.10,
  beta_sigma2_x = -0.08,
  sd_sigma1 = 0.28,
  sd_sigma2 = 0.34,
  cor_sigma1_sigma2 = 0.45,
  residual_rho = 0.20
) {
  phase18_biv_gaussian_q2_scale_slope_validate_count(n_id, 'n_id')
  phase18_biv_gaussian_q2_scale_slope_validate_count(n_each, 'n_each')
  fields <- list(
    beta_mu1_intercept = beta_mu1_intercept, beta_mu1_x = beta_mu1_x,
    beta_mu2_intercept = beta_mu2_intercept, beta_mu2_x = beta_mu2_x,
    sigma1 = sigma1, sigma2 = sigma2,
    beta_sigma1_x = beta_sigma1_x, beta_sigma2_x = beta_sigma2_x,
    sd_sigma1 = sd_sigma1, sd_sigma2 = sd_sigma2,
    cor_sigma1_sigma2 = cor_sigma1_sigma2, residual_rho = residual_rho
  )
  grid_size <- as.double(length(n_id)) * length(n_each)
  for (name in names(fields)) {
    value <- fields[[name]]
    phase18_biv_gaussian_q2_scale_slope_validate_numeric(value, name)
    if (grid_size %% length(value) != 0) {
      stop('`', name, '` length must divide the number of condition rows.',
           call. = FALSE)
    }
    if (name %in% c('sigma1', 'sigma2', 'sd_sigma1', 'sd_sigma2') && any(value <= 0)) {
      stop('`', name, '` must be positive.', call. = FALSE)
    }
    if (name %in% c('cor_sigma1_sigma2', 'residual_rho') && any(abs(value) >= 1)) {
      stop('`', name, '` must have absolute value below 1 (strictly between -1 and 1).',
           call. = FALSE)
    }
  }
  conditions <- expand.grid(
    n_id = as.integer(n_id), n_each = as.integer(n_each),
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  for (name in names(fields)) {
    conditions[[name]] <- fields[[name]]
  }
  for (i in seq_len(nrow(conditions))) {
    phase18_biv_gaussian_q2_scale_slope_chol(
      c(conditions$sd_sigma1[[i]], conditions$sd_sigma2[[i]]),
      conditions$cor_sigma1_sigma2[[i]]
    )
  }
  conditions
}

phase18_biv_gaussian_q2_scale_slope_sd_names <- function() {
  c('sigma1:(0 + x | p | id)', 'sigma2:(0 + x | p | id)')
}

phase18_biv_gaussian_q2_scale_slope_cor_name <- function() {
  'cor(sigma1:x,sigma2:x | p | id)'
}

phase18_biv_gaussian_q2_scale_slope_pair <- function(x, expected, name) {
  phase18_biv_gaussian_q2_scale_slope_validate_numeric(x, name, 2L)
  current <- names(x)
  if (!is.null(current) && (anyNA(current) ||
      (any(nzchar(current)) && !setequal(current, expected)))) {
    stop('`', name, '` must be unnamed or named with ',
         paste(expected, collapse = ', '), '.', call. = FALSE)
  }
  if (is.null(current) || all(!nzchar(current))) {
    names(x) <- expected
  }
  x[expected]
}

phase18_dgp_biv_gaussian_q2_scale_slope <- function(
  n_id,
  n_each,
  beta_mu1 = c('(Intercept)' = 0.20, x = 0.45),
  beta_mu2 = c('(Intercept)' = -0.10, x = -0.35),
  beta_sigma1 = c('(Intercept)' = log(0.38), x = 0.10),
  beta_sigma2 = c('(Intercept)' = log(0.52), x = -0.08),
  sd_sigma = c(
    'sigma1:(0 + x | p | id)' = 0.28,
    'sigma2:(0 + x | p | id)' = 0.34
  ),
  cor_sigma = 0.45,
  residual_rho = 0.20,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_id) || missing(n_each)) {
    stop('`n_id` and `n_each` are required.', call. = FALSE)
  }
  phase18_biv_gaussian_q2_scale_slope_validate_count(n_id, 'n_id', TRUE)
  phase18_biv_gaussian_q2_scale_slope_validate_count(n_each, 'n_each', TRUE)
  if (as.double(n_id) * n_each > .Machine$integer.max) {
    stop('`n_id` times `n_each` must be within the integer range.', call. = FALSE)
  }
  if (!is.null(seed)) {
    phase18_biv_gaussian_q2_scale_slope_validate_numeric(seed, 'seed', 1L)
    if (seed != trunc(seed) || abs(seed) > .Machine$integer.max) {
      stop('`seed` must be NULL or a finite integer-like scalar within the integer range.',
           call. = FALSE)
    }
  }
  if (length(cell_id) != 1L || !is.null(dim(cell_id)) ||
      !(is.character(cell_id) || identical(cell_id, NA))) {
    stop('`cell_id` must be a single character value or NA.', call. = FALSE)
  }
  if (length(replicate) != 1L || !is.null(dim(replicate)) ||
      !(is.numeric(replicate) || identical(replicate, NA)) ||
      is.nan(replicate) || (!is.na(replicate) &&
      (!is.finite(replicate) || replicate != trunc(replicate) ||
       abs(replicate) > .Machine$integer.max))) {
    stop('`replicate` must be a single integer-like value or NA.', call. = FALSE)
  }
  pair <- phase18_biv_gaussian_q2_scale_slope_pair
  beta_mu1 <- pair(beta_mu1, c('(Intercept)', 'x'), 'beta_mu1')
  beta_mu2 <- pair(beta_mu2, c('(Intercept)', 'x'), 'beta_mu2')
  beta_sigma1 <- pair(beta_sigma1, c('(Intercept)', 'x'), 'beta_sigma1')
  beta_sigma2 <- pair(beta_sigma2, c('(Intercept)', 'x'), 'beta_sigma2')
  sd_sigma <- pair(sd_sigma, phase18_biv_gaussian_q2_scale_slope_sd_names(), 'sd_sigma')
  phase18_biv_gaussian_q2_scale_slope_validate_correlation(residual_rho, 'residual_rho')
  chol_corr <- phase18_biv_gaussian_q2_scale_slope_chol(sd_sigma, cor_sigma)
  cor_name <- phase18_biv_gaussian_q2_scale_slope_cor_name()
  if (!is.null(names(cor_sigma)) &&
      (anyNA(names(cor_sigma)) ||
       (nzchar(names(cor_sigma)) && !identical(names(cor_sigma), cor_name)))) {
    stop('`cor_sigma` must be unnamed or named with ', cor_name, '.', call. = FALSE)
  }
  cor_sigma <- stats::setNames(cor_sigma, cor_name)

  draw <- function() {
    id <- factor(rep(seq_len(n_id), each = n_each))
    n <- length(id)
    x_base <- seq(-1, 1, length.out = n_each)
    x <- rep(x_base, times = n_id)
    random_normal <- matrix(stats::rnorm(as.double(n_id) * 2L), n_id, 2L)
    b <- sweep(random_normal %*% chol_corr, 2L, sd_sigma, `*`)
    log_sigma1 <- beta_sigma1[['(Intercept)']] + beta_sigma1[['x']] * x + b[id, 1L] * x
    log_sigma2 <- beta_sigma2[['(Intercept)']] + beta_sigma2[['x']] * x + b[id, 2L] * x
    sigma1_obs <- exp(log_sigma1)
    sigma2_obs <- exp(log_sigma2)
    if (any(!is.finite(b)) || any(!is.finite(sigma1_obs)) ||
        any(!is.finite(sigma2_obs)) || any(sigma1_obs <= 0) || any(sigma2_obs <= 0)) {
      stop('Simulated random effects must be finite and simulated sigma values finite and positive.',
           call. = FALSE)
    }
    e1 <- stats::rnorm(n)
    e2 <- residual_rho * e1 + sqrt(1 - residual_rho^2) * stats::rnorm(n)
    mu1 <- unname(beta_mu1[['(Intercept)']] + beta_mu1[['x']] * x)
    mu2 <- unname(beta_mu2[['(Intercept)']] + beta_mu2[['x']] * x)
    dat <- data.frame(
      y1 = mu1 + sigma1_obs * e1, y2 = mu2 + sigma2_obs * e2,
      x = x, id = id, mu1 = mu1, mu2 = mu2,
      sigma1 = sigma1_obs, sigma2 = sigma2_obs,
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    for (name in c('y1', 'y2', 'x', 'mu1', 'mu2', 'sigma1', 'sigma2')) {
      if (any(!is.finite(dat[[name]]))) {
        stop('Non-finite simulated values in `', name, '`.', call. = FALSE)
      }
    }
    attr(dat, 'truth') <- list(
      surface = 'biv_gaussian_q2_scale_slope',
      beta_mu1 = beta_mu1, beta_mu2 = beta_mu2,
      beta_sigma1 = beta_sigma1, beta_sigma2 = beta_sigma2,
      sd_sigma = sd_sigma, cor_sigma = cor_sigma,
      residual_rho = c(rho12 = unname(residual_rho)),
      n_id = n_id, n_each = n_each
    )
    dat
  }
  if (is.null(seed)) return(draw())
  if (seed > 0 && exists('phase18_with_seed', mode = 'function', inherits = TRUE)) {
    return(phase18_with_seed(seed, draw))
  }
  had_seed <- exists('.Random.seed', envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get('.Random.seed', envir = .GlobalEnv, inherits = FALSE)
  on.exit({
    if (had_seed) {
      assign('.Random.seed', old_seed, envir = .GlobalEnv)
    } else if (exists('.Random.seed', envir = .GlobalEnv, inherits = FALSE)) {
      rm('.Random.seed', envir = .GlobalEnv)
    }
  }, add = TRUE)
  set.seed(seed)
  draw()
}

phase18_dgp_biv_gaussian_q2_scale_slope_cell <- function(
  cell, replicate = NA_integer_, seed = NULL
) {
  required <- c('cell_id', names(formals(phase18_biv_gaussian_q2_scale_slope_conditions)))
  if (!is.data.frame(cell) || nrow(cell) != 1L || anyDuplicated(names(cell)) ||
      !all(required %in% names(cell))) {
    stop('`cell` must contain exactly one row and the columns: ',
         paste(required, collapse = ', '), '.', call. = FALSE)
  }
  fields <- setdiff(required, 'cell_id')
  for (name in fields) {
    phase18_biv_gaussian_q2_scale_slope_validate_numeric(cell[[name]], name, 1L)
  }
  if (cell$sigma1 <= 0 || cell$sigma2 <= 0) {
    stop('`sigma1` and `sigma2` must be positive.', call. = FALSE)
  }
  phase18_dgp_biv_gaussian_q2_scale_slope(
    n_id = cell$n_id, n_each = cell$n_each,
    beta_mu1 = c(cell$beta_mu1_intercept[[1L]], cell$beta_mu1_x[[1L]]),
    beta_mu2 = c(cell$beta_mu2_intercept[[1L]], cell$beta_mu2_x[[1L]]),
    beta_sigma1 = c(log(cell$sigma1[[1L]]), cell$beta_sigma1_x[[1L]]),
    beta_sigma2 = c(log(cell$sigma2[[1L]]), cell$beta_sigma2_x[[1L]]),
    sd_sigma = c(cell$sd_sigma1[[1L]], cell$sd_sigma2[[1L]]),
    cor_sigma = cell$cor_sigma1_sigma2[[1L]], residual_rho = cell$residual_rho[[1L]],
    seed = seed, cell_id = cell$cell_id, replicate = replicate
  )
}
