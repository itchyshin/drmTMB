phase18_animal_mu_slope_number <- function(x, name, size = 1L, positive = FALSE) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (!is.null(size) && length(x) != size) || any(!is.finite(x)) ||
      (positive && any(x <= 0))) {
    stop('`', name, '` must contain ', if (positive) 'positive ' else '',
         'finite numeric values of the required length.', call. = FALSE)
  }
  invisible(x)
}

phase18_animal_mu_slope_count <- function(x, name, minimum, grid = FALSE) {
  phase18_animal_mu_slope_number(x, name, if (grid) NULL else 1L)
  if (any(x != trunc(x)) || any(x < minimum) || any(x > .Machine$integer.max)) {
    stop('`', name, '` must be a whole number of at least ', minimum, '.', call. = FALSE)
  }
  invisible(x)
}

phase18_animal_mu_slope_metadata <- function(seed, cell_id, replicate) {
  if (!is.null(seed)) {
    phase18_animal_mu_slope_number(seed, 'seed')
    if (seed != trunc(seed) || abs(seed) > .Machine$integer.max) {
      stop('`seed` must be NULL or a finite integer-like scalar.', call. = FALSE)
    }
  }
  if (!is.character(cell_id) || length(cell_id) != 1L || !is.null(dim(cell_id)) ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be a non-empty character scalar or NA_character_.', call. = FALSE)
  }
  if (!is.numeric(replicate) || length(replicate) != 1L || !is.null(dim(replicate)) ||
      is.nan(replicate)) {
    stop('`replicate` must be a positive integer or NA_integer_.', call. = FALSE)
  }
  if (!is.na(replicate)) phase18_animal_mu_slope_count(replicate, 'replicate', 1L)
  invisible(NULL)
}

