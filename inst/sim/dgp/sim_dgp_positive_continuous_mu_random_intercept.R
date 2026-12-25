.phase18_positive_ri_numeric <- function(x, name, size = NULL, count = FALSE) {
  if (
    !is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (!is.null(size) && length(x) != size) || any(!is.finite(x))
  ) {
    stop(
      "`", name, "` must be ",
      if (is.null(size)) "a non-empty finite numeric vector" else
        paste0("a finite numeric vector of length ", size),
      ".", call. = FALSE
    )
  }
  if (count && any(x < 1 | x != floor(x) | x > .Machine$integer.max)) {
    stop("`", name, "` must contain positive whole numbers.", call. = FALSE)
  }
  invisible(NULL)
}

.phase18_positive_ri_design <- function(n_group, n_per_group, rho_xz, grid) {
  size <- if (grid) NULL else 1L
  .phase18_positive_ri_numeric(n_group, "n_group", size, TRUE)
  .phase18_positive_ri_numeric(n_per_group, "n_per_group", size, TRUE)
  if (as.double(max(n_group)) * max(n_per_group) > .Machine$integer.max) {
    stop("`n_group` times `n_per_group` is too large.", call. = FALSE)
  }
  .phase18_positive_ri_numeric(rho_xz, "rho_xz", size)
  if (any(abs(rho_xz) >= 1)) {
    stop("`rho_xz` must be strictly between -1 and 1.", call. = FALSE)
  }
}

.phase18_positive_ri_family <- function(family, grid) {
  if (
    !is.character(family) || !is.null(dim(family)) || !length(family) ||
      (!grid && length(family) != 1L) || anyNA(family) ||
      any(!family %in% c("lognormal", "gamma"))
  ) {
    stop("`family` must be lognormal or gamma.", call. = FALSE)
  }
  phase18_positive_continuous_fe_family(family, several.ok = grid)
}

