phase18_biv_gaussian_q4_location_validate_numeric <- function(x, name, size = NULL) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (!is.null(size) && length(x) != size) || any(!is.finite(x))) {
    stop('`', name, '` must be a non-empty finite numeric vector',
         if (!is.null(size)) paste0(' of length ', size) else '', '.', call. = FALSE)
  }
  invisible(x)
}

phase18_biv_gaussian_q4_location_validate_count <- function(x, name, scalar = FALSE) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x)) ||
      any(x < 2 | x != trunc(x) | x > .Machine$integer.max)) {
    stop('`', name, '` must contain ',
         if (scalar) 'a single positive whole number' else 'positive whole numbers',
         ' >= 2 within the integer range.', call. = FALSE)
  }
  invisible(x)
}

phase18_biv_gaussian_q4_location_validate_correlation <- function(x, name) {
  if (!is.numeric(x) || !is.null(dim(x)) || length(x) != 1L ||
      !is.finite(x) || abs(x) >= 1) {
    stop('`', name, '` must be a finite numeric scalar with absolute value below 1 ',
         '(strictly between -1 and 1).', call. = FALSE)
  }
  invisible(x)
}

phase18_biv_gaussian_q4_location_check_chol <- function(x, label) {
  if (!is.matrix(x) || !is.numeric(x) || !nrow(x) || nrow(x) != ncol(x) ||
      any(!is.finite(x)) || !isSymmetric(x)) {
    stop('The q=4 random-effect ', label, ' matrix must be finite and symmetric.',
         call. = FALSE)
  }
  result <- tryCatch(chol(x), error = function(e) NULL)
  if (is.null(result) || any(!is.finite(result)) || any(diag(result) <= 0)) {
    stop('`cor_mu` and `sd_mu` must define a positive-definite q=4 ', label,
         ' matrix.', call. = FALSE)
  }
  result
}

phase18_biv_gaussian_q4_location_covariance <- function(corr, sd_mu) {
  phase18_biv_gaussian_q4_location_validate_numeric(sd_mu, 'sd_mu', 4L)
  if (any(sd_mu <= 0)) {
    stop('`sd_mu` values must be positive.', call. = FALSE)
  }
  covariance <- corr * outer(as.numeric(sd_mu), as.numeric(sd_mu))
  phase18_biv_gaussian_q4_location_check_chol(covariance, 'covariance')
  invisible(covariance)
}

