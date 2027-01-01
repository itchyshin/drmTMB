phase18_biv_rho12_numeric <- function(x, name, size = NULL) {
  if (
    !is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      any(!is.finite(x))
  ) {
    stop("`", name, "` must be a non-empty finite numeric vector.", call. = FALSE)
  }
  if (!is.null(size) && size %% length(x) != 0L) {
    stop(
      "`", name, "` must have length one or a length dividing the number of conditions.",
      call. = FALSE
    )
  }
  invisible(x)
}

phase18_biv_rho12_count <- function(x, name, scalar = FALSE) {
  if (
    !is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x)) ||
      any(x <= 0 | x != floor(x) | x > .Machine$integer.max)
  ) {
    stop(
      "`", name, "` must contain ",
      if (scalar) "one positive whole number" else "positive whole numbers",
      " within the integer range.",
      call. = FALSE
    )
  }
  invisible(x)
}

phase18_biv_rho12_pair <- function(x, expected, name) {
  if (!is.null(dim(x))) {
    stop("`", name, "` must be a finite numeric vector of length 2.", call. = FALSE)
  }
  current <- names(x)
  if (!is.null(current) && (anyNA(current) || (any(nzchar(current)) && any(!nzchar(current))))) {
    stop("`", name, "` must be unnamed or fully named.", call. = FALSE)
  }
  phase18_named_pair(x, expected, name)
}

