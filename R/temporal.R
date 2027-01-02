# Temporal structures deliberately have their own layout rather than using
# the sparse-precision provider interface.  The native likelihood needs the
# observed gaps, and an observation-to-state permutation lets it retain
# the user's original row order for fitted values and residuals.

empty_temporal_mu_structure <- function() {
  list(
    has = FALSE,
    type = "temporal",
    label = character(),
    group = NA_character_,
    time = NA_character_,
    structure = NA_character_,
    n_series = 0L,
    n_re = 0L,
    series_levels = character(),
    node_labels = character(),
    observation_node_index = integer(),
    observation_node_index0 = 0L,
    series_start0 = 0L,
    gap = 0L,
    occasion_levels = numeric(),
    occasion_index = integer(),
    n_occasions = 0L
  )
}

temporal_structure_name <- function(term) {
  paste("Temporal", toupper(term$structure))
}

drm_formula_has_temporal <- function(formula) {
  any(vapply(
    formula$entries,
    function(entry) {
      any(vapply(
        entry$structured,
        function(term) identical(term$type, "temporal"),
        logical(1)
      ))
    },
    logical(1)
  ))
}

extract_gaussian_mu_temporal_term <- function(entry, dpar = entry$dpar) {
  terms <- flatten_plus_terms(entry$rhs)
  is_temporal <- vapply(
    terms,
    is_structured_marker_call,
    logical(1),
    name = "temporal"
  )
  if (!any(is_temporal)) {
    return(list(rhs = entry$rhs, term = NULL))
  }
  if (sum(is_temporal) > 1L) {
    cli::cli_abort(c(
      "Only one temporal effect is implemented in {.code {dpar}}.",
      "x" = "Use one term such as {.code temporal(1 | id, time = occasion, structure = \"ar1\")} or {.code temporal(1 | id, time = elapsed, structure = \"ou\").}"
    ))
  }
  temporal_terms <- Filter(
    function(x) identical(x$type, "temporal"),
    entry$structured
  )
  if (length(temporal_terms) != 1L) {
    cli::cli_abort("Internal formula parser error while extracting {.fn temporal}.")
  }
  list(rhs = rebuild_plus_terms(terms[!is_temporal]), term = temporal_terms[[1L]])
}

validate_temporal_raw_data <- function(term, data) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  required <- c(term$group, term$time)
  missing_columns <- setdiff(required, names(data))
  if (length(missing_columns) > 0L) {
    cli::cli_abort(c(
      "{temporal_structure_name(term)} inputs must be columns in {.arg data}.",
      "x" = "Missing temporal column{?s}: {.val {missing_columns}}."
    ))
  }
  id <- data[[term$group]]
  occasion <- data[[term$time]]
  if (anyNA(id) || anyNA(occasion)) {
    cli::cli_abort(c(
      "{temporal_structure_name(term)} identifiers and times must be complete before response omission.",
      "x" = "Column{?s} {.val {required}} contain missing value{?s}.",
      "i" = "Repair {.arg id} and {.arg time} metadata before fitting."
    ))
  }
  time_is_numeric <- is.numeric(occasion) &&
    !inherits(occasion, c("Date", "POSIXt", "difftime"))
  if (!time_is_numeric || any(!is.finite(occasion))) {
    cli::cli_abort(c(
      "Temporal inputs must be finite numeric values.",
      "x" = "{.arg {term$time}} cannot be a factor, date-time value, or non-finite value."
    ))
  }
  if (term$structure %in% c("ar1", "homtoep") && any(occasion != round(occasion))) {
    cli::cli_abort(c(
      paste0("Temporal ", toupper(term$structure), " occasions must be finite integers."),
      "x" = "{.arg {term$time}} cannot be fractional for {.val {term$structure}}.",
      "i" = if (identical(term$structure, "homtoep")) "Use an integer occasion; homogeneous Toeplitz is defined by discrete lag." else "Use the original integer sampling occasion; its gaps are part of the AR1 model."
    ))
  }
  duplicate_key <- duplicated(data.frame(
    temporal_id = as.character(id),
    temporal_time = as.numeric(occasion),
    stringsAsFactors = FALSE
  ))
  if (any(duplicate_key)) {
    cli::cli_abort(c(
      "{temporal_structure_name(term)} series-time keys must be unique before response omission.",
      "x" = "{sum(duplicate_key)} duplicated {.code ({term$group}, {term$time})} key{?s} found.",
      "i" = "Use one response per series and occasion, or aggregate the data before fitting."
    ))
  }
  invisible(NULL)
}

