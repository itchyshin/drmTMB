phase18_gls_dgp_numeric <- function(x, name, scalar = FALSE,
                                    positive_integer = FALSE) {
  ok <- is.numeric(x) && !is.object(x) && is.null(dim(x)) &&
    length(x) > 0L && (!scalar || length(x) == 1L) && all(is.finite(x))
  if (ok && positive_integer) {
    ok <- all(x > 0 & x == trunc(x) & x <= .Machine$integer.max)
  }
  if (!ok) {
    requirement <- if (positive_integer) {
      if (scalar) "one positive whole number within the integer range" else
        "a non-empty vector of positive whole numbers within the integer range"
    } else if (scalar) {
      "one finite numeric value"
    } else {
      "a non-empty finite numeric vector"
    }
    stop("`", name, "` must be ", requirement, ".", call. = FALSE)
  }
  invisible(x)
}

phase18_gls_dgp_correlation <- function(x, scalar = FALSE) {
  phase18_gls_dgp_numeric(x, "collinearity", scalar = scalar)
  if (any(abs(x) > 1)) {
    stop("`collinearity` must be a correlation in [-1, 1] with absolute value below 1.",
         call. = FALSE)
  }
  for (value in x) assert_phase18_correlation(value, "collinearity")
  invisible(x)
}

phase18_gls_dgp_pair <- function(x, expected, name) {
  phase18_gls_dgp_numeric(x, name)
  if (length(x) != 2L ||
      (!is.null(names(x)) &&
       (anyNA(names(x)) || anyDuplicated(names(x)) ||
        !setequal(names(x), expected)))) {
    stop("`", name, "` must be a numeric pair of length 2 with names ",
         paste(expected, collapse = ", "), " when named.", call. = FALSE)
  }
  phase18_named_pair(x, expected, name)
}

phase18_gaussian_ls_conditions <- function(
  n = c(120L, 360L),
  sigma_slope = c(0, 0.35),
  collinearity = c(0, 0.6),
  beta_mu_intercept = 0.25,
  beta_mu_x = 0.60,
  beta_sigma_intercept = -0.30
) {
  phase18_gls_dgp_numeric(n, "n", positive_integer = TRUE)
  phase18_gls_dgp_numeric(sigma_slope, "sigma_slope")
  phase18_gls_dgp_correlation(collinearity)
  phase18_gls_dgp_numeric(beta_mu_intercept, "beta_mu_intercept", scalar = TRUE)
  phase18_gls_dgp_numeric(beta_mu_x, "beta_mu_x", scalar = TRUE)
  phase18_gls_dgp_numeric(beta_sigma_intercept, "beta_sigma_intercept",
                          scalar = TRUE)
  grid_size <- as.double(length(n)) * length(sigma_slope) * length(collinearity)
  if (!is.finite(grid_size) || grid_size > .Machine$integer.max) {
    stop("The Gaussian location-scale condition grid is too large.", call. = FALSE)
  }
  conditions <- expand.grid(
    n = as.integer(n),
    sigma_slope = sigma_slope,
    collinearity = collinearity,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  conditions$beta_mu_intercept <- beta_mu_intercept
  conditions$beta_mu_x <- beta_mu_x
  conditions$beta_sigma_intercept <- beta_sigma_intercept
  conditions
}

phase18_dgp_gaussian_ls <- function(
  n,
  beta_mu = c("(Intercept)" = 0.25, x = 0.60),
  beta_sigma = c("(Intercept)" = -0.30, z = 0.35),
  collinearity = 0,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_gls_dgp_numeric(n, "n", scalar = TRUE, positive_integer = TRUE)
  beta_mu <- phase18_gls_dgp_pair(beta_mu, c("(Intercept)", "x"), "beta_mu")
  beta_sigma <- phase18_gls_dgp_pair(beta_sigma, c("(Intercept)", "z"),
                                    "beta_sigma")
  phase18_gls_dgp_correlation(collinearity, scalar = TRUE)
  if (!is.null(seed)) {
    phase18_gls_dgp_numeric(seed, "seed", scalar = TRUE, positive_integer = TRUE)
  }
  if (!is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop("`cell_id` must be one non-empty character string or NA_character_.",
         call. = FALSE)
  }
  missing_replicate <- is.numeric(replicate) && !is.object(replicate) &&
    is.null(dim(replicate)) && length(replicate) == 1L &&
    is.na(replicate) && !is.nan(replicate)
  if (!missing_replicate) {
    phase18_gls_dgp_numeric(replicate, "replicate", scalar = TRUE,
                            positive_integer = TRUE)
  }

  draw <- function() {
    x <- stats::rnorm(n)
    z_noise <- stats::rnorm(n)
    z <- collinearity * x + sqrt(1 - collinearity^2) * z_noise
    mu <- unname(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * x)
    log_sigma <- unname(
      beta_sigma[["(Intercept)"]] + beta_sigma[["z"]] * z
    )
    sigma <- exp(log_sigma)
    if (any(!is.finite(mu))) {
      stop("`beta_mu` produced a non-finite mean.", call. = FALSE)
    }
    if (any(!is.finite(sigma) | sigma <= 0)) {
      stop("`beta_sigma` must yield positive finite standard deviations.",
           call. = FALSE)
    }
    y <- stats::rnorm(n, mean = mu, sd = sigma)
    if (any(!is.finite(y))) {
      stop("Generated Gaussian responses must be finite.", call. = FALSE)
    }
    dat <- data.frame(
      y = y,
      x = x,
      z = z,
      mu = mu,
      sigma = sigma,
      log_sigma = log_sigma,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "gaussian_ls",
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      n = n,
      collinearity = collinearity
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}
