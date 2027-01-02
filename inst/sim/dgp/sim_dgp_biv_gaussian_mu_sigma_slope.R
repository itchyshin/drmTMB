phase18_mu_sigma_slope_validate <- function(n_id, n_each, grid = FALSE,
                                            params = list(), seed = NULL,
                                            cell_id = NA_character_,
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
  if (as.double(max(n_id)) * max(n_each) > .Machine$integer.max ||
      max(n_id) > .Machine$integer.max / 2) {
    stop("`n_id` and `n_each` exceed the supported size.", call. = FALSE)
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
    if (key %in% c("cor_mu_sigma", "cor_mu1_sigma1", "residual_rho") &&
        any(abs(value) >= 1)) {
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

phase18_mu_sigma_slope_pair <- function(x, key) {
  expected <- c("(Intercept)", "x")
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

phase18_mu_sigma_slope_seed <- function(seed, draw) {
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

phase18_biv_gaussian_mu_sigma_slope_conditions <- function(
  n_id = c(72L),
  n_each = c(10L),
  beta_mu1_intercept = 0.15,
  beta_mu1_x = 0.42,
  beta_mu2_intercept = -0.12,
  beta_mu2_x = -0.28,
  sigma1 = 0.45,
  sigma2 = 0.55,
  beta_sigma1_x = 0.10,
  beta_sigma2_x = -0.05,
  sd_mu1 = 0.42,
  sd_sigma1 = 0.26,
  cor_mu1_sigma1 = 0.38,
  residual_rho = 0.18
) {
  params <- list(
    beta_mu1_intercept = beta_mu1_intercept, beta_mu1_x = beta_mu1_x,
    beta_mu2_intercept = beta_mu2_intercept, beta_mu2_x = beta_mu2_x,
    sigma1 = sigma1, sigma2 = sigma2,
    beta_sigma1_x = beta_sigma1_x, beta_sigma2_x = beta_sigma2_x,
    sd_mu1 = sd_mu1, sd_sigma1 = sd_sigma1,
    cor_mu1_sigma1 = cor_mu1_sigma1, residual_rho = residual_rho
  )
  phase18_mu_sigma_slope_validate(n_id, n_each, grid = TRUE, params = params)
  conditions <- expand.grid(
    n_id = as.integer(n_id), n_each = as.integer(n_each),
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  for (key in names(params)) conditions[[key]] <- params[[key]]
  conditions
}

phase18_biv_gaussian_mu_sigma_slope_sd_mu_name <- function() {
  "mu1:(0 + x | p | id)"
}

phase18_biv_gaussian_mu_sigma_slope_sd_sigma_name <- function() {
  "sigma1:(0 + x | p | id)"
}

phase18_biv_gaussian_mu_sigma_slope_cor_name <- function() {
  "cor(mu1:x,sigma1:x | p | id)"
}

phase18_dgp_biv_gaussian_mu_sigma_slope <- function(
  n_id,
  n_each,
  beta_mu1 = c("(Intercept)" = 0.15, x = 0.42),
  beta_mu2 = c("(Intercept)" = -0.12, x = -0.28),
  beta_sigma1 = c("(Intercept)" = log(0.45), x = 0.10),
  beta_sigma2 = c("(Intercept)" = log(0.55), x = -0.05),
  sd_mu = c("mu1:(0 + x | p | id)" = 0.42),
  sd_sigma = c("sigma1:(0 + x | p | id)" = 0.26),
  cor_mu_sigma = 0.38,
  residual_rho = 0.18,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_mu_sigma_slope_validate(
    n_id, n_each,
    params = list(cor_mu_sigma = cor_mu_sigma, residual_rho = residual_rho),
    seed = seed, cell_id = cell_id, replicate = replicate
  )
  residual_rho <- unname(residual_rho)
  beta_mu1 <- phase18_mu_sigma_slope_pair(beta_mu1, "beta_mu1")
  beta_mu2 <- phase18_mu_sigma_slope_pair(beta_mu2, "beta_mu2")
  beta_sigma1 <- phase18_mu_sigma_slope_pair(beta_sigma1, "beta_sigma1")
  beta_sigma2 <- phase18_mu_sigma_slope_pair(beta_sigma2, "beta_sigma2")
  if (!is.numeric(sd_mu) || !is.null(dim(sd_mu)) || length(sd_mu) != 1L ||
      !is.finite(sd_mu)) {
    stop("`sd_mu` must be a finite numeric vector of length 1.", call. = FALSE)
  }
  if (!is.numeric(sd_sigma) || !is.null(dim(sd_sigma)) || length(sd_sigma) != 1L ||
      !is.finite(sd_sigma)) {
    stop("`sd_sigma` must be a finite numeric vector of length 1.", call. = FALSE)
  }
  if (is.null(names(sd_mu)) || identical(names(sd_mu), "")) {
    names(sd_mu) <- phase18_biv_gaussian_mu_sigma_slope_sd_mu_name()
  }
  if (is.null(names(sd_sigma)) || identical(names(sd_sigma), "")) {
    names(sd_sigma) <- phase18_biv_gaussian_mu_sigma_slope_sd_sigma_name()
  }
  if (!identical(names(sd_mu), phase18_biv_gaussian_mu_sigma_slope_sd_mu_name())) {
    stop("`sd_mu` must be unnamed or named ",
         phase18_biv_gaussian_mu_sigma_slope_sd_mu_name(), ".", call. = FALSE)
  }
  if (!identical(names(sd_sigma), phase18_biv_gaussian_mu_sigma_slope_sd_sigma_name())) {
    stop("`sd_sigma` must be unnamed or named ",
         phase18_biv_gaussian_mu_sigma_slope_sd_sigma_name(), ".", call. = FALSE)
  }
  if (sd_mu <= 0) {
    stop("`sd_mu` value must be positive.", call. = FALSE)
  }
  if (sd_sigma <= 0) {
    stop("`sd_sigma` value must be positive.", call. = FALSE)
  }

  corr <- matrix(c(1, cor_mu_sigma, cor_mu_sigma, 1), 2L, 2L)
  cor_mu_sigma <- stats::setNames(
    cor_mu_sigma, phase18_biv_gaussian_mu_sigma_slope_cor_name()
  )

  draw <- function() {
    id <- factor(rep(seq_len(n_id), each = n_each))
    n <- length(id)
    x_base <- seq(-1.25, 1.25, length.out = n_each)
    x <- rep(x_base, times = n_id)

    random_normal <- matrix(stats::rnorm(n_id * 2L), n_id, 2L)
    b <- random_normal %*% chol(corr)
    b_mu1 <- unname(sd_mu[[1L]] * b[, 1L])
    b_sigma1 <- unname(sd_sigma[[1L]] * b[, 2L])

    mu1 <- beta_mu1[["(Intercept)"]] +
      beta_mu1[["x"]] * x +
      b_mu1[id] * x
    mu2 <- beta_mu2[["(Intercept)"]] + beta_mu2[["x"]] * x
    log_sigma1 <- beta_sigma1[["(Intercept)"]] +
      beta_sigma1[["x"]] * x +
      b_sigma1[id] * x
    log_sigma2 <- beta_sigma2[["(Intercept)"]] + beta_sigma2[["x"]] * x
    sigma1_obs <- exp(log_sigma1)
    sigma2_obs <- exp(log_sigma2)

    e1 <- stats::rnorm(n)
    e2 <- residual_rho * e1 + sqrt(1 - residual_rho^2) * stats::rnorm(n)

    dat <- data.frame(
      y1 = mu1 + sigma1_obs * e1,
      y2 = mu2 + sigma2_obs * e2,
      x = x,
      id = id,
      mu1 = mu1,
      mu2 = mu2,
      sigma1 = sigma1_obs,
      sigma2 = sigma2_obs,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "biv_gaussian_mu_sigma_slope",
      beta_mu1 = beta_mu1,
      beta_mu2 = beta_mu2,
      beta_sigma1 = beta_sigma1,
      beta_sigma2 = beta_sigma2,
      sd_mu = sd_mu,
      sd_sigma = sd_sigma,
      cor_mu_sigma = cor_mu_sigma,
      residual_rho = c(rho12 = residual_rho),
      n_id = n_id,
      n_each = n_each
    )
    dat
  }

  phase18_mu_sigma_slope_seed(seed, draw)
}