phase18_biv_gaussian_q4_location_conditions <- function(
  n_id = c(36L),
  n_each = c(5L),
  beta_mu1_intercept = 0.15,
  beta_mu1_x = 0.42,
  beta_mu2_intercept = -0.18,
  beta_mu2_x = -0.32,
  sigma1 = 0.36,
  sigma2 = 0.43,
  sd_mu1_intercept = 0.46,
  sd_mu1_x = 0.18,
  sd_mu2_intercept = 0.50,
  sd_mu2_x = 0.18,
  cor_mu1_intercept_mu1_x = 0.08,
  cor_mu1_intercept_mu2_intercept = 0.08,
  cor_mu1_intercept_mu2_x = 0,
  cor_mu1_x_mu2_intercept = 0,
  cor_mu1_x_mu2_x = 0.08,
  cor_mu2_intercept_mu2_x = 0.08,
  residual_rho = 0.08
) {
  phase18_biv_gaussian_q4_location_validate_count(n_id, 'n_id')
  phase18_biv_gaussian_q4_location_validate_count(n_each, 'n_each')
  fields <- list(
    beta_mu1_intercept = beta_mu1_intercept, beta_mu1_x = beta_mu1_x,
    beta_mu2_intercept = beta_mu2_intercept, beta_mu2_x = beta_mu2_x,
    sigma1 = sigma1, sigma2 = sigma2,
    sd_mu1_intercept = sd_mu1_intercept, sd_mu1_x = sd_mu1_x,
    sd_mu2_intercept = sd_mu2_intercept, sd_mu2_x = sd_mu2_x,
    cor_mu1_intercept_mu1_x = cor_mu1_intercept_mu1_x,
    cor_mu1_intercept_mu2_intercept = cor_mu1_intercept_mu2_intercept,
    cor_mu1_intercept_mu2_x = cor_mu1_intercept_mu2_x,
    cor_mu1_x_mu2_intercept = cor_mu1_x_mu2_intercept,
    cor_mu1_x_mu2_x = cor_mu1_x_mu2_x,
    cor_mu2_intercept_mu2_x = cor_mu2_intercept_mu2_x,
    residual_rho = residual_rho
  )
  grid_size <- as.double(length(n_id)) * length(n_each)
  sd_fields <- grep('^sd_', names(fields), value = TRUE)
  cor_fields <- grep('^cor_', names(fields), value = TRUE)
  for (name in names(fields)) {
    value <- fields[[name]]
    phase18_biv_gaussian_q4_location_validate_numeric(value, name)
    if (grid_size %% length(value) != 0) {
      stop('`', name, '` length must divide the number of condition rows.',
           call. = FALSE)
    }
    if (name %in% c('sigma1', 'sigma2', sd_fields) && any(value <= 0)) {
      stop('`', name, '` must be positive.', call. = FALSE)
    }
    if (name %in% c(cor_fields, 'residual_rho') && any(abs(value) >= 1)) {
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
    cor_mu <- vapply(conditions[cor_fields], function(x) as.numeric(x[[i]]), numeric(1L))
    sd_mu <- vapply(conditions[sd_fields], function(x) as.numeric(x[[i]]), numeric(1L))
    corr <- phase18_biv_gaussian_q4_location_cor_matrix(unname(cor_mu))
    phase18_biv_gaussian_q4_location_covariance(corr, unname(sd_mu))
  }
  conditions
}

phase18_biv_gaussian_q4_location_sd_names <- function() {
  c(
    'mu1:(1 + x | p | id):(Intercept)',
    'mu1:(1 + x | p | id):x',
    'mu2:(1 + x | p | id):(Intercept)',
    'mu2:(1 + x | p | id):x'
  )
}

phase18_biv_gaussian_q4_location_cor_names <- function() {
  c(
    'cor(mu1:(Intercept),mu1:x | p | id)',
    'cor(mu1:(Intercept),mu2:(Intercept) | p | id)',
    'cor(mu1:(Intercept),mu2:x | p | id)',
    'cor(mu1:x,mu2:(Intercept) | p | id)',
    'cor(mu1:x,mu2:x | p | id)',
    'cor(mu2:(Intercept),mu2:x | p | id)'
  )
}

phase18_biv_gaussian_q4_named_vector <- function(
  x,
  expected,
  name
) {
  phase18_biv_gaussian_q4_location_validate_numeric(x, name, length(expected))
  current <- names(x)
  if (is.null(current) || (!anyNA(current) && all(!nzchar(current)))) {
    names(x) <- expected
    return(x)
  }
  if (anyNA(current) || any(!nzchar(current)) || anyDuplicated(current) ||
      !setequal(current, expected)) {
    stop('`', name, '` must be unnamed or named with ',
         paste(expected, collapse = ', '), '.', call. = FALSE)
  }
  x[expected]
}

phase18_biv_gaussian_q4_location_cor_matrix <- function(cor_mu) {
  cor_mu <- phase18_biv_gaussian_q4_named_vector(
    cor_mu, phase18_biv_gaussian_q4_location_cor_names(), 'cor_mu'
  )
  for (name in names(cor_mu)) {
    phase18_biv_gaussian_q4_location_validate_correlation(
      cor_mu[[name]], paste0('cor_mu[', name, ']')
    )
  }
  corr <- diag(4L)
  corr[lower.tri(corr)] <- unname(cor_mu)
  corr <- corr + t(corr) - diag(4L)
  phase18_biv_gaussian_q4_location_check_chol(corr, 'correlation')
  corr
}

phase18_dgp_biv_gaussian_q4_location <- function(
  n_id,
  n_each,
  beta_mu1 = c('(Intercept)' = 0.15, x = 0.42),
  beta_mu2 = c('(Intercept)' = -0.18, x = -0.32),
  sigma = c(sigma1 = 0.36, sigma2 = 0.43),
  sd_mu = c(
    'mu1:(1 + x | p | id):(Intercept)' = 0.46,
    'mu1:(1 + x | p | id):x' = 0.24,
    'mu2:(1 + x | p | id):(Intercept)' = 0.50,
    'mu2:(1 + x | p | id):x' = 0.20
  ),
  cor_mu = c(
    'cor(mu1:(Intercept),mu1:x | p | id)' = 0.22,
    'cor(mu1:(Intercept),mu2:(Intercept) | p | id)' = 0.28,
    'cor(mu1:(Intercept),mu2:x | p | id)' = -0.10,
    'cor(mu1:x,mu2:(Intercept) | p | id)' = 0.06,
    'cor(mu1:x,mu2:x | p | id)' = 0.24,
    'cor(mu2:(Intercept),mu2:x | p | id)' = 0.18
  ),
  residual_rho = 0.12,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_id) || missing(n_each)) {
    stop('`n_id` and `n_each` are required.', call. = FALSE)
  }
  phase18_biv_gaussian_q4_location_validate_count(n_id, 'n_id', TRUE)
  phase18_biv_gaussian_q4_location_validate_count(n_each, 'n_each', TRUE)
  if (as.double(n_id) * n_each > .Machine$integer.max) {
    stop('`n_id` times `n_each` must be within the integer range.', call. = FALSE)
  }
  if (!is.null(seed)) {
    phase18_biv_gaussian_q4_location_validate_numeric(seed, 'seed', 1L)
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
  beta_mu1 <- phase18_biv_gaussian_q4_named_vector(beta_mu1, c('(Intercept)', 'x'), 'beta_mu1')
  beta_mu2 <- phase18_biv_gaussian_q4_named_vector(beta_mu2, c('(Intercept)', 'x'), 'beta_mu2')
  sigma <- phase18_biv_gaussian_q4_named_vector(sigma, c('sigma1', 'sigma2'), 'sigma')
  if (any(sigma <= 0)) {
    stop('`sigma` values must be positive.', call. = FALSE)
  }
  sd_mu <- phase18_biv_gaussian_q4_named_vector(
    sd_mu, phase18_biv_gaussian_q4_location_sd_names(), 'sd_mu'
  )
  cor_mu <- phase18_biv_gaussian_q4_named_vector(
    cor_mu, phase18_biv_gaussian_q4_location_cor_names(), 'cor_mu'
  )
  corr <- phase18_biv_gaussian_q4_location_cor_matrix(cor_mu)
  phase18_biv_gaussian_q4_location_covariance(corr, sd_mu)
  chol_corr <- phase18_biv_gaussian_q4_location_check_chol(corr, 'correlation')
  phase18_biv_gaussian_q4_location_validate_correlation(residual_rho, 'residual_rho')

  draw <- function() {
    id <- factor(rep(seq_len(n_id), each = n_each))
    n <- length(id)
    x <- rep(seq(-1, 1, length.out = n_each), times = n_id)
    z <- matrix(stats::rnorm(as.double(n_id) * 4L), n_id, 4L)
    b <- sweep(z %*% chol_corr, 2L, sd_mu, `*`)
    if (any(!is.finite(b))) {
      stop('Non-finite simulated random effects.', call. = FALSE)
    }
    e1 <- stats::rnorm(n)
    e2 <- residual_rho * e1 + sqrt(1 - residual_rho^2) * stats::rnorm(n)
    mu1 <- unname(beta_mu1[['(Intercept)']] + beta_mu1[['x']] * x +
                    b[id, 1L] + b[id, 2L] * x)
    mu2 <- unname(beta_mu2[['(Intercept)']] + beta_mu2[['x']] * x +
                    b[id, 3L] + b[id, 4L] * x)
    dat <- data.frame(
      y1 = mu1 + sigma[['sigma1']] * e1,
      y2 = mu2 + sigma[['sigma2']] * e2,
      x = x, id = id, mu1 = mu1, mu2 = mu2,
      sigma1 = sigma[['sigma1']], sigma2 = sigma[['sigma2']],
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    for (name in c('y1', 'y2', 'x', 'mu1', 'mu2', 'sigma1', 'sigma2')) {
      if (any(!is.finite(dat[[name]]))) {
        stop('Non-finite simulated values in `', name, '`.', call. = FALSE)
      }
    }
    attr(dat, 'truth') <- list(
      surface = 'biv_gaussian_q4_location', beta_mu1 = beta_mu1, beta_mu2 = beta_mu2,
      sigma = sigma, sd_mu = sd_mu, cor_mu = cor_mu,
      residual_rho = c(rho12 = unname(residual_rho)), n_id = n_id, n_each = n_each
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

phase18_dgp_biv_gaussian_q4_location_cell <- function(
  cell, replicate = NA_integer_, seed = NULL
) {
  required <- c('cell_id', names(formals(phase18_biv_gaussian_q4_location_conditions)))
  if (!is.data.frame(cell) || nrow(cell) != 1L || anyDuplicated(names(cell)) ||
      !all(required %in% names(cell))) {
    stop('`cell` must contain exactly one row and the columns: ',
         paste(required, collapse = ', '), '.', call. = FALSE)
  }
  fields <- setdiff(required, 'cell_id')
  for (name in fields) {
    phase18_biv_gaussian_q4_location_validate_numeric(cell[[name]], name, 1L)
  }
  values <- function(fields) {
    unname(vapply(fields, function(name) as.numeric(cell[[name]][[1L]]), numeric(1L)))
  }
  phase18_dgp_biv_gaussian_q4_location(
    n_id = cell$n_id, n_each = cell$n_each,
    beta_mu1 = values(c('beta_mu1_intercept', 'beta_mu1_x')),
    beta_mu2 = values(c('beta_mu2_intercept', 'beta_mu2_x')),
    sigma = values(c('sigma1', 'sigma2')),
    sd_mu = values(grep('^sd_', fields, value = TRUE)),
    cor_mu = values(grep('^cor_', fields, value = TRUE)),
    residual_rho = cell$residual_rho[[1L]], seed = seed,
    cell_id = cell$cell_id, replicate = replicate
  )
}
