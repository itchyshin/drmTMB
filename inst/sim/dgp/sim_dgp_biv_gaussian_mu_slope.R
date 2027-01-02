phase18_mu_slope_validate <- function(n_id, n_each, grid = FALSE, params = list(),
                                      seed = NULL, cell_id = NA_character_,
                                      replicate = NA_integer_) {
  whole <- function(x, vector = FALSE, positive = TRUE) {
    is.numeric(x) && is.null(dim(x)) && length(x) > 0L &&
      (vector || length(x) == 1L) && all(is.finite(x)) &&
      all(abs(x) <= .Machine$integer.max) && all(x == trunc(x)) &&
      (!positive || all(x > 0))
  }
  if (!whole(n_id, grid)) {
    stop("`n_id` must be a positive whole number.", call. = FALSE)
  }
  if (!whole(n_each, grid)) {
    stop("`n_each` must be a positive whole number.", call. = FALSE)
  }
  if (as.double(max(n_id)) * max(n_each) > .Machine$integer.max) {
    stop("`n_id` times `n_each` exceeds the supported size.", call. = FALSE)
  }
  rows <- if (grid) as.double(length(n_id)) * length(n_each) else 1
  for (key in names(params)) {
    value <- params[[key]]
    if (!is.numeric(value) || !is.null(dim(value)) ||
        !length(value) %in% c(1, rows) || any(!is.finite(value))) {
      stop("`", key, "` needs one finite number or one per condition.", call. = FALSE)
    }
    if (grepl("^(sigma|sd_)", key) && any(value <= 0)) {
      stop("`", key, "` must be positive.", call. = FALSE)
    }
    if (key %in% c("rho_slope", "residual_rho") && any(abs(value) >= 1)) {
      stop("`", key, "` must have absolute value below 1 (strictly between -1 and 1).", call. = FALSE)
    }
  }
  if (!is.null(seed) && !whole(seed, positive = FALSE)) {
    stop("`seed` must be NULL or a finite whole number in the integer range.", call. = FALSE)
  }
  if (!is.character(cell_id) || !is.null(dim(cell_id)) || length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop("`cell_id` must be a non-empty character scalar or NA_character_.", call. = FALSE)
  }
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_) &&
      !whole(replicate)) {
    stop("`replicate` must be a positive whole number or NA_integer_.", call. = FALSE)
  }
  invisible(NULL)
}

phase18_mu_slope_pair <- function(x, expected, key) {
  if (!is.numeric(x) || !is.null(dim(x)) || length(x) != 2L ||
      any(!is.finite(x))) {
    stop("`", key, "` must be a finite numeric vector of length 2.", call. = FALSE)
  }
  if (is.null(names(x)) || all(!is.na(names(x)) & names(x) == "")) {
    names(x) <- expected
  }
  if (anyNA(names(x)) || !setequal(names(x), expected)) {
    stop("`", key, "` must be unnamed or named ", paste(expected, collapse = ", "), ".", call. = FALSE)
  }
  x[expected]
}

phase18_mu_slope_seed <- function(seed, draw) {
  if (is.null(seed)) return(draw())
  if (seed > 0 && exists("phase18_with_seed", mode = "function", inherits = TRUE)) {
    return(phase18_with_seed(seed, draw))
  }
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  on.exit({
    if (had_seed) {
      assign(".Random.seed", old_seed, envir = .GlobalEnv)
    } else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
      rm(list = ".Random.seed", envir = .GlobalEnv)
    }
  }, add = TRUE)
  set.seed(as.integer(seed))
  draw()
}