# Positive within-series lags that decide the lag-variation rules exactly,
# without forming the O(m^2) pairwise lag matrix of a long series. The rules
# ask whether the pooled distinct positive lags number at least `required`
# (at most 3) and, for AR1, whether any lag is odd. A series with m <= 4
# distinct times contributes its full pairwise set. A longer series already
# has m - 1 >= 4 distinct lags from its first time, so three of them decide
# the count rule; an odd lag exists exactly when the integer times have mixed
# parity, and the first such time supplies an odd witness.
temporal_lag_witnesses <- function(time_series) {
  x <- sort(unique(as.numeric(time_series)))
  m <- length(x)
  if (m < 2L) {
    return(numeric())
  }
  if (m <= 4L) {
    lags <- abs(outer(x, x, "-"))
    return(lags[upper.tri(lags, diag = FALSE)])
  }
  witnesses <- x[2:4] - x[[1L]]
  parity <- x %% 2
  mixed <- which(parity != parity[[1L]])
  if (length(mixed) > 0L) {
    witnesses <- c(witnesses, x[[mixed[[1L]]]] - x[[1L]])
  }
  witnesses
}

# The first phylogenetic-temporal provider is additive: a stable phylogenetic
# intercept plus independent OU paths within each species.  It is intentionally
# distinct from the later separable phylogeny-by-OU field.
validate_phylo_temporal_ou_pair <- function(temporal_term, phylo_term, data, env) {
  if (is.null(temporal_term) || is.null(phylo_term)) {
    return(FALSE)
  }
  if (!identical(temporal_term$structure, "ou")) {
    cli::cli_abort(c(
      "The paired {.fn phylo} plus {.fn temporal} provider requires {.code structure = \"ou\"}.",
      "i" = "Use independent AR1 without {.fn phylo}, or use {.code phylo(1 | species, tree = tree) + temporal(1 | species, time = elapsed, structure = \"ou\")} for this first combined slice."
    ))
  }
  if (!identical(phylo_term$type, "phylo") ||
      !identical(phylo_term$coef_names, "(Intercept)") ||
      !is.null(phylo_term$covariance_label)) {
    cli::cli_abort(c(
      "The paired phylogenetic-temporal provider requires an unlabelled {.code phylo(1 | species, tree = tree)} intercept.",
      "i" = "Phylogenetic slopes and covariance-block labels are deferred for this combined slice."
    ))
  }
  if (!identical(temporal_term$group, phylo_term$group)) {
    cli::cli_abort(c(
      "Paired {.fn phylo} and {.fn temporal} terms must use the same grouping ID.",
      "x" = "The phylogenetic group is {.val {phylo_term$group}} but the temporal group is {.val {temporal_term$group}}.",
      "i" = "Use {.code phylo(1 | species, tree = tree) + temporal(1 | species, time = elapsed, structure = \"ou\")} with the same {.code species} column."
    ))
  }
  validate_temporal_raw_data(temporal_term, data)
  species <- as.character(data[[temporal_term$group]])
  if (length(unique(species)) < 3L) {
    cli::cli_abort(c(
      "The paired phylogenetic-temporal OU model requires at least three observed species.",
      "i" = "Supply repeated observations from at least three tree tips."
    ))
  }
  tree <- evaluate_phylo_tree(phylo_term$tree, env)
  # Refuse extra tips before validate_phylo_tree(), which would otherwise
  # announce that it prunes them and the next check would then refuse the fit.
  if (inherits(tree, "phylo")) {
    extra_tips <- setdiff(tree$tip.label, unique(species))
    if (length(extra_tips) > 0L) {
      cli::cli_abort(c(
        "The paired phylogenetic-temporal OU model requires tree tips to match the observed species.",
        "x" = "The tree has {length(extra_tips)} tip{?s} with no observations, for example {.val {utils::head(extra_tips, 3L)}}.",
        "i" = "Prune first, for example {.code tree <- ape::keep.tip(tree, unique(as.character(data$species)))}, then refit."
      ))
    }
  }
  tree_info <- validate_phylo_tree(tree, species = species)
  if (!setequal(tree_info$tip_label, unique(species)) ||
      length(tree_info$tip_label) != length(unique(species))) {
    cli::cli_abort(c(
      "The paired phylogenetic-temporal OU model requires tree tips to match the observed species.",
      "i" = "Prune the tree or supply data for the matching set of tips before fitting."
    ))
  }
  elapsed <- as.numeric(data[[temporal_term$time]])
  by_species <- split(elapsed, species)
  n_times <- vapply(by_species, function(x) length(unique(x)), integer(1))
  if (any(n_times < 2L)) {
    bad <- names(n_times)[n_times < 2L]
    cli::cli_abort(c(
      "Each species in the paired phylogenetic-temporal OU model needs at least two distinct times.",
      "x" = "Insufficient time variation for {.val {bad}}."
    ))
  }
  lags <- unlist(lapply(by_species, temporal_lag_witnesses), use.names = FALSE)
  lags <- sort(unique(lags[lags > 0]))
  if (length(lags) < 3L) {
    cli::cli_abort(c(
      "The paired phylogenetic-temporal OU model requires at least three distinct positive lags.",
      "x" = "Found {.val {lags}}.",
      "i" = "Keep genuine elapsed-time gaps and collect more distinct within-species intervals."
    ))
  }
  TRUE
}