phase18_animal_mu_slope_conditions <- function(
  n_id = c(8L, 12L),
  n_each = c(7L, 9L),
  sd_intercept = 0.55,
  sd_slope = 0.32,
  beta_mu_intercept = 0.25,
  beta_mu_x = 0.45,
  sigma = 0.22
) {
  phase18_animal_mu_slope_count(n_id, 'n_id', 3L, TRUE)
  phase18_animal_mu_slope_count(n_each, 'n_each', 2L, TRUE)
  values <- list(sd_intercept = sd_intercept, sd_slope = sd_slope,
                 beta_mu_intercept = beta_mu_intercept, beta_mu_x = beta_mu_x,
                 sigma = sigma)
  for (nm in names(values)) {
    phase18_animal_mu_slope_number(values[[nm]], nm, NULL,
                                   nm %in% c('sd_intercept', 'sd_slope', 'sigma'))
    if ((length(n_id) * length(n_each)) %% length(values[[nm]]) != 0L) {
      stop('`', nm, '` must recycle exactly across conditions.', call. = FALSE)
    }
  }
  conditions <- expand.grid(
    n_id = as.integer(n_id),
    n_each = as.integer(n_each),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  conditions$sd_intercept <- sd_intercept
  conditions$sd_slope <- sd_slope
  conditions$beta_mu_intercept <- beta_mu_intercept
  conditions$beta_mu_x <- beta_mu_x
  conditions$sigma <- sigma
  conditions
}

phase18_dgp_animal_mu_slope_cell <- function(cell, seed, cell_id, replicate) {
  phase18_assert_one_row_data_frame(cell, 'cell')
  required <- c('n_id', 'n_each', 'sd_intercept', 'sd_slope',
                'beta_mu_intercept', 'beta_mu_x', 'sigma')
  missing <- setdiff(required, names(cell))
  if (length(missing) > 0L) {
    stop('`cell` must contain ', paste(missing, collapse = ', '), '.', call. = FALSE)
  }
  if (anyDuplicated(names(cell))) stop('`cell` must have unique column names.', call. = FALSE)
  for (nm in required) phase18_animal_mu_slope_number(cell[[nm]], nm)
  phase18_dgp_animal_mu_slope(
    n_id = cell$n_id[[1L]],
    n_each = cell$n_each[[1L]],
    beta_mu = c('(Intercept)' = cell$beta_mu_intercept[[1L]], x = cell$beta_mu_x[[1L]]),
    sigma = cell$sigma[[1L]],
    sd = c('(Intercept)' = cell$sd_intercept[[1L]], x = cell$sd_slope[[1L]]),
    seed = seed,
    cell_id = cell_id,
    replicate = replicate
  )
}

phase18_dgp_animal_mu_slope <- function(
  n_id,
  n_each,
  beta_mu = c('(Intercept)' = 0.25, x = 0.45),
  sigma = 0.22,
  sd = c('(Intercept)' = 0.55, x = 0.32),
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_animal_mu_slope_count(n_id, 'n_id', 3L)
  phase18_animal_mu_slope_count(n_each, 'n_each', 2L)
  phase18_animal_mu_slope_metadata(seed, cell_id, replicate)
  phase18_animal_mu_slope_number(beta_mu, 'beta_mu', 2L)
  phase18_animal_mu_slope_number(sd, 'sd', 2L, TRUE)
  phase18_animal_mu_slope_number(sigma, 'sigma', positive = TRUE)
  beta_mu <- phase18_named_pair(beta_mu, c('(Intercept)', 'x'), 'beta_mu')
  sd <- phase18_named_pair(sd, c('(Intercept)', 'x'), 'sd')
  assert_phase18_positive_number(sigma, 'sigma')

  draw <- function() {
    id_levels <- paste0('id_', seq_len(n_id))
    pedigree <- phase18_animal_mu_slope_pedigree(id_levels)
    A <- drmTMB:::drm_pedigree_additive_relationship(pedigree)
    Ainv <- solve(A)
    animal_intercept <- as.vector(
      t(chol(A)) %*% stats::rnorm(n_id, sd = sd[['(Intercept)']])
    )
    animal_slope <- as.vector(
      t(chol(A)) %*% stats::rnorm(n_id, sd = sd[['x']])
    )
    names(animal_intercept) <- id_levels
    names(animal_slope) <- id_levels
    id <- rep(id_levels, each = n_each)
    x <- rep(seq(-1, 1, length.out = n_each), times = n_id)
    mu <- unname(beta_mu[['(Intercept)']] + beta_mu[['x']] * x +
                   animal_intercept[id] + animal_slope[id] * x)
    y <- stats::rnorm(length(id), mean = mu, sd = sigma)
    dat <- data.frame(
      y = y, x = x, id = id, mu = mu, sigma = sigma,
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    attr(dat, 'truth') <- list(
      surface = 'animal_mu_slope', beta_mu = beta_mu, sigma = sigma,
      sd = stats::setNames(sd, c('animal(1 | id)', 'animal(0 + x | id)')),
      animal_intercept = animal_intercept, animal_slope = animal_slope,
      pedigree = pedigree, A = A, Ainv = Ainv, n_id = n_id, n_each = n_each
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_animal_mu_slope_pedigree <- function(id_levels) {
  if (!is.atomic(id_levels) || !is.null(dim(id_levels)) || is.logical(id_levels) ||
      (is.numeric(id_levels) && any(!is.finite(id_levels)))) {
    stop('`id_levels` must be a vector of finite, non-missing labels.', call. = FALSE)
  }
  id_levels <- as.character(id_levels)
  if (length(id_levels) < 3L || anyNA(id_levels) ||
      any(!nzchar(trimws(id_levels))) || anyDuplicated(id_levels)) {
    stop('`id_levels` must contain at least three unique non-missing labels.', call. = FALSE)
  }
  dam <- rep(NA_character_, length(id_levels))
  sire <- rep(NA_character_, length(id_levels))
  for (i in seq.int(3L, length(id_levels))) {
    dam[[i]] <- id_levels[[i - 2L]]
    sire[[i]] <- id_levels[[i - 1L]]
  }
  data.frame(id = id_levels, dam = dam, sire = sire, stringsAsFactors = FALSE)
}
