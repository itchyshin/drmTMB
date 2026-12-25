phase18_animal_relmat_q2_check <- function(x, name, kind = 'number', size = 1L) {
  invalid <- !is.numeric(x) || !is.null(dim(x)) || !length(x) ||
    (!is.null(size) && length(x) != size) || any(!is.finite(x))
  if (kind == 'positive' && identical(size, 2L) &&
      (invalid || any(x <= 0))) {
    stop('`', name, '` must be two positive finite numbers.', call. = FALSE)
  }
  if (kind == 'count' &&
      (invalid || any(x < 1 | x != trunc(x) | x > .Machine$integer.max))) {
    stop('`', name, '` must contain positive whole numbers.', call. = FALSE)
  }
  if (invalid) {
    stop('`', name, '` must contain finite numeric values of the required length.', call. = FALSE)
  }
  if (kind == 'positive' && any(x <= 0)) {
    stop('`', name, '` must contain positive finite numbers.', call. = FALSE)
  }
  if (kind == 'correlation' && any(abs(x) >= 1)) {
    stop('`', name, '` must lie strictly between -1 and 1.', call. = FALSE)
  }
  if (kind == 'decay' && any(x < 0 | x >= 1)) {
    stop('`', name, '` must be non-negative and less than 1.', call. = FALSE)
  }
  invisible(x)
}

phase18_animal_relmat_q2_mode <- function(x, name, choices, grid = FALSE) {
  if (!is.character(x) || !is.null(dim(x)) || !length(x) ||
      (!grid && length(x) != 1L) || anyNA(x) || any(!x %in% choices)) {
    stop('`', name, '` must match ', paste(choices, collapse = ', '), '.', call. = FALSE)
  }
  invisible(x)
}

phase18_animal_relmat_q2_metadata <- function(seed, cell_id, replicate) {
  if (!is.null(seed)) {
    phase18_animal_relmat_q2_check(seed, 'seed')
    if (seed != trunc(seed) || abs(seed) > .Machine$integer.max) {
      stop('`seed` must be NULL or a finite integer-like scalar.', call. = FALSE)
    }
  }
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be a non-empty character scalar or NA_character_.', call. = FALSE)
  }
  if (!is.numeric(replicate) || !is.null(dim(replicate)) || length(replicate) != 1L ||
      is.nan(replicate)) {
    stop('`replicate` must be a positive integer or NA_integer_.', call. = FALSE)
  }
  if (!is.na(replicate)) phase18_animal_relmat_q2_check(replicate, 'replicate', 'count')
  invisible(NULL)
}

