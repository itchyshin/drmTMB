phase18_gaussian_sigma_rs_check_numeric <- function(
  value,
  name,
  size = NULL,
  positive = FALSE,
  whole = FALSE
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
    stop("`", name, "` must be ", requirement, ".", call. = FALSE)
  }
  invisible(NULL)
}

phase18_gaussian_sigma_rs_check_pair <- function(value, expected, name) {
  phase18_gaussian_sigma_rs_check_numeric(value, name, 2L)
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

phase18_gaussian_sigma_rs_check_metadata <- function(
  seed,
  cell_id,
  replicate
) {
  if (!is.null(seed)) {
    phase18_gaussian_sigma_rs_check_numeric(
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
    phase18_gaussian_sigma_rs_check_numeric(
      replicate, "replicate", 1L, positive = TRUE, whole = TRUE
    )
  }
  invisible(NULL)
}

phase18_gaussian_sigma_rs_conditions <- function(
  n_group = c(32L, 48L),
  n_per_group = c(8L, 10L),
  sd_sigma_w = 0.34,
  beta_mu_intercept = 0.20,
  beta_mu_x = 0.60,
  beta_sigma_intercept = log(0.55),
  beta_sigma_z = 0.24
) {
  check <- phase18_gaussian_sigma_rs_check_numeric
  check(n_group, "n_group", positive = TRUE, whole = TRUE)
  check(n_per_group, "n_per_group", positive = TRUE, whole = TRUE)
  check(sd_sigma_w, "sd_sigma_w", 1L, positive = TRUE)
  check(beta_mu_intercept, "beta_mu_intercept", 1L)
  check(beta_mu_x, "beta_mu_x", 1L)
  check(beta_sigma_intercept, "beta_sigma_intercept", 1L)
  check(beta_sigma_z, "beta_sigma_z", 1L)
  if (as.double(max(n_group)) * max(n_per_group) > .Machine$integer.max) {
    stop(
      "`n_group` times `n_per_group` must not exceed the integer limit.",
      call. = FALSE
    )
  }

  conditions <- expand.grid(
    n_group = as.integer(n_group),
    n_per_group = as.integer(n_per_group),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  conditions$sd_sigma_w <- sd_sigma_w
  conditions$beta_mu_intercept <- beta_mu_intercept
  conditions$beta_mu_x <- beta_mu_x
  conditions$beta_sigma_intercept <- beta_sigma_intercept
  conditions$beta_sigma_z <- beta_sigma_z
  conditions
}

phase18_dgp_gaussian_sigma_rs <- function(
  n_group,
  n_per_group,
  beta_mu = c("(Intercept)" = 0.20, x = 0.60),
  beta_sigma = c("(Intercept)" = log(0.55), z = 0.24),
  sd_sigma_w = 0.34,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_group) || missing(n_per_group)) {
    stop("`n_group` and `n_per_group` are required.", call. = FALSE)
  }
  check <- phase18_gaussian_sigma_rs_check_numeric
  check(n_group, "n_group", 1L, positive = TRUE, whole = TRUE)
  check(n_per_group, "n_per_group", 1L, positive = TRUE, whole = TRUE)
  if (as.double(n_group) * n_per_group > .Machine$integer.max) {
    stop(
      "`n_group` times `n_per_group` must not exceed the integer limit.",
      call. = FALSE
    )
  }
  beta_mu <- phase18_gaussian_sigma_rs_check_pair(
    beta_mu, c("(Intercept)", "x"), "beta_mu"
  )
  beta_sigma <- phase18_gaussian_sigma_rs_check_pair(
    beta_sigma, c("(Intercept)", "z"), "beta_sigma"
  )
  check(sd_sigma_w, "sd_sigma_w", 1L, positive = TRUE)
  phase18_gaussian_sigma_rs_check_metadata(seed, cell_id, replicate)

  draw <- function() {
    n <- n_group * n_per_group
    id <- factor(rep(seq_len(n_group), each = n_per_group))
    x <- stats::rnorm(n)
    z <- stats::rnorm(n)
    w <- rep(seq(-1, 1, length.out = n_per_group), times = n_group) +
      stats::rnorm(n, sd = 0.06)
    a_w <- stats::rnorm(n_group, sd = sd_sigma_w)
    a_w <- a_w - mean(a_w)

    mu <- unname(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * x)
    log_sigma <- unname(
      beta_sigma[["(Intercept)"]] +
        beta_sigma[["z"]] * z +
        a_w[id] * w
    )
    sigma <- exp(log_sigma)
    if (
      any(!is.finite(mu)) || any(!is.finite(sigma)) || any(sigma <= 0)
    ) {
      stop(
        "`beta_mu`, `beta_sigma` and `sd_sigma_w` must yield finite ",
        "means and positive finite scales.",
        call. = FALSE
      )
    }
    y <- stats::rnorm(n, mean = mu, sd = sigma)
    if (any(!is.finite(y))) {
      stop(
        "`beta_mu`, `beta_sigma` and `sd_sigma_w` must yield finite responses.",
        call. = FALSE
      )
    }

    dat <- data.frame(
      y = y,
      x = x,
      z = z,
      w = w,
      id = id,
      mu = mu,
      sigma = sigma,
      log_sigma = log_sigma,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "gaussian_sigma_random_slope",
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      sd_sigma = c("(0 + w | id)" = sd_sigma_w),
      n_group = n_group,
      n_per_group = n_per_group
    )
    dat
  }

  if (is.null(seed)) {
    draw()
  } else {
    phase18_with_seed(seed, draw)
  }
}