validate_temporal_gaussian_terms <- function(
  term,
  mu_re,
  sigma_re,
  sigma_rhs,
  data,
  paired_phylo_stable = FALSE
) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  if (!is_intercept_one(sigma_rhs) || length(sigma_re$terms) > 0L) {
    cli::cli_abort(c(
      "{temporal_structure_name(term)} Gaussian models currently require {.code sigma ~ 1}.",
      "i" = "Use a constant residual SD while temporal effects are fitted."
    ))
  }
  if (identical(term$structure, "homtoep") && length(mu_re$terms) > 0L) {
    cli::cli_abort(c(
      "Temporal HOMTOEP currently does not allow an ordinary random intercept.",
      "i" = "Fit the direct temporal process alone while the first Toeplitz provider is validated."
    ))
  }
  if (isTRUE(paired_phylo_stable) && length(mu_re$terms) > 0L) {
    cli::cli_abort(c(
      "The paired phylogenetic-temporal OU model does not allow an ordinary random intercept.",
      "i" = "The stable between-species component is already {.code phylo(1 | species, tree = tree)}."
    ))
  }
  if (length(mu_re$terms) > 1L) {
    cli::cli_abort(c(
      "{temporal_structure_name(term)} models allow at most one ordinary random intercept.",
      "x" = "Additional ordinary random effects are not implemented with {.fn temporal}."
    ))
  }
  if (length(mu_re$terms) == 1L) {
    ordinary <- mu_re$terms[[1L]]
    if (
      !identical(ordinary$type, "intercept") ||
        !is.null(ordinary$covariance_label) ||
        !identical(ordinary$group, term$group)
    ) {
      cli::cli_abort(c(
        "The ordinary random effect paired with {.fn temporal} must be {.code (1 | id)} using the same ID.",
        "x" = "Temporal group is {.val {term$group}}; requested ordinary term is {.code {ordinary$label}}.",
        "i" = "Use either no ordinary random effect or {.code (1 | {term$group})}."
      ))
    }
    if (length(unique(as.character(data[[term$group]]))) < 2L) {
      cli::cli_abort(c(
        "A {tolower(temporal_structure_name(term))} model with an ordinary random intercept requires multiple series.",
        "i" = "Fit the temporal process without an ordinary intercept for one series, or provide observations from at least two IDs."
      ))
    }
  }
  invisible(NULL)
}

