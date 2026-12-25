phase18_count_structured_q1_validate_numeric <- function(
  x,
  name,
  scalar = FALSE,
  whole = FALSE,
  minimum = -Inf,
  positive = FALSE
) {
  if (
    !is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x))
  ) {
    stop(
      "`", name, "` must contain ",
      if (scalar) "one finite number." else "finite numeric values.",
      call. = FALSE
    )
  }
  if (whole && any(x != floor(x) | x > .Machine$integer.max)) {
    stop("`", name, "` must contain whole numbers in integer range.", call. = FALSE)
  }
  if (positive && any(x <= 0)) {
    stop("`", name, "` must be positive.", call. = FALSE)
  }
  if (any(x < minimum)) {
    stop(
      "`", name, "` must be ",
      if (minimum == 0) "non-negative." else paste0("at least ", minimum, "."),
      call. = FALSE
    )
  }
  invisible(x)
}

phase18_count_structured_q1_validate_choice <- function(
  x,
  name,
  choices,
  scalar = TRUE
) {
  if (
    !is.character(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || anyNA(x) || any(!x %in% choices)
  ) {
    stop(
      "Invalid argument `", name, "`; expected ",
      if (scalar) "one of " else "values from ",
      paste(choices, collapse = ", "), ".",
      call. = FALSE
    )
  }
  invisible(x)
}

phase18_count_structured_q1_validate_decay <- function(x, scalar = TRUE) {
  phase18_count_structured_q1_validate_numeric(
    x, "matrix_decay", scalar = scalar, minimum = 0
  )
  if (any(x >= 1)) {
    stop("`matrix_decay` must be less than 1.", call. = FALSE)
  }
  invisible(x)
}

phase18_count_structured_q1_validate_labels <- function(level_names) {
  if (
    !is.character(level_names) || !is.null(dim(level_names)) ||
      length(level_names) < 3L || anyNA(level_names) ||
      any(!nzchar(trimws(level_names))) || anyDuplicated(level_names) > 0L
  ) {
    stop(
      "`level_names` must contain at least three non-missing, unique labels.",
      call. = FALSE
    )
  }
  invisible(level_names)
}

phase18_count_structured_q1_conditions <- function(
  family = c("poisson", "nbinom2"),
  structured_type = c("spatial", "animal", "relmat"),
  n_level = c(10L, 16L),
  n_per_level = c(8L, 12L),
  sd_structured = c(0.25, 0.60),
  mean_count = c(2.5, 5.0),
  sigma_baseline = c(0.40, 0.70),
  beta_mu_x = -0.20,
  beta_sigma_z = 0.15,
  geometry = c("ring", "stretched"),
  matrix_decay = 0.40
) {
  choice <- phase18_count_structured_q1_validate_choice
  number <- phase18_count_structured_q1_validate_numeric
  choice(family, "family", c("poisson", "nbinom2"), scalar = FALSE)
  choice(
    structured_type, "structured_type",
    c("spatial", "animal", "relmat"), scalar = FALSE
  )
  choice(
    geometry, "geometry",
    c("ring", "stretched", "clustered"), scalar = FALSE
  )
  number(n_level, "n_level", whole = TRUE, minimum = 3)
  number(n_per_level, "n_per_level", whole = TRUE, positive = TRUE)
  number(sd_structured, "sd_structured", minimum = 0)
  number(mean_count, "mean_count", positive = TRUE)
  number(sigma_baseline, "sigma_baseline", positive = TRUE)
  number(beta_mu_x, "beta_mu_x")
  number(beta_sigma_z, "beta_sigma_z")
  phase18_count_structured_q1_validate_decay(matrix_decay, scalar = FALSE)

  family <- match.arg(family, c("poisson", "nbinom2"), several.ok = TRUE)
  structured_type <- match.arg(
    structured_type, c("spatial", "animal", "relmat"), several.ok = TRUE
  )
  geometry <- match.arg(
    geometry, c("ring", "stretched", "clustered"), several.ok = TRUE
  )
  conditions <- expand.grid(
    family = family,
    structured_type = structured_type,
    n_level = as.integer(n_level),
    n_per_level = as.integer(n_per_level),
    sd_structured = sd_structured,
    mean_count = mean_count,
    sigma_baseline = sigma_baseline,
    beta_mu_x = beta_mu_x,
    beta_sigma_z = beta_sigma_z,
    geometry = geometry,
    matrix_decay = matrix_decay,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  conditions
}

phase18_count_structured_q1_followup_conditions <- function(
  condition_set = c("all", "stable", "stable_watch", "boundary_stress")
) {
  if (!missing(condition_set)) {
    phase18_count_structured_q1_validate_choice(
      condition_set, "condition_set",
      c("all", "stable", "stable_watch", "boundary_stress")
    )
  }
  condition_set <- match.arg(condition_set)
  conditions <- phase18_count_structured_q1_conditions(
    family = c("poisson", "nbinom2"),
    structured_type = c("spatial", "animal", "relmat"),
    n_level = c(10L, 16L),
    n_per_level = 8L,
    sd_structured = c(0.25, 0.60),
    mean_count = 3.0,
    sigma_baseline = 0.45,
    geometry = "ring"
  )
  pilot_cell_id <- sprintf(
    "count_structured_q1_%03d",
    seq_len(nrow(conditions))
  )
  trigger_cells <- paste0(
    "count_structured_q1_",
    c("002", "005", "006", "008", "010", "012")
  )
  lower_warning_cells <- paste0(
    "count_structured_q1_",
    c("001", "003", "004", "007", "014", "020")
  )
  high_sd_warning_cells <- paste0("count_structured_q1_", c("014", "020"))
  warning_cells <- c(trigger_cells, lower_warning_cells)

  role <- ifelse(
    conditions$sd_structured == 0.25,
    "boundary_stress",
    ifelse(pilot_cell_id %in% high_sd_warning_cells, "stable_watch", "stable")
  )
  pilot_status <- rep("none", nrow(conditions))
  pilot_status[pilot_cell_id %in% warning_cells] <- "lower_rate_warning"
  pilot_status[pilot_cell_id %in% trigger_cells] <- "condition_trigger"

  conditions$pilot_source_run <- "26631771105"
  conditions$pilot_cell_id <- pilot_cell_id
  conditions$pilot_condition_role <- role
  conditions$pilot_sd_boundary_status <- pilot_status
  conditions$pilot_hessian_warning <- pilot_cell_id == "count_structured_q1_004"
  conditions$pilot_warning_ledger <- pilot_cell_id == "count_structured_q1_004"

  keep <- switch(
    condition_set,
    all = rep(TRUE, nrow(conditions)),
    stable = conditions$pilot_condition_role == "stable",
    stable_watch = conditions$pilot_condition_role == "stable_watch",
    boundary_stress = conditions$pilot_condition_role == "boundary_stress"
  )
  conditions <- conditions[keep, , drop = FALSE]
  row.names(conditions) <- NULL
  conditions
}

phase18_dgp_count_structured_q1 <- function(
  family = c("poisson", "nbinom2"),
  structured_type = c("spatial", "animal", "relmat"),
  n_level,
  n_per_level,
  beta_mu = c("(Intercept)" = log(3.0), x = -0.20),
  beta_sigma = c("(Intercept)" = log(0.45), z = 0.15),
  sd_structured = 0.35,
  geometry = c("ring", "stretched", "clustered"),
  matrix_decay = 0.40,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  choice <- phase18_count_structured_q1_validate_choice
  number <- phase18_count_structured_q1_validate_numeric
  if (!missing(family)) {
    choice(family, "family", c("poisson", "nbinom2"))
  }
  if (!missing(structured_type)) {
    choice(structured_type, "structured_type", c("spatial", "animal", "relmat"))
  }
  if (!missing(geometry)) {
    choice(geometry, "geometry", c("ring", "stretched", "clustered"))
  }
  family <- match.arg(family)
  structured_type <- match.arg(structured_type)
  geometry <- match.arg(geometry)
  if (missing(n_level)) {
    stop("`n_level` is required.", call. = FALSE)
  }
  if (missing(n_per_level)) {
    stop("`n_per_level` is required.", call. = FALSE)
  }
  number(n_level, "n_level", scalar = TRUE, whole = TRUE, minimum = 3)
  number(n_per_level, "n_per_level", scalar = TRUE, whole = TRUE, positive = TRUE)
  if (as.double(n_level) * n_per_level > .Machine$integer.max) {
    stop("`n_level` times `n_per_level` exceeds integer range.", call. = FALSE)
  }
  pair <- function(x, labels, name) {
    number(x, name)
    if (
      length(x) != 2L ||
        (!is.null(names(x)) && !setequal(names(x), labels))
    ) {
      stop(
        "`", name, "` must contain two coefficients for ",
        paste(labels, collapse = " and "), ".",
        call. = FALSE
      )
    }
    phase18_named_pair(x, labels, name)
  }
  beta_mu <- pair(beta_mu, c("(Intercept)", "x"), "beta_mu")
  beta_sigma <- pair(beta_sigma, c("(Intercept)", "z"), "beta_sigma")
  phase18_assert_nonnegative_number(sd_structured, "sd_structured")
  phase18_count_structured_q1_validate_decay(matrix_decay)

  if (!is.null(seed)) {
    number(seed, "seed", scalar = TRUE, whole = TRUE, minimum = 0)
  }
  if (
    !is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(trimws(cell_id)))
  ) {
    stop("`cell_id` must be one non-empty string or NA_character_.", call. = FALSE)
  }
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_)) {
    number(replicate, "replicate", scalar = TRUE, whole = TRUE, positive = TRUE)
  }

  draw <- function() {
    group <- phase18_count_structured_q1_group(structured_type)
    level_names <- paste0(group, "_", seq_len(n_level))
    structure <- phase18_count_structured_q1_structure(
      structured_type = structured_type,
      level_names = level_names,
      geometry = geometry,
      matrix_decay = matrix_decay
    )
    structured_effect <- as.vector(
      t(chol(structure$covariance)) %*% stats::rnorm(n_level)
    ) *
      sd_structured
    names(structured_effect) <- level_names

    id <- rep(level_names, each = n_per_level)
    x <- rep(seq(-1, 1, length.out = n_per_level), times = n_level)
    z <- rep(seq(-0.8, 0.8, length.out = n_per_level), times = n_level)
    eta_mu <- unname(
      beta_mu[["(Intercept)"]] +
        beta_mu[["x"]] * x +
        structured_effect[id]
    )
    mu <- exp(eta_mu)
    eta_sigma <- unname(
      beta_sigma[["(Intercept)"]] +
        beta_sigma[["z"]] * z
    )
    sigma <- exp(eta_sigma)
    if (any(!is.finite(mu) | mu <= 0)) {
      stop("`beta_mu` and `sd_structured` imply invalid means.", call. = FALSE)
    }
    if (any(!is.finite(sigma) | sigma <= 0)) {
      stop("`beta_sigma` implies invalid scales.", call. = FALSE)
    }
    count <- if (identical(family, "poisson")) {
      stats::rpois(length(mu), lambda = mu)
    } else {
      size <- 1 / sigma^2
      if (any(!is.finite(size) | size <= 0)) {
        stop("`beta_sigma` implies invalid NB2 sizes.", call. = FALSE)
      }
      as.integer(stats::rnbinom(length(mu), size = size, mu = mu))
    }
    if (any(!is.finite(count))) {
      stop("Generated counts are outside the supported range.", call. = FALSE)
    }

    dat <- data.frame(
      count = count,
      x = x,
      z = z,
      site = factor(id, levels = level_names),
      id = factor(id, levels = level_names),
      eta_mu = eta_mu,
      eta_sigma = eta_sigma,
      mu = mu,
      sigma = sigma,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "count_structured_q1",
      family = family,
      structured_type = structured_type,
      group = group,
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      sd = stats::setNames(
        sd_structured,
        paste0(structured_type, "(1 | ", group, ")")
      ),
      coords = structure$coords,
      K = structure$K,
      Q = structure$Q,
      geometry = geometry,
      matrix_decay = matrix_decay,
      n_level = n_level,
      n_per_level = n_per_level,
      mean_count = exp(beta_mu[["(Intercept)"]]),
      sigma_baseline = exp(beta_sigma[["(Intercept)"]])
    )
    dat
  }

  if (is.null(seed)) {
    draw()
  } else {
    phase18_with_seed(seed, draw)
  }
}