phase18_biv_rho12_conditions <- function(
  n = c(180L, 540L),
  delta0 = atanh(c(-0.35, 0.35)),
  delta1 = c(0, 0.35),
  sigma_ratio = c(0.7, 1.4),
  rho_xw = c(0, 0.5),
  beta_mu1_intercept = 0.25,
  beta_mu1_x = 0.50,
  beta_mu2_intercept = -0.10,
  beta_mu2_x = -0.35,
  beta_sigma1_intercept = log(0.55),
  beta_sigma1_z = 0.15,
  beta_sigma2_z = -0.12
) {
  phase18_biv_rho12_count(n, "n")
  phase18_biv_rho12_numeric(delta0, "delta0")
  phase18_biv_rho12_numeric(delta1, "delta1")
  phase18_biv_rho12_numeric(sigma_ratio, "sigma_ratio")
  phase18_biv_rho12_numeric(rho_xw, "rho_xw")
  if (any(sigma_ratio <= 0)) {
    stop("`sigma_ratio` values must be positive.", call. = FALSE)
  }
  if (any(abs(rho_xw) >= 1)) {
    stop("`rho_xw` values must have absolute value below 1.", call. = FALSE)
  }
  size <- prod(lengths(list(n, delta0, delta1, sigma_ratio, rho_xw)))
  if (!is.finite(size) || size > .Machine$integer.max) {
    stop("The condition grid is too large.", call. = FALSE)
  }
  coefficients <- list(
    beta_mu1_intercept = beta_mu1_intercept,
    beta_mu1_x = beta_mu1_x,
    beta_mu2_intercept = beta_mu2_intercept,
    beta_mu2_x = beta_mu2_x,
    beta_sigma1_intercept = beta_sigma1_intercept,
    beta_sigma1_z = beta_sigma1_z,
    beta_sigma2_z = beta_sigma2_z
  )
  for (name in names(coefficients)) {
    phase18_biv_rho12_numeric(coefficients[[name]], name, size)
  }
  conditions <- expand.grid(
    n = as.integer(n),
    delta0 = delta0,
    delta1 = delta1,
    sigma_ratio = sigma_ratio,
    rho_xw = rho_xw,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  for (name in names(coefficients)) {
    conditions[[name]] <- coefficients[[name]]
  }
  baseline <- exp(conditions$beta_sigma1_intercept)
  scaled <- baseline * conditions$sigma_ratio
  if (any(!is.finite(baseline) | baseline <= 0 | !is.finite(scaled) | scaled <= 0)) {
    stop(
      "`beta_sigma1_intercept` and `sigma_ratio` must define positive finite scales.",
      call. = FALSE
    )
  }
  conditions
}

phase18_dgp_biv_rho12 <- function(
  n,
  beta_mu1 = c("(Intercept)" = 0.25, x = 0.50),
  beta_mu2 = c("(Intercept)" = -0.10, x = -0.35),
  beta_sigma1 = c("(Intercept)" = log(0.55), z1 = 0.15),
  beta_sigma2 = c("(Intercept)" = log(0.65), z2 = -0.12),
  beta_rho12 = c("(Intercept)" = atanh(0.35), w = 0.35),
  rho_xw = 0,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_biv_rho12_count(n, "n", scalar = TRUE)
  beta_mu1 <- phase18_biv_rho12_pair(
    beta_mu1,
    c("(Intercept)", "x"),
    "beta_mu1"
  )
  beta_mu2 <- phase18_biv_rho12_pair(
    beta_mu2,
    c("(Intercept)", "x"),
    "beta_mu2"
  )
  beta_sigma1 <- phase18_biv_rho12_pair(
    beta_sigma1,
    c("(Intercept)", "z1"),
    "beta_sigma1"
  )
  beta_sigma2 <- phase18_biv_rho12_pair(
    beta_sigma2,
    c("(Intercept)", "z2"),
    "beta_sigma2"
  )
  beta_rho12 <- phase18_biv_rho12_pair(
    beta_rho12,
    c("(Intercept)", "w"),
    "beta_rho12"
  )
  if (!is.null(dim(rho_xw))) {
    stop("`rho_xw` must be one finite number with absolute value below 1.", call. = FALSE)
  }
  assert_phase18_correlation(rho_xw, "rho_xw")

  draw <- function() {
    x <- stats::rnorm(n)
    w_noise <- stats::rnorm(n)
    w <- rho_xw * x + sqrt(1 - rho_xw^2) * w_noise
    z1 <- stats::rnorm(n)
    z2 <- stats::rnorm(n)

    mu1 <- unname(beta_mu1[["(Intercept)"]] + beta_mu1[["x"]] * x)
    mu2 <- unname(beta_mu2[["(Intercept)"]] + beta_mu2[["x"]] * x)
    log_sigma1 <- unname(
      beta_sigma1[["(Intercept)"]] + beta_sigma1[["z1"]] * z1
    )
    log_sigma2 <- unname(
      beta_sigma2[["(Intercept)"]] + beta_sigma2[["z2"]] * z2
    )
    sigma1 <- exp(log_sigma1)
    sigma2 <- exp(log_sigma2)
    eta_rho12 <- unname(
      beta_rho12[["(Intercept)"]] + beta_rho12[["w"]] * w
    )
    if (any(!is.finite(mu1)) || any(!is.finite(mu2))) {
      stop("`beta_mu1` and `beta_mu2` must produce finite means.", call. = FALSE)
    }
    if (any(!is.finite(sigma1) | sigma1 <= 0)) {
      stop("`beta_sigma1` must produce positive finite `sigma1` values.", call. = FALSE)
    }
    if (any(!is.finite(sigma2) | sigma2 <= 0)) {
      stop("`beta_sigma2` must produce positive finite `sigma2` values.", call. = FALSE)
    }
    if (any(!is.finite(eta_rho12))) {
      stop("`beta_rho12` must produce finite linear predictors.", call. = FALSE)
    }
    rho12 <- 0.999999 * tanh(eta_rho12)
    residual_covariance <- rho12 * sigma1 * sigma2
    if (any(!is.finite(residual_covariance))) {
      stop("The residual covariance must be finite.", call. = FALSE)
    }

    e1 <- stats::rnorm(n)
    e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(n)
    y1 <- mu1 + sigma1 * e1
    y2 <- mu2 + sigma2 * e2
    if (any(!is.finite(y1)) || any(!is.finite(y2))) {
      stop("Generated `y1` and `y2` values must be finite.", call. = FALSE)
    }
    dat <- data.frame(
      y1 = y1,
      y2 = y2,
      x = x,
      z1 = z1,
      z2 = z2,
      w = w,
      mu1 = mu1,
      mu2 = mu2,
      sigma1 = sigma1,
      sigma2 = sigma2,
      rho12 = rho12,
      residual_covariance = residual_covariance,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "biv_rho12",
      beta_mu1 = beta_mu1,
      beta_mu2 = beta_mu2,
      beta_sigma1 = beta_sigma1,
      beta_sigma2 = beta_sigma2,
      beta_rho12 = beta_rho12,
      n = n,
      rho_xw = rho_xw
    )
    dat
  }

  if (is.null(seed)) {
    return(draw())
  }
  phase18_biv_rho12_count(seed, "seed", scalar = TRUE)
  old_seed <- get0(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  on.exit({
    if (!is.null(old_seed)) {
      assign(".Random.seed", old_seed, envir = .GlobalEnv)
    } else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
      rm(list = ".Random.seed", envir = .GlobalEnv)
    }
  }, add = TRUE)
  set.seed(seed)
  draw()
}