phase18_animal_relmat_q2_conditions <- function(
  structured_surface = c('animal', 'relmat'),
  matrix_argument = c('precision', 'covariance', 'pedigree'),
  n_level = 10L,
  n_per_level = 6L,
  matrix_decay = 0.40,
  sd_struct1 = 0.60,
  sd_struct2 = 0.50,
  rho_struct = 0.35,
  sigma1 = 0.22,
  sigma2 = 0.24,
  rho12 = -0.10,
  beta_mu1_intercept = 0.25,
  beta_mu1_x = 0.35,
  beta_mu2_intercept = -0.15,
  beta_mu2_x = -0.25
) {
  phase18_animal_relmat_q2_mode(structured_surface, 'structured_surface', c('animal', 'relmat'), TRUE)
  phase18_animal_relmat_q2_mode(matrix_argument, 'matrix_argument', c('precision', 'covariance', 'pedigree'), TRUE)
  structured_surface <- match.arg(structured_surface, c('animal', 'relmat'), several.ok = TRUE)
  matrix_argument <- match.arg(matrix_argument, c('precision', 'covariance', 'pedigree'), several.ok = TRUE)
  check <- phase18_animal_relmat_q2_check
  check(n_level, 'n_level', 'count', NULL)
  check(n_per_level, 'n_per_level', 'count', NULL)
  if ('pedigree' %in% matrix_argument && 'animal' %in% structured_surface && any(n_level < 2L)) {
    stop('`n_level` must be at least 2 for a pedigree.', call. = FALSE)
  }
  check(matrix_decay, 'matrix_decay', 'decay', NULL)
  check(sd_struct1, 'sd_struct1', 'positive', NULL)
  check(sd_struct2, 'sd_struct2', 'positive', NULL)
  check(sigma1, 'sigma1', 'positive', NULL)
  check(sigma2, 'sigma2', 'positive', NULL)
  check(rho_struct, 'rho_struct', 'correlation', NULL)
  check(rho12, 'rho12', 'correlation', NULL)
  betas <- list(beta_mu1_intercept = beta_mu1_intercept, beta_mu1_x = beta_mu1_x,
                beta_mu2_intercept = beta_mu2_intercept, beta_mu2_x = beta_mu2_x)
  for (nm in names(betas)) check(betas[[nm]], nm, size = NULL)
  conditions <- expand.grid(
    structured_surface = structured_surface, matrix_argument = matrix_argument,
    n_level = as.integer(n_level), n_per_level = as.integer(n_per_level),
    matrix_decay = matrix_decay, sd_struct1 = sd_struct1, sd_struct2 = sd_struct2,
    rho_struct = rho_struct, sigma1 = sigma1, sigma2 = sigma2, rho12 = rho12,
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  conditions <- conditions[!(conditions$structured_surface == 'relmat' &
    conditions$matrix_argument == 'pedigree'), , drop = FALSE]
  if (nrow(conditions) == 0L) {
    stop('`matrix_argument = "pedigree"` is only available for `structured_surface = "animal"`.', call. = FALSE)
  }
  for (nm in names(betas)) {
    if (nrow(conditions) %% length(betas[[nm]]) != 0L) {
      stop('`', nm, '` must recycle exactly across conditions.', call. = FALSE)
    }
    conditions[[nm]] <- betas[[nm]]
  }
  conditions
}

phase18_dgp_animal_relmat_q2 <- function(
  n_level,
  n_per_level,
  surface = c('animal', 'relmat'),
  matrix_argument = c('precision', 'covariance', 'pedigree'),
  matrix_decay = 0.40,
  beta_mu1 = c('(Intercept)' = 0.25, x = 0.35),
  beta_mu2 = c('(Intercept)' = -0.15, x = -0.25),
  sd_struct = c(mu1 = 0.60, mu2 = 0.50),
  rho_struct = 0.35,
  sigma = c(sigma1 = 0.22, sigma2 = 0.24),
  rho12 = -0.10,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  check <- phase18_animal_relmat_q2_check
  check(n_level, 'n_level', 'count')
  check(n_per_level, 'n_per_level', 'count')
  if (missing(surface)) surface <- 'animal'
  if (missing(matrix_argument)) matrix_argument <- 'precision'
  phase18_animal_relmat_q2_mode(surface, 'surface', c('animal', 'relmat'))
  phase18_animal_relmat_q2_mode(matrix_argument, 'matrix_argument', c('precision', 'covariance', 'pedigree'))
  surface <- match.arg(surface)
  matrix_argument <- match.arg(matrix_argument)
  if (identical(matrix_argument, 'pedigree') && !identical(surface, 'animal')) {
    stop('`matrix_argument = "pedigree"` is only available for `surface = "animal"`.', call. = FALSE)
  }
  if (matrix_argument == 'pedigree' && n_level < 2L) {
    stop('`n_level` must be at least 2 for a pedigree.', call. = FALSE)
  }
  phase18_animal_relmat_q2_metadata(seed, cell_id, replicate)
  check(matrix_decay, 'matrix_decay', 'decay')
  check(beta_mu1, 'beta_mu1', size = 2L)
  check(beta_mu2, 'beta_mu2', size = 2L)
  beta_mu1 <- phase18_named_pair(beta_mu1, c('(Intercept)', 'x'), 'beta_mu1')
  beta_mu2 <- phase18_named_pair(beta_mu2, c('(Intercept)', 'x'), 'beta_mu2')
  check(sd_struct, 'sd_struct', 'positive', 2L)
  check(sigma, 'sigma', 'positive', 2L)
  check(rho_struct, 'rho_struct', 'correlation')
  check(rho12, 'rho12', 'correlation')

  draw <- function() {
    id_levels <- paste0('id', seq_len(n_level))
    pedigree <- NULL
    if (identical(matrix_argument, 'pedigree')) {
      pedigree <- phase18_animal_relmat_q2_pedigree(id_levels)
      K <- drmTMB:::drm_pedigree_additive_relationship(pedigree)
    } else {
      K <- outer(seq_len(n_level), seq_len(n_level), function(i, j) matrix_decay^abs(i - j))
      diag(K) <- 1
      dimnames(K) <- list(id_levels, id_levels)
    }
    Q <- solve(K)
    id <- rep(id_levels, each = n_per_level)
    n <- length(id)
    x <- stats::rnorm(n)
    z1 <- stats::rnorm(n_level)
    z2 <- rho_struct * z1 + sqrt(1 - rho_struct^2) * stats::rnorm(n_level)
    known1 <- as.vector(t(chol(K)) %*% z1) * sd_struct[[1L]]
    known2 <- as.vector(t(chol(K)) %*% z2) * sd_struct[[2L]]
    names(known1) <- id_levels
    names(known2) <- id_levels
    e1 <- stats::rnorm(n)
    e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(n)
    mu1 <- unname(beta_mu1[['(Intercept)']] + beta_mu1[['x']] * x + known1[id])
    mu2 <- unname(beta_mu2[['(Intercept)']] + beta_mu2[['x']] * x + known2[id])
    dat <- data.frame(
      y1 = mu1 + sigma[[1L]] * e1, y2 = mu2 + sigma[[2L]] * e2,
      x = x, id = factor(id, levels = id_levels), mu1 = mu1, mu2 = mu2,
      sigma1 = sigma[[1L]], sigma2 = sigma[[2L]], rho12 = rho12,
      residual_covariance = rho12 * sigma[[1L]] * sigma[[2L]],
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    attr(dat, 'truth') <- list(
      surface = 'animal_relmat_q2', structured_surface = surface,
      matrix_argument = matrix_argument, beta_mu1 = beta_mu1, beta_mu2 = beta_mu2,
      sd_struct = stats::setNames(as.numeric(sd_struct), c('mu1', 'mu2')),
      rho_struct = rho_struct,
      sigma = stats::setNames(as.numeric(sigma), c('sigma1', 'sigma2')),
      rho12 = rho12, K = K, Q = Q, pedigree = pedigree,
      n_level = n_level, n_per_level = n_per_level, matrix_decay = matrix_decay
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_animal_relmat_q2_pedigree <- function(id_levels) {
  if (!is.atomic(id_levels) || !is.null(dim(id_levels)) || is.logical(id_levels) ||
      (is.numeric(id_levels) && any(!is.finite(id_levels)))) {
    stop('`id_levels` must be a vector of finite, non-missing labels.', call. = FALSE)
  }
  id_levels <- as.character(id_levels)
  if (length(id_levels) < 2L || anyNA(id_levels) ||
      any(!nzchar(trimws(id_levels))) || anyDuplicated(id_levels)) {
    stop('`id_levels` must contain at least two unique non-missing labels.', call. = FALSE)
  }
  dam <- rep(NA_character_, length(id_levels))
  sire <- rep(NA_character_, length(id_levels))
  if (length(id_levels) >= 3L) {
    for (i in 3L:length(id_levels)) {
      dam[[i]] <- id_levels[[i - 2L]]
      sire[[i]] <- id_levels[[i - 1L]]
    }
  }
  data.frame(id = id_levels, dam = dam, sire = sire, stringsAsFactors = FALSE)
}