temporal_integer_gcd <- function(a, b) {
  # Pairwise lag witnesses can span several valid integer transitions and
  # exceed the native integer range. Do not narrow them before Euclid's step.
  a <- abs(as.numeric(a))
  b <- abs(as.numeric(b))
  while (b > 0) {
    remainder <- a %% b
    a <- b
    b <- remainder
  }
  # Keep the previous integer result type whenever the value fits.
  if (length(a) == 1L && is.finite(a) &&
      a <= .Machine$integer.max && a == trunc(a)) {
    a <- as.integer(a)
  }
  a
}

build_temporal_mu_structure <- function(term, data, has_ordinary_intercept = FALSE, paired_phylo_stable = FALSE) {
  if (is.null(term)) {
    return(empty_temporal_mu_structure())
  }
  validate_temporal_raw_data(term, data)
  id <- as.character(data[[term$group]])
  occasion <- as.numeric(data[[term$time]])
  series_levels <- unique(id)
  series_index <- match(id, series_levels)
  original_row <- seq_along(id)
  ordering <- order(series_index, occasion, original_row, method = "radix")
  ordered_series <- series_index[ordering]
  ordered_time <- occasion[ordering]
  occasion_levels <- numeric()
  occasion_index <- integer(length(occasion))
  if (identical(term$structure, "homtoep")) {
    occasion_levels <- sort(unique(occasion))
    n_occasions <- length(occasion_levels)
    if (n_occasions > 12L) {
      cli::cli_abort(c(
        "Temporal HOMTOEP supports at most 12 common occasions.",
        "x" = "Found {n_occasions} distinct retained occasions.",
        "i" = "Use AR1 or OU for a longer time series, or predeclare a coarser common schedule."
      ))
    }
    if (n_occasions < 3L) {
      cli::cli_abort(c(
        "Temporal HOMTOEP needs at least three common occasions.",
        "x" = "Found {n_occasions} retained occasions.",
        "i" = "Use AR1 or OU when the design has fewer than three repeated occasions."
      ))
    }
    if (length(unique(diff(occasion_levels))) != 1L) {
      cli::cli_abort(c(
        "Temporal HOMTOEP occasions must be equally spaced.",
        "x" = "Retained occasions are {.val {occasion_levels}}.",
        "i" = "Use OU for irregular elapsed time."
      ))
    }
    series_schedule <- split(ordered_time, ordered_series)
    complete <- vapply(series_schedule, identical, logical(1), y = occasion_levels)
    if (!all(complete)) {
      incomplete_series <- series_levels[which(!complete)]
      cli::cli_abort(c(
        "Temporal HOMTOEP requires every ID to retain the complete retained schedule.",
        "x" = "Incomplete series: {.val {incomplete_series}}.",
        "i" = "Use OU or AR1 for incomplete repeated records, or retain a common complete panel."
      ))
    }
    # The lag-(K - 1) correlation rests on one pair per series, and the
    # K - 1 free correlations need at least as many independent series to be
    # estimable at all. This is a floor, not a design recommendation: the
    # retained profile campaign qualified 80-series panels only, and its
    # 20-series stress cell already under-covered.
    if (length(series_levels) < n_occasions) {
      cli::cli_abort(c(
        "Temporal HOMTOEP needs at least as many series as occasions.",
        "x" = "Found {length(series_levels)} series for {n_occasions} occasions.",
        "i" = "Collect more series, use fewer common occasions, or fit AR1 or OU, which estimate one persistence or decay parameter."
      ))
    }
    occasion_index <- match(occasion, occasion_levels)
  }
  starts <- c(which(!duplicated(ordered_series)), length(ordering) + 1L)
  n_series <- length(series_levels)
  gap <- if (identical(term$structure, "ar1")) integer(length(ordering)) else numeric(length(ordering))
  pairwise_lags <- numeric()
  for (series in seq_len(n_series)) {
    from <- starts[[series]]
    to <- starts[[series + 1L]] - 1L
    time_series <- ordered_time[from:to]
    if (length(time_series) > 1L) {
      series_gap <- diff(time_series)
      if (any(!is.finite(series_gap))) {
        cli::cli_abort(c(
          "{temporal_structure_name(term)} requires finite within-series time gaps.",
          "i" = "Rescale {.arg {term$time}} so differences between consecutive observations are finite."
        ))
      }
      if (identical(term$structure, "ar1") &&
          any(series_gap > .Machine$integer.max)) {
        cli::cli_abort(c(
          "Temporal AR1 gaps must fit in the native integer range.",
          "x" = "A consecutive within-series gap exceeds {.val {(.Machine$integer.max)}}.",
          "i" = "Use integer sampling units that preserve the intended AR1 spacing."
        ))
      }
      gap[(from + 1L):to] <- series_gap
      pairwise_lags <- c(pairwise_lags, temporal_lag_witnesses(time_series))
    }
  }
  if (identical(term$structure, "ar1")) {
    gap <- as.integer(gap)
  }
  distinct_lags <- sort(unique(pairwise_lags[pairwise_lags > 0]))
  required_lags <- if (isTRUE(paired_phylo_stable)) 3L else if (has_ordinary_intercept) 3L else 2L
  has_required_lags <- length(distinct_lags) >= required_lags && (
    term$structure %in% c("ou", "homtoep") || any(distinct_lags %% 2L == 1L)
  )
  if (!has_required_lags) {
    is_ar1 <- identical(term$structure, "ar1")
    common_gap <- if (is_ar1) Reduce(temporal_integer_gcd, distinct_lags, 0L) else 0L
    advice <- if (common_gap > 1L && length(distinct_lags) >= required_lags) {
      c("i" = paste0(
        "Every lag is a multiple of {common_gap}. If occasions are equally spaced in ",
        "steps of {common_gap} (for example, surveys every {common_gap} years), divide ",
        "{.arg {term$time}} by {common_gap} so persistence is estimated per ",
        "{common_gap}-unit step."
      ))
    } else {
      c("i" = "Keep genuine sampling gaps and collect more distinct within-series occasions.")
    }
    cli::cli_abort(c(
      paste0("Temporal ", toupper(term$structure), " occasions do not provide the required lag variation."),
      "x" = if (is_ar1) {
        "Found distinct positive lags {.val {distinct_lags}}; this model needs at least {required_lags}, including an odd lag."
      } else {
        "Found distinct positive lags {.val {distinct_lags}}; this model needs at least {required_lags}."
      },
      advice
    ))
  }
  if (isTRUE(paired_phylo_stable) && n_series < 3L) {
    cli::cli_abort("The paired phylogenetic-temporal OU model requires at least three retained species after response omission.")
  }
  if (isTRUE(paired_phylo_stable)) {
    series_size <- tabulate(ordered_series, nbins = n_series)
    if (any(series_size < 2L)) {
      cli::cli_abort("Each species in the paired phylogenetic-temporal OU model needs at least two retained observations after response omission.")
    }
  }
  if (has_ordinary_intercept && n_series < 2L) {
    cli::cli_abort(c(
      "A {tolower(temporal_structure_name(term))} model with an ordinary random intercept requires multiple series.",
      "i" = "Fit the temporal process without an ordinary intercept for one series, or provide observations from at least two IDs."
    ))
  }
  observation_node_index <- integer(nrow(data))
  observation_node_index[ordering] <- seq_along(ordering)
  list(
    has = TRUE,
    type = "temporal",
    label = paste0("temporal(1 | ", term$group, ", time = ", term$time, ", structure = \"", term$structure, "\")"),
    group = term$group,
    time = term$time,
    structure = term$structure,
    paired_phylo_stable = isTRUE(paired_phylo_stable),
    minimum_distinct_lags = as.integer(required_lags),
    n_series = as.integer(n_series),
    n_re = as.integer(nrow(data)),
    series_levels = series_levels,
    node_labels = paste(id[ordering], occasion[ordering], sep = ":"),
    observation_node_index = observation_node_index,
    observation_node_index0 = observation_node_index - 1L,
    series_start0 = as.integer(starts - 1L),
    gap = gap,
    occasion_levels = as.numeric(occasion_levels),
    occasion_index = as.integer(occasion_index),
    n_occasions = as.integer(length(occasion_levels))
  )
}

