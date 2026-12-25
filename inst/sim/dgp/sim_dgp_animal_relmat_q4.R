phase18_animal_relmat_q4_check <- function(x, name, kind = 'number', size = 1L) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (!is.null(size) && length(x) != size) || any(!is.finite(x))) {
    stop('`', name, '` must contain finite numeric values of the required length.', call. = FALSE)
  }
  if (kind == 'count' && any(x < 1 | x != trunc(x) | x > .Machine$integer.max)) {
    stop('`', name, '` must contain positive whole numbers.', call. = FALSE)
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
  if (kind == 'jitter' && any(x < 0)) {
    stop('`', name, '` must be non-negative.', call. = FALSE)
  }
  invisible(x)
}

phase18_animal_relmat_q4_mode <- function(x, name, choices, grid = FALSE) {
  if (!is.character(x) || !is.null(dim(x)) || !length(x) ||
      (!grid && length(x) != 1L) || anyNA(x) || any(!x %in% choices)) {
    stop('`', name, '` must match ', paste(choices, collapse = ', '), '.', call. = FALSE)
  }
  invisible(x)
}

phase18_animal_relmat_q4_metadata <- function(seed, cell_id, replicate) {
  if (!is.null(seed)) {
    phase18_animal_relmat_q4_check(seed, 'seed')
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
  if (!is.na(replicate)) phase18_animal_relmat_q4_check(replicate, 'replicate', 'count')
  invisible(NULL)
}

phase18_animal_relmat_q4_conditions <- function(
  structured_surface = c('animal', 'relmat'),
  matrix_argument = c('precision', 'covariance', 'pedigree'),
  n_level = 12L,
  n_per_level = 7L,
  matrix_decay = 0.32,
  matrix_jitter = 0.12,
  sd_mu1 = 0.42,
  sd_mu2 = 0.36,
  sd_sigma1 = 0.16,
  sd_sigma2 = 0.14,
  cor_mu1_mu2 = 0.35,
  cor_mu1_sigma1 = 0.12,
  cor_mu1_sigma2 = -0.08,
  cor_mu2_sigma1 = 0.10,
  cor_mu2_sigma2 = 0.18,
  cor_sigma1_sigma2 = 0.30,
  rho12 = -0.08,
  beta_mu1_intercept = 0.20,
  beta_mu1_x = 0.28,
  beta_mu2_intercept = -0.15,
  beta_mu2_x = -0.22,
  beta_sigma1_intercept = -1.05,
  beta_sigma1_z = 0.12,
  beta_sigma2_intercept = -1.10,
  beta_sigma2_z = -0.10
) {
  phase18_animal_relmat_q4_mode(structured_surface, 'structured_surface', c('animal', 'relmat'), TRUE)
  phase18_animal_relmat_q4_mode(matrix_argument, 'matrix_argument', c('precision', 'covariance', 'pedigree'), TRUE)
  structured_surface <- match.arg(structured_surface, c('animal', 'relmat'), several.ok = TRUE)
  matrix_argument <- match.arg(matrix_argument, c('precision', 'covariance', 'pedigree'), several.ok = TRUE)
  check <- phase18_animal_relmat_q4_check
  check(n_level, 'n_level', 'count', NULL)
  check(n_per_level, 'n_per_level', 'count', NULL)
  if ('pedigree' %in% matrix_argument && 'animal' %in% structured_surface && any(n_level < 2L)) {
    stop('`n_level` must be at least 2 for a pedigree.', call. = FALSE)
  }
  check(matrix_decay, 'matrix_decay', 'decay', NULL)
  check(matrix_jitter, 'matrix_jitter', 'jitter', NULL)
  check(rho12, 'rho12', 'correlation', NULL)
  sds <- list(sd_mu1 = sd_mu1, sd_mu2 = sd_mu2, sd_sigma1 = sd_sigma1, sd_sigma2 = sd_sigma2)
  for (nm in names(sds)) check(sds[[nm]], nm, 'positive', NULL)
  correlations <- list(
    cor_mu1_mu2 = cor_mu1_mu2, cor_mu1_sigma1 = cor_mu1_sigma1,
    cor_mu1_sigma2 = cor_mu1_sigma2, cor_mu2_sigma1 = cor_mu2_sigma1,
    cor_mu2_sigma2 = cor_mu2_sigma2, cor_sigma1_sigma2 = cor_sigma1_sigma2
  )
  for (nm in names(correlations)) check(correlations[[nm]], nm, 'correlation', NULL)
  cor_grid <- expand.grid(correlations, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
  for (i in seq_len(nrow(cor_grid))) {
    do.call(phase18_animal_relmat_q4_cor_matrix, as.list(cor_grid[i, , drop = FALSE]))
  }
  betas <- list(
    beta_mu1_intercept = beta_mu1_intercept, beta_mu1_x = beta_mu1_x,
    beta_mu2_intercept = beta_mu2_intercept, beta_mu2_x = beta_mu2_x,
    beta_sigma1_intercept = beta_sigma1_intercept, beta_sigma1_z = beta_sigma1_z,
    beta_sigma2_intercept = beta_sigma2_intercept, beta_sigma2_z = beta_sigma2_z
  )
  for (nm in names(betas)) check(betas[[nm]], nm, size = NULL)
  conditions <- expand.grid(
    structured_surface = structured_surface, matrix_argument = matrix_argument,
    n_level = as.integer(n_level), n_per_level = as.integer(n_per_level),
    matrix_decay = matrix_decay, matrix_jitter = matrix_jitter,
    sd_mu1 = sd_mu1, sd_mu2 = sd_mu2, sd_sigma1 = sd_sigma1, sd_sigma2 = sd_sigma2,
    cor_mu1_mu2 = cor_mu1_mu2, cor_mu1_sigma1 = cor_mu1_sigma1,
    cor_mu1_sigma2 = cor_mu1_sigma2, cor_mu2_sigma1 = cor_mu2_sigma1,
    cor_mu2_sigma2 = cor_mu2_sigma2, cor_sigma1_sigma2 = cor_sigma1_sigma2,
    rho12 = rho12, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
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

phase18_dgp_animal_relmat_q4 <- function(
  n_level,
  n_per_level,
  surface = c('animal', 'relmat'),
  matrix_argument = c('precision', 'covariance', 'pedigree'),
  matrix_decay = 0.32,
  matrix_jitter = 0.12,
  beta_mu1 = c('(Intercept)' = 0.20, x = 0.28),
  beta_mu2 = c('(Intercept)' = -0.15, x = -0.22),
  beta_sigma1 = c('(Intercept)' = -1.05, z = 0.12),
  beta_sigma2 = c('(Intercept)' = -1.10, z = -0.10),
  sd_struct = c(mu1 = 0.42, mu2 = 0.36, sigma1 = 0.16, sigma2 = 0.14),
  cor_struct = phase18_animal_relmat_q4_cor_matrix(),
  rho12 = -0.08,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  check <- phase18_animal_relmat_q4_check
  check(n_level, 'n_level', 'count')
  check(n_per_level, 'n_per_level', 'count')
  if (missing(surface)) surface <- 'animal'
  if (missing(matrix_argument)) matrix_argument <- 'precision'
  phase18_animal_relmat_q4_mode(surface, 'surface', c('animal', 'relmat'))
  phase18_animal_relmat_q4_mode(matrix_argument, 'matrix_argument', c('precision', 'covariance', 'pedigree'))
  surface <- match.arg(surface)
  matrix_argument <- match.arg(matrix_argument)
  if (identical(matrix_argument, 'pedigree') && !identical(surface, 'animal')) {
    stop('`matrix_argument = "pedigree"` is only available for `surface = "animal"`.', call. = FALSE)
  }
  if (matrix_argument == 'pedigree' && n_level < 2L) {
    stop('`n_level` must be at least 2 for a pedigree.', call. = FALSE)
  }
  phase18_animal_relmat_q4_metadata(seed, cell_id, replicate)
  check(matrix_decay, 'matrix_decay', 'decay')
  check(matrix_jitter, 'matrix_jitter', 'jitter')
  check(rho12, 'rho12', 'correlation')
  check(beta_mu1, 'beta_mu1', size = 2L)
  check(beta_mu2, 'beta_mu2', size = 2L)
  check(beta_sigma1, 'beta_sigma1', size = 2L)
  check(beta_sigma2, 'beta_sigma2', size = 2L)
  beta_mu1 <- phase18_named_pair(beta_mu1, c('(Intercept)', 'x'), 'beta_mu1')
  beta_mu2 <- phase18_named_pair(beta_mu2, c('(Intercept)', 'x'), 'beta_mu2')
  beta_sigma1 <- phase18_named_pair(beta_sigma1, c('(Intercept)', 'z'), 'beta_sigma1')
  beta_sigma2 <- phase18_named_pair(beta_sigma2, c('(Intercept)', 'z'), 'beta_sigma2')
  sd_struct <- phase18_animal_relmat_q4_sd_vector(sd_struct)
  cor_struct <- phase18_animal_relmat_q4_validate_cor(cor_struct)

  draw <- function() {
    id_levels <- paste0('id', seq_len(n_level))
    pedigree <- NULL
    if (identical(matrix_argument, 'pedigree')) {
      pedigree <- phase18_animal_relmat_q4_pedigree(id_levels)
      K <- drmTMB:::drm_pedigree_additive_relationship(pedigree)
    } else {
      K <- outer(seq_len(n_level), seq_len(n_level), function(i, j) matrix_decay^abs(i - j))
      diag(K) <- diag(K) + matrix_jitter
      dimnames(K) <- list(id_levels, id_levels)
    }
    Q <- solve(K)
    covariance <- diag(sd_struct) %*% cor_struct %*% diag(sd_struct)
    effect <- t(chol(K)) %*%
      matrix(stats::rnorm(n_level * 4L), nrow = n_level) %*% chol(covariance)
    dimnames(effect) <- list(id_levels, names(sd_struct))
    id <- rep(id_levels, each = n_per_level)
    n <- length(id)
    x <- rep(seq(-1, 1, length.out = n_per_level), n_level)
    z <- rep(rep(c(-0.5, 0.5), length.out = n_per_level), n_level)
    mu1 <- unname(beta_mu1[['(Intercept)']] + beta_mu1[['x']] * x + effect[id, 'mu1'])
    mu2 <- unname(beta_mu2[['(Intercept)']] + beta_mu2[['x']] * x + effect[id, 'mu2'])
    log_sigma1 <- unname(beta_sigma1[['(Intercept)']] + beta_sigma1[['z']] * z + effect[id, 'sigma1'])
    log_sigma2 <- unname(beta_sigma2[['(Intercept)']] + beta_sigma2[['z']] * z + effect[id, 'sigma2'])
    sigma1 <- exp(log_sigma1)
    sigma2 <- exp(log_sigma2)
    e1 <- stats::rnorm(n)
    e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(n)
    dat <- data.frame(
      y1 = mu1 + sigma1 * e1, y2 = mu2 + sigma2 * e2, x = x, z = z,
      id = factor(id, levels = id_levels), mu1 = mu1, mu2 = mu2,
      log_sigma1 = log_sigma1, log_sigma2 = log_sigma2,
      sigma1 = sigma1, sigma2 = sigma2, rho12 = rho12,
      residual_covariance = rho12 * sigma1 * sigma2,
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    attr(dat, 'truth') <- list(
      surface = 'animal_relmat_q4', structured_surface = surface,
      matrix_argument = matrix_argument, beta_mu1 = beta_mu1, beta_mu2 = beta_mu2,
      beta_sigma1 = beta_sigma1, beta_sigma2 = beta_sigma2,
      sd_struct = sd_struct, cor_struct = cor_struct, rho12 = rho12,
      K = K, Q = Q, pedigree = pedigree, n_level = n_level,
      n_per_level = n_per_level, matrix_decay = matrix_decay, matrix_jitter = matrix_jitter
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_animal_relmat_q4_cor_matrix <- function(
  cor_mu1_mu2 = 0.35,
  cor_mu1_sigma1 = 0.12,
  cor_mu1_sigma2 = -0.08,
  cor_mu2_sigma1 = 0.10,
  cor_mu2_sigma2 = 0.18,
  cor_sigma1_sigma2 = 0.30
) {
  values <- list(
    cor_mu1_mu2 = cor_mu1_mu2, cor_mu1_sigma1 = cor_mu1_sigma1,
    cor_mu1_sigma2 = cor_mu1_sigma2, cor_mu2_sigma1 = cor_mu2_sigma1,
    cor_mu2_sigma2 = cor_mu2_sigma2, cor_sigma1_sigma2 = cor_sigma1_sigma2
  )
  for (nm in names(values)) phase18_animal_relmat_q4_check(values[[nm]], nm, 'correlation')
  endpoints <- c('mu1', 'mu2', 'sigma1', 'sigma2')
  corr <- diag(1, 4L)
  dimnames(corr) <- list(endpoints, endpoints)
  corr['mu1', 'mu2'] <- corr['mu2', 'mu1'] <- cor_mu1_mu2
  corr['mu1', 'sigma1'] <- corr['sigma1', 'mu1'] <- cor_mu1_sigma1
  corr['mu1', 'sigma2'] <- corr['sigma2', 'mu1'] <- cor_mu1_sigma2
  corr['mu2', 'sigma1'] <- corr['sigma1', 'mu2'] <- cor_mu2_sigma1
  corr['mu2', 'sigma2'] <- corr['sigma2', 'mu2'] <- cor_mu2_sigma2
  corr['sigma1', 'sigma2'] <- corr['sigma2', 'sigma1'] <- cor_sigma1_sigma2
  phase18_animal_relmat_q4_validate_cor(corr)
}

phase18_animal_relmat_q4_sd_vector <- function(sd_struct) {
  endpoints <- c('mu1', 'mu2', 'sigma1', 'sigma2')
  if (!is.numeric(sd_struct) || !is.null(dim(sd_struct)) ||
      length(sd_struct) != length(endpoints) || any(!is.finite(sd_struct)) ||
      any(sd_struct <= 0)) {
    stop('`sd_struct` must contain four positive finite numbers.', call. = FALSE)
  }
  if (!is.null(names(sd_struct)) && all(endpoints %in% names(sd_struct))) {
    sd_struct <- sd_struct[endpoints]
  }
  stats::setNames(as.numeric(sd_struct), endpoints)
}

phase18_animal_relmat_q4_validate_cor <- function(cor_struct) {
  endpoints <- c('mu1', 'mu2', 'sigma1', 'sigma2')
  if (!is.matrix(cor_struct) || !is.numeric(cor_struct) ||
      !identical(dim(cor_struct), c(4L, 4L)) || any(!is.finite(cor_struct))) {
    stop('`cor_struct` must be a finite 4 by 4 numeric correlation matrix.', call. = FALSE)
  }
  if (!is.null(rownames(cor_struct)) && all(endpoints %in% rownames(cor_struct))) {
    cor_struct <- cor_struct[endpoints, , drop = FALSE]
  }
  if (!is.null(colnames(cor_struct)) && all(endpoints %in% colnames(cor_struct))) {
    cor_struct <- cor_struct[, endpoints, drop = FALSE]
  }
  dimnames(cor_struct) <- list(endpoints, endpoints)
  if (max(abs(cor_struct - t(cor_struct))) > 1e-10) {
    stop('`cor_struct` must be symmetric.', call. = FALSE)
  }
  if (max(abs(diag(cor_struct) - 1)) > 1e-10) {
    stop('`cor_struct` must have a unit diagonal.', call. = FALSE)
  }
  if (any(abs(cor_struct[row(cor_struct) != col(cor_struct)]) >= 1)) {
    stop('`cor_struct` off-diagonal entries must lie strictly between -1 and 1.', call. = FALSE)
  }
  if (min(eigen(cor_struct, symmetric = TRUE, only.values = TRUE)$values) <= 0 ||
      !tryCatch({ chol(cor_struct); TRUE }, error = function(e) FALSE)) {
    stop('`cor_struct` must be positive definite.', call. = FALSE)
  }
  cor_struct
}

phase18_animal_relmat_q4_pedigree <- function(id_levels) {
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
    for (i in seq.int(3L, length(id_levels))) {
      dam[[i]] <- id_levels[[i - 2L]]
      sire[[i]] <- id_levels[[i - 1L]]
    }
  }
  data.frame(id = id_levels, dam = dam, sire = sire, stringsAsFactors = FALSE)
}