phase18_biv_gaussian_mu_slope_conditions <- function(
  n_id = c(36L),
  n_each = c(6L),
  beta_mu1_intercept = 0.15,
  beta_mu1_x = 0.45,
  beta_mu2_intercept = -0.20,
  beta_mu2_x = -0.35,
  sigma1 = 0.35,
  sigma2 = 0.40,
  sd_slope1 = 0.55,
  sd_slope2 = 0.48,
  rho_slope = 0.50,
  residual_rho = 0.15
) {
  params <- list(
    beta_mu1_intercept = beta_mu1_intercept, beta_mu1_x = beta_mu1_x,
    beta_mu2_intercept = beta_mu2_intercept, beta_mu2_x = beta_mu2_x,
    sigma1 = sigma1, sigma2 = sigma2, sd_slope1 = sd_slope1,
    sd_slope2 = sd_slope2, rho_slope = rho_slope, residual_rho = residual_rho
  )
  phase18_mu_slope_validate(n_id, n_each, grid = TRUE, params = params)
  conditions <- expand.grid(
    n_id = as.integer(n_id), n_each = as.integer(n_each),
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  for (key in names(params)) conditions[[key]] <- params[[key]]
  conditions
}

phase18_dgp_biv_gaussian_mu_slope <- function(
  n_id,
  n_each,
  beta_mu1 = c("(Intercept)" = 0.15, x = 0.45),
  beta_mu2 = c("(Intercept)" = -0.20, x = -0.35),
  sigma = c(sigma1 = 0.35, sigma2 = 0.40),
  sd_mu = c(
    "mu1:(0 + x | p | id)" = 0.55,
    "mu2:(0 + x | p | id)" = 0.48
  ),
  rho_slope = 0.50,
  residual_rho = 0.15,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_mu_slope_validate(
    n_id, n_each, params = list(rho_slope = rho_slope, residual_rho = residual_rho),
    seed = seed, cell_id = cell_id, replicate = replicate
  )
  rho_slope <- unname(rho_slope)
  residual_rho <- unname(residual_rho)
  beta_mu1 <- phase18_mu_slope_pair(beta_mu1, c("(Intercept)", "x"), "beta_mu1")
  beta_mu2 <- phase18_mu_slope_pair(beta_mu2, c("(Intercept)", "x"), "beta_mu2")
  sigma <- phase18_mu_slope_pair(sigma, c("sigma1", "sigma2"), "sigma")
  if (any(sigma <= 0)) {
    stop("`sigma` values must be positive.", call. = FALSE)
  }
  sd_mu <- phase18_mu_slope_pair(
    sd_mu, c("mu1:(0 + x | p | id)", "mu2:(0 + x | p | id)"), "sd_mu"
  )
  if (any(sd_mu <= 0)) {
    stop("`sd_mu` values must be positive.", call. = FALSE)
  }

  draw <- function() {
    id <- factor(rep(seq_len(n_id), each = n_each))
    n <- length(id)
    x <- rep(seq(-1, 1, length.out = n_each), times = n_id)

    u1 <- stats::rnorm(n_id)
    u2 <- rho_slope * u1 + sqrt(1 - rho_slope^2) * stats::rnorm(n_id)
    b1 <- sd_mu[["mu1:(0 + x | p | id)"]] * u1
    b2 <- sd_mu[["mu2:(0 + x | p | id)"]] * u2

    e1 <- stats::rnorm(n)
    e2 <- residual_rho * e1 + sqrt(1 - residual_rho^2) * stats::rnorm(n)
    mu1 <- unname(beta_mu1[["(Intercept)"]] + beta_mu1[["x"]] * x + b1[id] * x)
    mu2 <- unname(beta_mu2[["(Intercept)"]] + beta_mu2[["x"]] * x + b2[id] * x)

    dat <- data.frame(
      y1 = mu1 + sigma[["sigma1"]] * e1,
      y2 = mu2 + sigma[["sigma2"]] * e2,
      x = x,
      id = id,
      mu1 = mu1,
      mu2 = mu2,
      sigma1 = sigma[["sigma1"]],
      sigma2 = sigma[["sigma2"]],
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "biv_gaussian_mu_slope",
      beta_mu1 = beta_mu1,
      beta_mu2 = beta_mu2,
      sigma = sigma,
      sd_mu = sd_mu,
      rho_slope = c("cor(mu1:x,mu2:x | p | id)" = rho_slope),
      residual_rho = c(rho12 = residual_rho),
      n_id = n_id,
      n_each = n_each
    )
    dat
  }

  phase18_mu_slope_seed(seed, draw)
}