temporal_mu_tmb_data <- function(spec) {
  temporal <- if (is.list(spec$structured)) spec$structured$temporal_mu else NULL
  if (!is.list(temporal) || !isTRUE(temporal$has)) {
    return(list(
      has_temporal_mu = 0L,
      temporal_mu_node_index = 0L,
      temporal_mu_series_start = 0L,
      temporal_mu_gap = 0L,
      temporal_mu_elapsed_gap = 0,
      temporal_mu_structure = 0L
    ))
  }
  list(
    has_temporal_mu = 1L,
    temporal_mu_node_index = temporal$observation_node_index0,
    temporal_mu_series_start = temporal$series_start0,
    # OU reads only the elapsed gap; its integer gap slot is unused, and coercing
    # very large elapsed gaps (e.g. seconds over decades) would warn spuriously.
    temporal_mu_gap = if (identical(temporal$structure, "ou")) {
      integer(length(temporal$gap))
    } else {
      as.integer(round(temporal$gap))
    },
    temporal_mu_elapsed_gap = as.numeric(temporal$gap),
    temporal_mu_structure = switch(
      temporal$structure,
      ar1 = 1L,
      ou = 2L,
      homtoep = 3L
    )
  )
}

# Levinson--Durbin map from partial autocorrelations r_m = tanh(theta_m) to
# the Toeplitz lag correlations, the order-t one-step predictor coefficients
# (row t + 1 of `ar`, lag j in column j), and the log innovation variances
# log v_t = sum_{m <= t} log(1 - r_m^2). 1 - r^2 is sech(theta)^2, and its log
# is accumulated as 2 * (log 2 - |theta| - log1p(exp(-2|theta|))), so it stays
# exact when tanh(theta) rounds to +/-1. Mirrors the native likelihood.
temporal_homtoep_levinson <- function(theta) {
  theta <- as.numeric(theta)
  K <- length(theta) + 1L
  log_sech2 <- 2 * (log(2) - abs(theta) - log1p(exp(-2 * abs(theta))))
  log_v <- c(0, cumsum(log_sech2))
  ar <- matrix(0, K, K)
  rho <- numeric(K)
  rho[[1L]] <- 1
  for (m in seq_along(theta)) {
    reflection <- tanh(theta[[m]])
    prediction <- if (m == 1L) 0 else sum(ar[m, seq_len(m - 1L)] * rho[m:2L])
    rho[[m + 1L]] <- prediction + reflection * exp(log_v[[m]])
    ar[m + 1L, m] <- reflection
    if (m > 1L) {
      previous <- ar[m, seq_len(m - 1L)]
      ar[m + 1L, seq_len(m - 1L)] <- previous - reflection * rev(previous)
    }
  }
  list(rho = rho, ar = ar, log_v = log_v)
}