phase18_count_structured_q1_group <- function(structured_type) {
  phase18_count_structured_q1_validate_choice(
    structured_type, "structured_type", c("spatial", "animal", "relmat")
  )
  if (identical(structured_type, "spatial")) {
    "site"
  } else {
    "id"
  }
}

phase18_count_structured_q1_structure <- function(
  structured_type,
  level_names,
  geometry,
  matrix_decay
) {
  phase18_count_structured_q1_validate_choice(
    structured_type, "structured_type", c("spatial", "animal", "relmat")
  )
  phase18_count_structured_q1_validate_labels(level_names)
  phase18_count_structured_q1_validate_choice(
    geometry, "geometry", c("ring", "stretched", "clustered")
  )
  phase18_count_structured_q1_validate_decay(matrix_decay)
  if (identical(structured_type, "spatial")) {
    coords <- phase18_count_structured_q1_coords(level_names, geometry)
    precision <- drmTMB:::drm_spatial_coords_precision(
      coords,
      site = level_names,
      group = "site"
    )
    covariance <- solve(as.matrix(precision$precision))
    return(list(coords = coords, K = NULL, Q = NULL, covariance = covariance))
  }

  K <- outer(
    seq_along(level_names),
    seq_along(level_names),
    function(i, j) matrix_decay^abs(i - j)
  )
  diag(K) <- 1
  dimnames(K) <- list(level_names, level_names)
  Q <- solve(K)
  list(coords = NULL, K = K, Q = Q, covariance = K)
}

