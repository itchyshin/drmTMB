phase18_spatial_q2_check_numeric <- function(
  value,
  name,
  size = NULL,
  positive = FALSE,
  whole = FALSE,
  correlation = FALSE
) {
  valid <- is.numeric(value) &&
    is.null(dim(value)) &&
    length(value) > 0L &&
    (is.null(size) || length(value) == size) &&
    all(is.finite(value))
  if (valid && positive) {
    valid <- all(value > 0)
  }
  if (valid && whole) {
    valid <- all(value == floor(value)) &&
      all(value <= .Machine$integer.max)
  }
  if (valid && correlation) {
    valid <- all(abs(value) < 1)
  }
  if (!valid) {
    kind <- if (whole) {
      "positive whole number"
    } else if (positive) {
      "positive finite number"
    } else {
      "finite number"
    }
    requirement <- if (is.null(size)) {
      paste0("a non-empty vector of ", kind, "s")
    } else if (size == 1L) {
      paste("one", kind)
    } else {
      paste0(size, " ", kind, "s")
    }
    if (correlation) {
      requirement <- paste(requirement, "with absolute value below 1")
    }
    stop("`", name, "` must be ", requirement, ".", call. = FALSE)
  }
  invisible(NULL)
}

phase18_spatial_q2_check_geometry <- function(geometry, several = FALSE) {
  choices <- c("ring", "stretched", "clustered")
  if (
    !is.character(geometry) || !is.null(dim(geometry)) ||
      length(geometry) == 0L || (!several && length(geometry) != 1L) ||
      anyNA(geometry) || any(!geometry %in% choices)
  ) {
    stop(
      "`geometry` must contain ",
      if (several) "only" else "exactly one of",
      " 'ring', 'stretched' or 'clustered'.",
      call. = FALSE
    )
  }
  unname(geometry)
}

phase18_spatial_q2_check_pair <- function(value, expected, name) {
  phase18_spatial_q2_check_numeric(value, name, 2L)
  current <- names(value)
  if (
    !is.null(current) &&
      (anyNA(current) ||
        (!all(current == "") &&
          (anyDuplicated(current) > 0L || !setequal(current, expected))))
  ) {
    stop(
      "`", name, "` must be unnamed or named with ",
      paste(expected, collapse = " and "), ".",
      call. = FALSE
    )
  }
  phase18_named_pair(value, expected, name)
}

phase18_spatial_q2_check_metadata <- function(seed, cell_id, replicate) {
  if (!is.null(seed)) {
    phase18_spatial_q2_check_numeric(
      seed, "seed", 1L, positive = TRUE, whole = TRUE
    )
  }
  if (
    !is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))
  ) {
    stop(
      "`cell_id` must be one non-empty character string or NA_character_.",
      call. = FALSE
    )
  }
  if (
    !is.numeric(replicate) || !is.null(dim(replicate)) ||
      length(replicate) != 1L || is.nan(replicate)
  ) {
    stop(
      "`replicate` must be one positive whole number or NA_integer_.",
      call. = FALSE
    )
  }
  if (!is.na(replicate)) {
    phase18_spatial_q2_check_numeric(
      replicate, "replicate", 1L, positive = TRUE, whole = TRUE
    )
  }
  invisible(NULL)
}