temporal_homtoep_correlations <- function(theta) {
  temporal_homtoep_levinson(theta)$rho
}

temporal_homtoep_fit_levinson <- function(object) {
  temporal <- object$model$structured$temporal_mu
  if (!identical(temporal$structure, "homtoep")) {
    cli::cli_abort("Internal error: homogeneous Toeplitz covariance was requested for a different temporal structure.")
  }
  sigma <- as.numeric(stats::sigma(object))
  if (length(sigma) == 0L || any(!is.finite(sigma)) ||
      max(abs(sigma - sigma[[1L]])) > sqrt(.Machine$double.eps)) {
    cli::cli_abort("Internal homogeneous Toeplitz error: the total covariance SD must be finite and constant.")
  }
  par <- object$opt$par
  theta <- unname(par[names(par) == "theta_temporal"])
  out <- temporal_homtoep_levinson(theta)
  out$sd <- sigma[[1L]] * exp(0.5 * out$log_v)
  out
}

temporal_homtoep_series_rows <- function(object) {
  temporal <- object$model$structured$temporal_mu
  ordered_rows <- order(temporal$observation_node_index)
  lapply(seq_len(temporal$n_series), function(series) {
    nodes <- seq.int(
      temporal$series_start0[[series]] + 1L,
      temporal$series_start0[[series + 1L]]
    )
    ordered_rows[nodes]
  })
}