phase18_positive_continuous_mu_ri_conditions <- function(
  family = c("lognormal", "gamma"),
  n_group = c(32L, 44L),
  n_per_group = c(8L, 10L),
  beta_mu_intercept = 0.20,
  beta_mu_x = 0.45,
  beta_sigma_intercept = c(-0.75, -0.45),
  beta_sigma_z = c(0, 0.25),
  sd_intercept = c(0.35, 0.55),
  rho_xz = c(0, 0.40)
) {
  family <- .phase18_positive_ri_family(family, TRUE)
  .phase18_positive_ri_design(n_group, n_per_group, rho_xz, TRUE)
  .phase18_positive_ri_numeric(beta_mu_intercept, "beta_mu_intercept", 1L)
  .phase18_positive_ri_numeric(beta_mu_x, "beta_mu_x", 1L)
  .phase18_positive_ri_numeric(beta_sigma_intercept, "beta_sigma_intercept")
  .phase18_positive_ri_numeric(beta_sigma_z, "beta_sigma_z")
  .phase18_positive_ri_numeric(sd_intercept, "sd_intercept")
  if (any(sd_intercept <= 0)) {
    stop("`sd_intercept` must contain positive finite numbers.", call. = FALSE)
  }
  base <- expand.grid(
    family = family,
    n_group = as.integer(n_group),
    n_per_group = as.integer(n_per_group),
    beta_sigma_intercept = beta_sigma_intercept,
    beta_sigma_z = beta_sigma_z,
    sd_intercept = sd_intercept,
    rho_xz = rho_xz,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  base$beta_mu_intercept <- beta_mu_intercept
  base$beta_mu_x <- beta_mu_x
  base[c(
    "family",
    "n_group",
    "n_per_group",
    "beta_mu_intercept",
    "beta_mu_x",
    "beta_sigma_intercept",
    "beta_sigma_z",
    "sd_intercept",
    "rho_xz"
  )]
}

phase18_dgp_positive_continuous_mu_ri <- function(
  n_group,
  n_per_group,
  family = c("lognormal", "gamma"),
  beta_mu = c("(Intercept)" = 0.20, x = 0.45),
  beta_sigma = c("(Intercept)" = -0.75, z = 0.25),
  sd = c("(1 | id)" = 0.45),
  rho_xz = 0,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_group) || missing(n_per_group)) {
    stop("`n_group` and `n_per_group` are required.", call. = FALSE)
  }
  .phase18_positive_ri_design(n_group, n_per_group, rho_xz, FALSE)
  if (missing(family)) {
    family <- family[[1L]]
  }
  family <- .phase18_positive_ri_family(family, FALSE)
  .phase18_positive_ri_numeric(beta_mu, "beta_mu", 2L)
  .phase18_positive_ri_numeric(beta_sigma, "beta_sigma", 2L)
  beta_mu <- phase18_named_pair(beta_mu, c("(Intercept)", "x"), "beta_mu")
  beta_sigma <- phase18_named_pair(
    beta_sigma,
    c("(Intercept)", "z"),
    "beta_sigma"
  )
  sd <- phase18_positive_continuous_mu_ri_sd(sd)
  assert_phase18_correlation(rho_xz, "rho_xz")
  if (!is.null(seed)) {
    .phase18_positive_ri_numeric(seed, "seed", 1L)
    if (seed != floor(seed) || seed < 0 || seed > .Machine$integer.max) {
      stop("`seed` must be a non-negative integer or NULL.", call. = FALSE)
    }
  }
  if (
    !is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(cell_id))
  ) {
    stop("`cell_id` must be one non-empty string or NA_character_.", call. = FALSE)
  }
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_)) {
    .phase18_positive_ri_numeric(replicate, "replicate", 1L, TRUE)
  }

  draw <- function() {
    n <- n_group * n_per_group
    id <- factor(rep(seq_len(n_group), each = n_per_group))
    x <- stats::rnorm(n)
    z_noise <- stats::rnorm(n)
    z <- rho_xz * x + sqrt(1 - rho_xz^2) * z_noise
    u_id <- stats::rnorm(n_group, sd = sd[["(1 | id)"]])
    u_id <- u_id - mean(u_id)
    names(u_id) <- levels(id)

    eta_mu <- unname(
      beta_mu[["(Intercept)"]] +
        beta_mu[["x"]] * x +
        u_id[id]
    )
    eta_sigma <- unname(
      beta_sigma[["(Intercept)"]] +
        beta_sigma[["z"]] * z
    )
    sigma <- exp(eta_sigma)
    if (any(!is.finite(sigma) | sigma <= 0)) {
      stop("`beta_sigma` must produce positive finite scales.", call. = FALSE)
    }

    if (identical(family, "lognormal")) {
      mu <- eta_mu
      response_mean <- exp(mu + 0.5 * sigma^2)
      if (any(!is.finite(response_mean) | response_mean <= 0)) {
        stop(
          "`beta_mu`, `beta_sigma` and `sd` must produce positive finite means.",
          call. = FALSE
        )
      }
      y <- stats::rlnorm(n, meanlog = mu, sdlog = sigma)
    } else {
      mu <- exp(eta_mu)
      response_mean <- mu
      shape <- 1 / sigma^2
      scale <- mu * sigma^2
      if (
        any(!is.finite(shape) | shape <= 0) ||
          any(!is.finite(scale) | scale <= 0)
      ) {
        stop(
          "`beta_mu`, `beta_sigma` and `sd` must produce positive finite gamma shapes and scales.",
          call. = FALSE
        )
      }
      y <- stats::rgamma(n, shape = shape, scale = scale)
    }

    dat <- data.frame(
      y = y,
      x = x,
      z = z,
      id = id,
      eta_mu = eta_mu,
      eta_sigma = eta_sigma,
      mu = mu,
      sigma = sigma,
      response_mean = response_mean,
      family = family,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "positive_continuous_mu_random_intercept",
      family = family,
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      sd = sd,
      n_group = n_group,
      n_per_group = n_per_group,
      rho_xz = rho_xz
    )
    dat
  }

  if (is.null(seed)) {
    draw()
  } else {
    phase18_with_seed(seed, draw)
  }
}

phase18_positive_continuous_mu_ri_sd <- function(sd) {
  expected <- "(1 | id)"
  if (
    !is.numeric(sd) || !is.null(dim(sd)) ||
      length(sd) != 1L || !is.finite(sd) || sd <= 0
  ) {
    stop("`sd` must be one positive finite number.", call. = FALSE)
  }
  current <- names(sd)
  if (is.null(current) || identical(current, "")) {
    names(sd) <- expected
    return(sd)
  }
  if (!identical(current, expected)) {
    stop("`sd` must be unnamed or named with ", expected, ".", call. = FALSE)
  }
  sd
}
