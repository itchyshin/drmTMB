phase18_binomial_fe_numeric <- function(x) {
  is.numeric(x) && !is.object(x) && is.null(dim(x)) &&
    length(x) > 0L && all(is.finite(x))
}

phase18_binomial_fe_count <- function(x, scalar = TRUE, minimum = 1L) {
  phase18_binomial_fe_numeric(x) && (!scalar || length(x) == 1L) &&
    all(x >= minimum & x <= .Machine$integer.max & x == floor(x))
}

phase18_binomial_fe_metadata <- function(seed, cell_id, replicate) {
  if (!is.null(seed) && !phase18_binomial_fe_count(seed, minimum = 0L)) {
    stop('`seed` must be NULL or one non-negative finite integer.', call. = FALSE)
  }
  if (!is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be one non-empty character string or NA_character_.', call. = FALSE)
  }
  missing_rep <- is.numeric(replicate) && !is.object(replicate) &&
    is.null(dim(replicate)) && length(replicate) == 1L &&
    is.na(replicate) && !is.nan(replicate)
  if (!missing_rep && !phase18_binomial_fe_count(replicate)) {
    stop('`replicate` must be one positive integer or NA_integer_.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_binomial_fe_conditions <- function(
  encoding = c('binary', 'cbind'),
  n = c(240L, 480L),
  trial_min = c(8L, 20L),
  trial_max = c(12L, 30L),
  beta_mu_intercept = -0.20,
  beta_mu_x = 0.60
) {
  encoding <- phase18_binomial_fe_encoding(encoding, several.ok = TRUE)
  if (!phase18_binomial_fe_count(n, scalar = FALSE)) {
    stop('`n` must contain positive finite whole numbers.', call. = FALSE)
  }
  if (length(trial_min) != length(trial_max)) {
    stop('`trial_min` and `trial_max` must have the same length.', call. = FALSE)
  }
  if (!phase18_binomial_fe_count(trial_min, scalar = FALSE) ||
      !phase18_binomial_fe_count(trial_max, scalar = FALSE) ||
      any(trial_max < trial_min)) {
    stop('`trial_min` and `trial_max` must define positive integer ranges.', call. = FALSE)
  }
  for (key in c('beta_mu_intercept', 'beta_mu_x')) {
    value <- if (key == 'beta_mu_intercept') beta_mu_intercept else beta_mu_x
    if (!phase18_binomial_fe_numeric(value) || length(n) %% length(value) != 0L) {
      stop('`', key, '` must be finite numeric values with length dividing length(n).', call. = FALSE)
    }
  }
  trial_min <- as.integer(trial_min)
  trial_max <- as.integer(trial_max)
  base <- expand.grid(
    n = as.integer(n), KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  base$beta_mu_intercept <- beta_mu_intercept
  base$beta_mu_x <- beta_mu_x
  pieces <- list()
  if ('binary' %in% encoding) {
    binary_rows <- base
    binary_rows$encoding <- 'binary'
    binary_rows$trial_min <- NA_integer_
    binary_rows$trial_max <- NA_integer_
    pieces$binary <- binary_rows
  }
  if ('cbind' %in% encoding) {
    trial_bands <- data.frame(trial_min = trial_min, trial_max = trial_max)
    cbind_rows <- merge(base, trial_bands, all = TRUE, sort = FALSE)
    cbind_rows$encoding <- 'cbind'
    pieces$cbind <- cbind_rows
  }
  out <- do.call(rbind, pieces)
  row.names(out) <- NULL
  out[c('encoding', 'n', 'trial_min', 'trial_max', 'beta_mu_intercept', 'beta_mu_x')]
}

phase18_dgp_binomial_fe <- function(
  n,
  encoding = c('binary', 'cbind'),
  beta_mu = c('(Intercept)' = -0.20, x = 0.60),
  trial_min = 8L,
  trial_max = 12L,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n) || !phase18_binomial_fe_count(n)) {
    stop('`n` must be a positive whole number (one finite integer).', call. = FALSE)
  }
  if (missing(encoding)) encoding <- 'binary'
  encoding <- phase18_binomial_fe_encoding(encoding)
  if (!phase18_binomial_fe_numeric(beta_mu) || length(beta_mu) != 2L ||
      (!is.null(names(beta_mu)) && anyNA(names(beta_mu)))) {
    stop('`beta_mu` must contain two finite numeric coefficients for (Intercept) and x.', call. = FALSE)
  }
  beta_mu <- phase18_named_pair(beta_mu, c('(Intercept)', 'x'), 'beta_mu')
  phase18_binomial_fe_metadata(seed, cell_id, replicate)
  missing_bound <- function(x) {
    is.numeric(x) && !is.object(x) && is.null(dim(x)) && length(x) == 1L &&
      is.na(x) && !is.nan(x)
  }
  # Binary registry rows use two missing integer bounds.
  if (identical(encoding, 'cbind') ||
      !(missing_bound(trial_min) && missing_bound(trial_max))) {
    phase18_binomial_fe_assert_trial_range(trial_min, trial_max)
  }

  draw <- function() {
    x <- stats::rnorm(n)
    eta_mu <- unname(beta_mu[['(Intercept)']] + beta_mu[['x']] * x)
    if (any(!is.finite(eta_mu))) {
      stop('`beta_mu` produced a non-finite linear predictor.', call. = FALSE)
    }
    mu <- stats::plogis(eta_mu)
    if (any(!is.finite(mu) | mu < 0 | mu > 1)) {
      stop('Binomial probabilities must be finite and in [0, 1].', call. = FALSE)
    }
    if (identical(encoding, 'binary')) {
      y01 <- stats::rbinom(n, size = 1L, prob = mu)
      dat <- data.frame(
        y01 = y01, x = x, eta_mu = eta_mu, mu = mu, trials = 1L,
        encoding = encoding, cell_id = cell_id, replicate = replicate,
        stringsAsFactors = FALSE
      )
    } else {
      # sample(k, ...) samples 1:k rather than the singleton value k.
      trials <- if (trial_min == trial_max) {
        rep.int(as.integer(trial_min), n)
      } else {
        sample(seq.int(trial_min, trial_max), n, replace = TRUE)
      }
      success <- stats::rbinom(n, size = trials, prob = mu)
      failure <- trials - success
      dat <- data.frame(
        success = success, failure = failure, trials = trials,
        observed_prop = success / trials, x = x, eta_mu = eta_mu, mu = mu,
        encoding = encoding, cell_id = cell_id, replicate = replicate,
        stringsAsFactors = FALSE
      )
    }
    attr(dat, 'truth') <- list(
      surface = 'binomial_fixed_effect', encoding = encoding, beta_mu = beta_mu,
      n = n,
      trial_min = if (identical(encoding, 'cbind')) trial_min else NA_integer_,
      trial_max = if (identical(encoding, 'cbind')) trial_max else NA_integer_
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_binomial_fe_encoding <- function(encoding, several.ok = FALSE) {
  choices <- c('binary', 'cbind')
  if (!is.logical(several.ok) || !is.null(dim(several.ok)) ||
      length(several.ok) != 1L || is.na(several.ok)) {
    stop('`several.ok` must be one non-missing logical value.', call. = FALSE)
  }
  if (missing(encoding) || !is.character(encoding) || !is.null(dim(encoding)) ||
      !length(encoding) || anyNA(encoding) || any(!encoding %in% choices) ||
      (!several.ok && length(encoding) != 1L)) {
    stop('`encoding` must be ', if (several.ok) 'one or more of ' else 'one of ',
         paste(choices, collapse = ', '), '.', call. = FALSE)
  }
  unique(encoding)
}

phase18_binomial_fe_assert_trial_range <- function(trial_min, trial_max) {
  if (missing(trial_min) || missing(trial_max) ||
      !phase18_binomial_fe_count(trial_min) ||
      !phase18_binomial_fe_count(trial_max) || trial_max < trial_min) {
    stop('`trial_min` and `trial_max` must define one positive integer range.', call. = FALSE)
  }
  invisible(TRUE)
}