# Draws and whitened residuals use the same prediction-error recursion as the
# likelihood: x_t = sum_j ar[t, j] x_{t - j} + sd_t z_t is exactly
# chol(sigma^2 R) %*% z, without factorising a near-singular R.
temporal_homtoep_marginal_draw <- function(object, mu) {
  levinson <- temporal_homtoep_fit_levinson(object)
  out <- numeric(length(mu))
  for (rows in temporal_homtoep_series_rows(object)) {
    z <- stats::rnorm(length(rows))
    x <- numeric(length(rows))
    for (t in seq_along(rows)) {
      prediction <- if (t == 1L) 0 else
        sum(levinson$ar[t, seq_len(t - 1L)] * x[(t - 1L):1L])
      x[[t]] <- prediction + levinson$sd[[t]] * z[[t]]
    }
    out[rows] <- mu[rows] + x
  }
  out
}

temporal_homtoep_marginal_whiten <- function(object, response) {
  levinson <- temporal_homtoep_fit_levinson(object)
  out <- numeric(length(response))
  for (rows in temporal_homtoep_series_rows(object)) {
    x <- response[rows]
    e <- numeric(length(rows))
    for (t in seq_along(rows)) {
      prediction <- if (t == 1L) 0 else
        sum(levinson$ar[t, seq_len(t - 1L)] * x[(t - 1L):1L])
      e[[t]] <- (x[[t]] - prediction) / levinson$sd[[t]]
    }
    out[rows] <- e
  }
  out
}

drm_has_temporal_mu <- function(object) {
  is.list(object$model) &&
    is.list(object$model$structured) &&
    is.list(object$model$structured$temporal_mu) &&
    isTRUE(object$model$structured$temporal_mu$has)
}

temporal_mu_sd_label <- function(temporal) {
  if (isTRUE(temporal$paired_phylo_stable)) {
    return("sd_temporal")
  }
  paste0("temporal_sd: ", temporal$label)
}

# The paired phylogenetic-temporal OU fit names the rate by its scientific
# meaning. Other OU fits retain their formula-derived label for compatibility.
temporal_mu_decay_label <- function(temporal) {
  if (isTRUE(temporal$paired_phylo_stable)) {
    return("decay_temporal")
  }
  temporal$label
}

drm_temporal_mean_target_parm <- function(object) {
  targets <- drm_profile_targets(object)
  targets$parm[
    targets$target_class == "fixed-effect" & targets$dpar == "mu"
  ]
}

validate_temporal_wald_parm <- function(object, parm) {
  temporal <- object$model$structured$temporal_mu
  if (identical(temporal$structure, "ou")) {
    cli::cli_abort(c(
      "OU mean-coefficient Wald intervals are not yet qualified.",
      "i" = "The inherited AR1 calibration prerequisite remains unresolved; OU Wald intervals are deferred."
    ))
  }
  if (identical(temporal$structure, "homtoep")) {
    cli::cli_abort(c(
      "Homogeneous Toeplitz mean-coefficient Wald intervals are not yet qualified.",
      "i" = "Mean-coefficient likelihood profiles are qualified in the retained primary panel cells; Wald covariance and intervals remain deferred."
    ))
  }
  allowed <- drm_temporal_mean_target_parm(object)
  requested <- if (is.null(parm)) allowed else as.character(parm)
  bad <- setdiff(requested, allowed)
  if (length(bad) > 0L) {
    cli::cli_abort(c(
      "Temporal AR1 confidence intervals are currently available only for mean regression coefficients.",
      "x" = "Unsupported temporal interval target{?s}: {.val {bad}}.",
      "i" = "Use {.val {allowed}} with {.code method = \"wald\"}."
    ))
  }
  requested
}