phase18_spatial_q2_conditions <- function(
  n_site = 10L,
  n_each = 6L,
  geometry = c("ring", "stretched", "clustered"),
  sd_spatial1 = 0.50,
  sd_spatial2 = 0.42,
  rho_spatial = 0.35,
  sigma1 = 0.18,
  sigma2 = 0.20,
  rho12 = -0.10,
  beta_mu1_intercept = 0.35,
  beta_mu1_x = 0.25,
  beta_mu2_intercept = -0.20,
  beta_mu2_x = -0.30
) {
  check <- phase18_spatial_q2_check_numeric
  check(n_site, "n_site", positive = TRUE, whole = TRUE)
  check(n_each, "n_each", positive = TRUE, whole = TRUE)
  if (any(n_site < 2L)) {
    stop("`n_site` must be at least two.", call. = FALSE)
  }
  if (as.double(max(n_site)) * max(n_each) > .Machine$integer.max) {
    stop(
      "`n_site` times `n_each` must not exceed the integer limit.",
      call. = FALSE
    )
  }
  geometry <- phase18_spatial_q2_check_geometry(geometry, several = TRUE)
  check(sd_spatial1, "sd_spatial1", positive = TRUE)
  check(sd_spatial2, "sd_spatial2", positive = TRUE)
  check(sigma1, "sigma1", positive = TRUE)
  check(sigma2, "sigma2", positive = TRUE)
  check(rho_spatial, "rho_spatial", correlation = TRUE)
  check(rho12, "rho12", correlation = TRUE)
  check(beta_mu1_intercept, "beta_mu1_intercept", 1L)
  check(beta_mu1_x, "beta_mu1_x", 1L)
  check(beta_mu2_intercept, "beta_mu2_intercept", 1L)
  check(beta_mu2_x, "beta_mu2_x", 1L)

  conditions <- expand.grid(
    n_site = as.integer(n_site),
    n_each = as.integer(n_each),
    geometry = geometry,
    sd_spatial1 = sd_spatial1,
    sd_spatial2 = sd_spatial2,
    rho_spatial = rho_spatial,
    sigma1 = sigma1,
    sigma2 = sigma2,
    rho12 = rho12,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  conditions$beta_mu1_intercept <- beta_mu1_intercept
  conditions$beta_mu1_x <- beta_mu1_x
  conditions$beta_mu2_intercept <- beta_mu2_intercept
  conditions$beta_mu2_x <- beta_mu2_x
  conditions
}

phase18_dgp_spatial_q2 <- function(
  n_site,
  n_each,
  geometry = c("ring", "stretched", "clustered"),
  beta_mu1 = c("(Intercept)" = 0.35, x = 0.25),
  beta_mu2 = c("(Intercept)" = -0.20, x = -0.30),
  sd_spatial = c(mu1 = 0.50, mu2 = 0.42),
  rho_spatial = 0.35,
  sigma = c(sigma1 = 0.18, sigma2 = 0.20),
  rho12 = -0.10,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_site) || missing(n_each)) {
    stop("`n_site` and `n_each` are required.", call. = FALSE)
  }
  check <- phase18_spatial_q2_check_numeric
  check(n_site, "n_site", 1L, positive = TRUE, whole = TRUE)
  check(n_each, "n_each", 1L, positive = TRUE, whole = TRUE)
  if (n_site < 2L) {
    stop("`n_site` must be at least two.", call. = FALSE)
  }
  if (as.double(n_site) * n_each > .Machine$integer.max) {
    stop(
      "`n_site` times `n_each` must not exceed the integer limit.",
      call. = FALSE
    )
  }
  geometry <- if (missing(geometry)) {
    "ring"
  } else {
    phase18_spatial_q2_check_geometry(geometry)
  }
  beta_mu1 <- phase18_spatial_q2_check_pair(
    beta_mu1, c("(Intercept)", "x"), "beta_mu1"
  )
  beta_mu2 <- phase18_spatial_q2_check_pair(
    beta_mu2, c("(Intercept)", "x"), "beta_mu2"
  )
  check(sd_spatial, "sd_spatial", 2L, positive = TRUE)
  check(sigma, "sigma", 2L, positive = TRUE)
  check(rho_spatial, "rho_spatial", 1L, correlation = TRUE)
  check(rho12, "rho12", 1L, correlation = TRUE)
  phase18_spatial_q2_check_metadata(seed, cell_id, replicate)

  draw <- function() {
    site_levels <- paste0("site_", seq_len(n_site))
    coords <- phase18_spatial_q2_coords(site_levels, geometry = geometry)
    precision <- drmTMB:::drm_spatial_coords_precision(
      coords,
      site = site_levels,
      group = "site"
    )
    covariance <- solve(as.matrix(precision$precision))

    z1 <- stats::rnorm(n_site)
    z2 <- rho_spatial * z1 + sqrt(1 - rho_spatial^2) * stats::rnorm(n_site)
    spatial1 <- as.vector(t(chol(covariance)) %*% z1) * sd_spatial[[1L]]
    spatial2 <- as.vector(t(chol(covariance)) %*% z2) * sd_spatial[[2L]]
    names(spatial1) <- site_levels
    names(spatial2) <- site_levels

    site <- rep(site_levels, each = n_each)
    n <- length(site)
    x <- stats::rnorm(n)
    e1 <- stats::rnorm(n)
    e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(n)
    mu1 <- unname(
      beta_mu1[["(Intercept)"]] +
        beta_mu1[["x"]] * x +
        spatial1[site]
    )
    mu2 <- unname(
      beta_mu2[["(Intercept)"]] +
        beta_mu2[["x"]] * x +
        spatial2[site]
    )
    y1 <- mu1 + sigma[[1L]] * e1
    y2 <- mu2 + sigma[[2L]] * e2
    residual_covariance <- rho12 * sigma[[1L]] * sigma[[2L]]
    if (
      any(!is.finite(mu1)) || any(!is.finite(mu2)) ||
        any(!is.finite(y1)) || any(!is.finite(y2)) ||
        !is.finite(residual_covariance)
    ) {
      stop(
        "`beta_mu1`, `beta_mu2`, `sd_spatial`, `sigma` and `rho12` ",
        "must yield finite means, responses and covariance.",
        call. = FALSE
      )
    }

    dat <- data.frame(
      y1 = y1,
      y2 = y2,
      x = x,
      site = factor(site, levels = site_levels),
      mu1 = mu1,
      mu2 = mu2,
      sigma1 = sigma[[1L]],
      sigma2 = sigma[[2L]],
      rho12 = rho12,
      residual_covariance = residual_covariance,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "spatial_q2",
      beta_mu1 = beta_mu1,
      beta_mu2 = beta_mu2,
      sd_spatial = stats::setNames(as.numeric(sd_spatial), c("mu1", "mu2")),
      rho_spatial = rho_spatial,
      sigma = stats::setNames(as.numeric(sigma), c("sigma1", "sigma2")),
      rho12 = rho12,
      coords = coords,
      covariance = covariance,
      n_site = n_site,
      n_each = n_each,
      geometry = geometry
    )
    dat
  }

  if (is.null(seed)) {
    draw()
  } else {
    phase18_with_seed(seed, draw)
  }
}

