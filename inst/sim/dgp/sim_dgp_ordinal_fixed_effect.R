phase18_ordinal_fe_numeric <- function(x) {
  is.numeric(x) && !is.object(x) && is.null(dim(x)) &&
    length(x) > 0L && all(is.finite(x))
}

phase18_ordinal_fe_count <- function(x, minimum = 1L, scalar = TRUE) {
  phase18_ordinal_fe_numeric(x) && (!scalar || length(x) == 1L) &&
    all(x >= minimum & x <= .Machine$integer.max & x == floor(x))
}

phase18_ordinal_fe_metadata <- function(seed, cell_id, replicate) {
  if (!is.null(seed) && !phase18_ordinal_fe_count(seed, minimum = 0L)) {
    stop('`seed` must be NULL or one non-negative finite integer.', call. = FALSE)
  }
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop('`cell_id` must be one non-empty character string or NA_character_.', call. = FALSE)
  }
  missing_rep <- is.numeric(replicate) && !is.object(replicate) &&
    is.null(dim(replicate)) && length(replicate) == 1L &&
    is.na(replicate) && !is.nan(replicate)
  if (!missing_rep && !phase18_ordinal_fe_count(replicate)) {
    stop('`replicate` must be one positive integer or NA_integer_.', call. = FALSE)
  }
  invisible(TRUE)
}