phase18_count_structured_q1_coords <- function(level_names, geometry) {
  phase18_count_structured_q1_validate_labels(level_names)
  phase18_count_structured_q1_validate_choice(
    geometry, "geometry", c("ring", "stretched", "clustered")
  )
  geometry <- match.arg(geometry, c("ring", "stretched", "clustered"))
  index <- seq_along(level_names)
  if (identical(geometry, "ring")) {
    theta <- seq(0, 1.75 * pi, length.out = length(level_names))
    coords <- data.frame(
      coord_x = cos(theta) + index / (4 * length(level_names)),
      coord_y = sin(theta)
    )
  } else if (identical(geometry, "stretched")) {
    coords <- data.frame(
      coord_x = seq(-1, 1, length.out = length(level_names)),
      coord_y = 0.25 * sin(seq(0, 2 * pi, length.out = length(level_names)))
    )
  } else {
    half <- ceiling(length(level_names) / 2)
    coords <- data.frame(
      coord_x = c(
        seq(-0.9, -0.4, length.out = half),
        seq(0.4, 0.9, length.out = length(level_names) - half)
      ),
      coord_y = c(
        seq(-0.2, 0.2, length.out = half),
        seq(0.2, -0.2, length.out = length(level_names) - half)
      )
    )
  }
  row.names(coords) <- level_names
  coords
}

phase18_assert_nonnegative_number <- function(x, name) {
  ok <- is.numeric(x) &&
    is.null(dim(x)) &&
    length(x) == 1L &&
    is.finite(x) &&
    x >= 0
  if (!ok) {
    stop("`", name, "` must be one non-negative finite number.", call. = FALSE)
  }
  invisible(x)
}
