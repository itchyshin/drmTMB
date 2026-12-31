phase18_q2_scale_validate <- function(n_id, n_each, grid = FALSE, params = list(),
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
    if (key %in% c("cor_sigma", "cor_sigma1_sigma2", "residual_rho") &&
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

phase18_q2_scale_pair <- function(x, expected, key) {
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

phase18_q2_scale_seed <- function(seed, draw) {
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

phase18_biv_gaussian_q2_scale_conditions <- function(
  n_id = c(48L),
  n_each = c(8L),
  beta_mu1_intercept = 0.20,
  beta_mu1_x = 0.45,
  beta_mu2_intercept = -0.10,
  beta_mu2_x = -0.35,
  sigma1 = 0.38,
  sigma2 = 0.52,
  sd_sigma1 = 0.28,
  sd_sigma2 = 0.34,
  cor_sigma1_sigma2 = 0.45,
  residual_rho = 0.20
) {
  params <- list(
    beta_mu1_intercept = beta_mu1_intercept, beta_mu1_x = beta_mu1_x,
    beta_mu2_intercept = beta_mu2_intercept, beta_mu2_x = beta_mu2_x,
    sigma1 = sigma1, sigma2 = sigma2, sd_sigma1 = sd_sigma1,
    sd_sigma2 = sd_sigma2, cor_sigma1_sigma2 = cor_sigma1_sigma2,
    residual_rho = residual_rho
  )
  phase18_q2_scale_validate(n_id, n_each, grid = TRUE, params = params)
  conditions <- expand.grid(
    n_id = as.integer(n_id), n_each = as.integer(n_each),
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  for (key in names(params)) conditions[[key]] <- params[[key]]
  conditions
}

phase18_biv_gaussian_q2_scale_sd_names <- function() {
  c("sigma1:(1 | p | id)", "sigma2:(1 | p | id)")
}

phase18_biv_gaussian_q2_scale_cor_name <- function() {
  "cor(sigma1:(Intercept),sigma2:(Intercept) | p | id)"
}

phase18_dgp_biv_gaussian_q2_scale <- function(
  n_id,
  n_each,
  beta_mu1 = c("(Intercept)" = 0.20, x = 0.45),
  beta_mu2 = c("(Intercept)" = -0.10, x = -0.35),
  sigma = c(sigma1 = 0.38, sigma2 = 0.52),
  sd_sigma = c(
    "sigma1:(1 | p | id)" = 0.28,
    "sigma2:(1 | p | id)" = 0.34
  ),
  cor_sigma = 0.45,
  residual_rho = 0.20,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_q2_scale_validate(
    n_id, n_each, params = list(cor_sigma = cor_sigma, residual_rho = residual_rho),
    seed = seed, cell_id = cell_id, replicate = replicate
  )
  residual_rho <- unname(residual_rho)
  beta_mu1 <- phase18_q2_scale_pair(beta_mu1, c("(Intercept)", "x"), "beta_mu1")
  beta_mu2 <- phase18_q2_scale_pair(beta_mu2, c("(Intercept)", "x"), "beta_mu2")
  sigma <- phase18_q2_scale_pair(sigma, c("sigma1", "sigma2"), "sigma")
  if (any(sigma <= 0)) {
    stop("`sigma` values must be positive.", call. = FALSE)
  }
  sd_sigma <- phase18_q2_scale_pair(
    sd_sigma, phase18_biv_gaussian_q2_scale_sd_names(), "sd_sigma"
  )
  if (any(sd_sigma <= 0)) {
    stop("`sd_sigma` values must be positive.", call. = FALSE)
  }

  corr <- matrix(c(1, cor_sigma, cor_sigma, 1), 2L, 2L)
  cor_sigma <- stats::setNames(cor_sigma, phase18_biv_gaussian_q2_scale_cor_name())

  draw <- function() {
    id <- factor(rep(seq_len(n_id), each = n_each))
    n <- length(id)
    x_base <- seq(-1, 1, length.out = n_each)
    x <- rep(x_base, times = n_id)

    random_normal <- matrix(stats::rnorm(n_id * 2L), n_id, 2L)
    b <- sweep(random_normal %*% chol(corr), 2L, sd_sigma, `*`)

    log_sigma1 <- log(sigma[["sigma1"]]) + b[id, 1L]
    log_sigma2 <- log(sigma[["sigma2"]]) + b[id, 2L]
    sigma1_obs <- exp(log_sigma1)
    sigma2_obs <- exp(log_sigma2)

    e1 <- stats::rnorm(n)
    e2 <- residual_rho * e1 + sqrt(1 - residual_rho^2) * stats::rnorm(n)
    mu1 <- unname(beta_mu1[["(Intercept)"]] + beta_mu1[["x"]] * x)
    mu2 <- unname(beta_mu2[["(Intercept)"]] + beta_mu2[["x"]] * x)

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
      surface = "biv_gaussian_q2_scale",
      beta_mu1 = beta_mu1,
      beta_mu2 = beta_mu2,
      sigma = sigma,
      sd_sigma = sd_sigma,
      cor_sigma = cor_sigma,
      residual_rho = c(rho12 = residual_rho),
      n_id = n_id,
      n_each = n_each
    )
    dat
  }

  phase18_q2_scale_seed(seed, draw)
}