validate_temporal_profile_parm <- function(object, parm) {
  temporal <- object$model$structured$temporal_mu
  targets <- drm_profile_targets(object)
  allowed <- drm_temporal_mean_target_parm(object)
  selected <- if (is.null(parm)) {
    targets[match(allowed, targets$parm), , drop = FALSE]
  } else {
    profile_match_confint_targets(targets, parm, fixed_only = FALSE)
  }
  bad <- selected$parm[!selected$parm %in% allowed]
  if (length(bad) > 0L) {
    temporal_structure <- toupper(object$model$structured$temporal_mu$structure)
    cli::cli_abort(c(
      "Temporal {temporal_structure} profile intervals currently support mean regression coefficients only.",
      "x" = "Unsupported temporal profile target{?s}: {.val {bad}}.",
      "i" = "Use {.val {allowed}} or compact coefficient labels such as {.val mu:x} with {.code method = \"profile\"}.",
      "i" = "Scale, correlation, variance-component, persistence, and decay intervals remain deferred."
    ))
  }
  selected$parm
}

temporal_mu_contribution <- function(object) {
  temporal <- object$model$structured$temporal_mu
  if (identical(temporal$structure, "homtoep")) {
    return(numeric(nrow(object$data)))
  }
  values <- object$random_effects$temporal$values
  unname(values[temporal$observation_node_index])
}

# AR1 transition and innovation-variance fraction over one gap, from the
# fitted link-scale theta (phi = tanh(theta)). Mirrors drm_ar1_transition_sd()
# in src/drmTMB.cpp: for |theta| >= 1 both come from log|tanh(theta)|, which
# stays accurate where tanh(theta) itself rounds to +/-1, so a fresh draw keeps
# the innovation variance the likelihood fitted.
drm_temporal_ar1_transition <- function(theta, gap) {
  if (!is.finite(theta) || abs(theta) < 1 ||
      !is.finite(gap) || gap != trunc(gap)) {
    transition <- tanh(theta)^gap
    return(c(transition = transition, variance = 1 - transition^2))
  }
  q <- exp(-2 * abs(theta))
  log_a <- gap * (log1p(-q) - log1p(q))
  sign <- if (theta < 0 && gap %% 2 == 1) -1 else 1
  c(transition = sign * exp(log_a), variance = -expm1(2 * log_a))
}

# The fitted AR1 theta from the optimiser, falling back to atanh(phi) when the
# parameter is not an outer optimiser parameter (for example, mapped).
drm_temporal_ar1_theta <- function(object, phi) {
  par <- object$opt$par
  theta <- unname(par[names(par) == "theta_temporal"])
  if (length(theta) == 1L && is.finite(theta) &&
      isTRUE(abs(tanh(theta) - phi) <= 4 * .Machine$double.eps)) {
    return(theta)
  }
  atanh(phi)
}

drm_fresh_temporal_mu_values <- function(object) {
  temporal <- object$model$structured$temporal_mu
  if (identical(temporal$structure, "homtoep")) {
    return(numeric(nrow(object$data)))
  }
  sd <- unname(object$sdpars$mu[[temporal_mu_sd_label(temporal)]])
  temporal_parameter <- if (identical(temporal$structure, "ar1")) {
    unname(object$corpars$temporal[[temporal$label]])
  } else {
    unname(object$decaypars$temporal[[temporal_mu_decay_label(temporal)]])
  }
  ar1_theta <- if (identical(temporal$structure, "ar1")) {
    drm_temporal_ar1_theta(object, temporal_parameter)
  }
  latent <- numeric(temporal$n_re)
  starts <- temporal$series_start0 + 1L
  for (series in seq_len(temporal$n_series)) {
    first <- starts[[series]]
    last <- starts[[series + 1L]] - 1L
    latent[[first]] <- stats::rnorm(1L)
    if (last > first) {
      for (node in (first + 1L):last) {
        if (identical(temporal$structure, "ar1")) {
          step <- drm_temporal_ar1_transition(ar1_theta, temporal$gap[[node]])
          transition <- step[["transition"]]
          innovation <- step[["variance"]]
        } else {
          transition <- exp(-temporal_parameter * temporal$gap[[node]])
          innovation <- if (identical(temporal$structure, "ou")) {
            # Multiply by the gap first: 2 * decay can overflow on its own.
            -expm1(-2 * (temporal_parameter * temporal$gap[[node]]))
          } else {
            1 - transition^2
          }
        }
        latent[[node]] <- transition * latent[[node - 1L]] +
          sqrt(innovation) * stats::rnorm(1L)
      }
    }
  }
  values <- sd * latent
  unname(values[temporal$observation_node_index])
}