phase18_spatial_q2_coords <- function(site_levels, geometry) {
  if (
    missing(site_levels) || !is.character(site_levels) ||
      !is.null(dim(site_levels)) || length(site_levels) < 2L ||
      anyNA(site_levels) || any(!nzchar(trimws(site_levels))) ||
      anyDuplicated(site_levels) > 0L
  ) {
    stop(
      "`site_levels` must contain at least two distinct non-missing labels.",
      call. = FALSE
    )
  }
  if (missing(geometry)) {
    stop("`geometry` is required.", call. = FALSE)
  }
  geometry <- phase18_spatial_q2_check_geometry(geometry)
  site_levels <- as.character(site_levels)
  n_site <- length(site_levels)
  index <- seq_len(n_site)
  if (identical(geometry, "ring")) {
    theta <- seq(0, 1.5 * pi, length.out = n_site)
    coords <- data.frame(
      coord_x = cos(theta) + index / (3 * n_site),
      coord_y = sin(theta)
    )
  } else if (identical(geometry, "stretched")) {
    coords <- data.frame(
      coord_x = seq(-1, 1, length.out = n_site),
      coord_y = 0.20 * sin(seq(0, 2 * pi, length.out = n_site))
    )
  } else {
    half <- ceiling(n_site / 2)
    coords <- data.frame(
      coord_x = c(
        seq(-0.9, -0.4, length.out = half),
        seq(0.4, 0.9, length.out = n_site - half)
      ),
      coord_y = c(
        seq(-0.2, 0.2, length.out = half),
        seq(0.2, -0.2, length.out = n_site - half)
      )
    )
  }
  row.names(coords) <- site_levels
  coords
}