phase18_ordinal_fe_conditions <- function(
  n = c(240L, 720L),
  n_category = c(3L, 5L),
  beta_mu_x = c(0, 0.75),
  cutpoint_pattern = c('balanced', 'close')
) {
  cutpoint_pattern <- phase18_ordinal_cutpoint_pattern(cutpoint_pattern, several.ok = TRUE)
  if (!phase18_ordinal_fe_count(n, scalar = FALSE)) {
    stop('`n` must contain positive finite whole numbers.', call. = FALSE)
  }
  if (!phase18_ordinal_fe_count(n_category, minimum = 3L, scalar = FALSE)) {
    stop('`n_category` must contain integers of at least 3.', call. = FALSE)
  }
  if (!phase18_ordinal_fe_numeric(beta_mu_x)) {
    stop('`beta_mu_x` must be a non-empty finite numeric vector.', call. = FALSE)
  }
  expand.grid(
    n = as.integer(n), n_category = as.integer(n_category), beta_mu_x = beta_mu_x,
    cutpoint_pattern = cutpoint_pattern, KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
}

phase18_dgp_ordinal_fe <- function(
  n,
  n_category = 3L,
  beta_mu = c(x = 0.75),
  cutpoint_pattern = c('balanced', 'close'),
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n) || !phase18_ordinal_fe_count(n)) {
    stop('`n` must be a positive whole number (one finite integer).', call. = FALSE)
  }
  if (!phase18_ordinal_fe_count(n_category, minimum = 3L)) {
    stop('`n_category` must be one integer of at least 3.', call. = FALSE)
  }
  n_category <- as.integer(n_category)
  beta_mu <- phase18_ordinal_beta_mu(beta_mu)
  if (missing(cutpoint_pattern)) cutpoint_pattern <- 'balanced'
  cutpoint_pattern <- phase18_ordinal_cutpoint_pattern(cutpoint_pattern)
  phase18_ordinal_fe_metadata(seed, cell_id, replicate)

  draw <- function() {
    x <- stats::rnorm(n)
    eta_mu <- unname(beta_mu[['x']] * x)
    levels <- phase18_ordinal_levels(n_category)
    cutpoints <- phase18_ordinal_cutpoints(n_category, cutpoint_pattern, levels)
    prob <- phase18_ordinal_probabilities(eta_mu, cutpoints)
    draw <- vapply(
      seq_len(n),
      function(i) sample.int(n_category, size = 1L, prob = prob[i, ]),
      integer(1)
    )
    expected_score <- as.vector(prob %*% seq_len(n_category))
    dat <- data.frame(
      score = ordered(levels[draw], levels = levels), x = x, eta_mu = eta_mu,
      expected_score = expected_score, family = 'cumulative_logit',
      n_category = n_category, cutpoint_pattern = cutpoint_pattern,
      cell_id = cell_id, replicate = replicate, stringsAsFactors = FALSE
    )
    attr(dat, 'truth') <- list(
      surface = 'ordinal_fixed_effect', family = 'cumulative_logit',
      beta_mu = beta_mu, cutpoints = cutpoints, levels = levels,
      n_category = n_category, cutpoint_pattern = cutpoint_pattern, n = n
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}

phase18_ordinal_beta_mu <- function(beta_mu) {
  if (missing(beta_mu) || !phase18_ordinal_fe_numeric(beta_mu) || length(beta_mu) != 1L) {
    stop('`beta_mu` must be one finite numeric slope.', call. = FALSE)
  }
  current <- names(beta_mu)
  if (is.null(current) || identical(current, '')) {
    names(beta_mu) <- 'x'
    return(beta_mu)
  }
  if (!identical(current, 'x')) {
    stop('`beta_mu` must be unnamed or named `x`.', call. = FALSE)
  }
  beta_mu
}

phase18_ordinal_cutpoint_pattern <- function(pattern, several.ok = FALSE) {
  choices <- c('balanced', 'close')
  if (!is.logical(several.ok) || !is.null(dim(several.ok)) ||
      length(several.ok) != 1L || is.na(several.ok)) {
    stop('`several.ok` must be one non-missing logical value.', call. = FALSE)
  }
  if (missing(pattern) || !is.character(pattern) || !is.null(dim(pattern)) ||
      !length(pattern) || anyNA(pattern) || any(!pattern %in% choices) ||
      (!several.ok && length(pattern) != 1L)) {
    stop('`cutpoint_pattern` must be ', if (several.ok) 'one or more of ' else 'one of ',
         paste(choices, collapse = ', '), '.', call. = FALSE)
  }
  unique(pattern)
}

phase18_ordinal_levels <- function(n_category) {
  if (missing(n_category) || !phase18_ordinal_fe_count(n_category, minimum = 2L)) {
    stop('`n_category` must be one integer of at least 2.', call. = FALSE)
  }
  n_category <- as.integer(n_category)
  if (identical(n_category, 3L)) return(c('low', 'medium', 'high'))
  if (identical(n_category, 5L)) {
    return(c('very_low', 'low', 'medium', 'high', 'very_high'))
  }
  paste0('level_', seq_len(n_category))
}

phase18_ordinal_cutpoints <- function(
  n_category,
  pattern,
  levels = phase18_ordinal_levels(n_category)
) {
  if (missing(n_category) || !phase18_ordinal_fe_count(n_category, minimum = 2L)) {
    stop('`n_category` must be one integer of at least 2.', call. = FALSE)
  }
  if (missing(pattern)) stop('`cutpoint_pattern` is required.', call. = FALSE)
  pattern <- phase18_ordinal_cutpoint_pattern(pattern)
  n_category <- as.integer(n_category)
  if (!is.character(levels) || !is.null(dim(levels)) || length(levels) != n_category ||
      anyNA(levels) || any(!nzchar(trimws(levels))) || anyDuplicated(levels)) {
    stop('`levels` must contain n_category unique, non-empty character labels.', call. = FALSE)
  }
  if (identical(pattern, 'balanced')) {
    cutpoints <- stats::qlogis(seq_len(n_category - 1L) / n_category)
  } else {
    cutpoints <- seq(-0.35, 0.35, length.out = n_category - 1L)
  }
  labels <- paste(levels[-n_category], levels[-1L], sep = '|')
  if (anyDuplicated(labels)) {
    stop('`levels` must define unique cutpoint names.', call. = FALSE)
  }
  names(cutpoints) <- labels
  cutpoints
}

phase18_ordinal_probabilities <- function(eta_mu, cutpoints) {
  if (missing(eta_mu) || !phase18_ordinal_fe_numeric(eta_mu)) {
    stop('`eta_mu` must be a non-empty finite numeric vector.', call. = FALSE)
  }
  if (missing(cutpoints) || !phase18_ordinal_fe_numeric(cutpoints) ||
      any(diff(cutpoints) <= 0)) {
    stop('`cutpoints` must be a non-empty, finite, strictly increasing numeric vector.', call. = FALSE)
  }
  cumulative <- stats::plogis(
    matrix(cutpoints, nrow = length(eta_mu), ncol = length(cutpoints), byrow = TRUE) - eta_mu
  )
  prob <- cbind(
    cumulative[, 1L],
    cumulative[, -1L, drop = FALSE] - cumulative[, -ncol(cumulative), drop = FALSE],
    1 - cumulative[, ncol(cumulative)]
  )
  prob <- pmax(prob, 0)
  total <- rowSums(prob)
  if (any(!is.finite(prob)) || any(!is.finite(total) | total <= 0)) {
    stop('Ordinal probabilities must be finite with positive row sums.', call. = FALSE)
  }
  prob / total
}
