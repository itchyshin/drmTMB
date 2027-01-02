phase18_truncated_nbinom2_mu_ri_check_numeric <- function(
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

phase18_truncated_nbinom2_mu_ri_check_metadata <- function(
  seed,
  cell_id,
  replicate
) {
  if (!is.null(seed)) {
    phase18_truncated_nbinom2_mu_ri_check_numeric(
      seed, "seed", 1L, positive = TRUE, whole = TRUE
    )
  }
  if (
    !is.character(cell_id) ||
      !is.null(dim(cell_id)) ||
      length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))
  ) {
    stop(
      "`cell_id` must be one non-empty character string or NA_character_.",
      call. = FALSE
    )
  }
  if (
    !is.numeric(replicate) ||
      !is.null(dim(replicate)) ||
      length(replicate) != 1L ||
      is.nan(replicate)
  ) {
    stop(
      "`replicate` must be one positive whole number or NA_integer_.",
      call. = FALSE
    )
  }
  if (!is.na(replicate)) {
    phase18_truncated_nbinom2_mu_ri_check_numeric(
      replicate, "replicate", 1L, positive = TRUE, whole = TRUE
    )
  }
  invisible(NULL)
}

phase18_truncated_nbinom2_mu_ri_check_pair <- function(value, expected, name) {
  phase18_truncated_nbinom2_mu_ri_check_numeric(value, name, 2L)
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

phase18_truncated_nbinom2_mu_ri_conditions <- function(
  n_group = c(36L, 48L),
  n_per_group = c(8L, 10L),
  beta_mu_intercept = 0.35,
  beta_mu_x = -0.28,
  beta_sigma_intercept = -0.65,
  beta_sigma_z = c(0, 0.15),
  sd_intercept = c(0.30, 0.45)
) {
  check <- phase18_truncated_nbinom2_mu_ri_check_numeric
  check(n_group, "n_group", positive = TRUE, whole = TRUE)
  check(n_per_group, "n_per_group", positive = TRUE, whole = TRUE)
  check(beta_mu_intercept, "beta_mu_intercept", 1L)
  check(beta_mu_x, "beta_mu_x", 1L)
  check(beta_sigma_intercept, "beta_sigma_intercept")
  check(beta_sigma_z, "beta_sigma_z")
  check(sd_intercept, "sd_intercept", positive = TRUE)
  if (as.double(max(n_group)) * max(n_per_group) > .Machine$integer.max) {
    stop(
      "`n_group` times `n_per_group` must not exceed the integer limit.",
      call. = FALSE
    )
  }

  conditions <- expand.grid(
    n_group = as.integer(n_group),
    n_per_group = as.integer(n_per_group),
    beta_sigma_intercept = beta_sigma_intercept,
    beta_sigma_z = beta_sigma_z,
    sd_intercept = sd_intercept,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  conditions$beta_mu_intercept <- beta_mu_intercept
  conditions$beta_mu_x <- beta_mu_x
  conditions[c(
    "n_group",
    "n_per_group",
    "beta_mu_intercept",
    "beta_mu_x",
    "beta_sigma_intercept",
    "beta_sigma_z",
    "sd_intercept"
  )]
}

phase18_dgp_truncated_nbinom2_mu_ri <- function(
  n_group,
  n_per_group,
  beta_mu = c("(Intercept)" = 0.35, x = -0.28),
  beta_sigma = c("(Intercept)" = -0.65, z = 0.15),
  sd = c("(1 | id)" = 0.35),
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_group) || missing(n_per_group)) {
    stop("`n_group` and `n_per_group` are required.", call. = FALSE)
  }
  check <- phase18_truncated_nbinom2_mu_ri_check_numeric
  check(n_group, "n_group", 1L, positive = TRUE, whole = TRUE)
  check(n_per_group, "n_per_group", 1L, positive = TRUE, whole = TRUE)
  if (as.double(n_group) * n_per_group > .Machine$integer.max) {
    stop(
      "`n_group` times `n_per_group` must not exceed the integer limit.",
      call. = FALSE
    )
  }
  beta_mu <- phase18_truncated_nbinom2_mu_ri_check_pair(
    beta_mu, c("(Intercept)", "x"), "beta_mu"
  )
  beta_sigma <- phase18_truncated_nbinom2_mu_ri_check_pair(
    beta_sigma, c("(Intercept)", "z"), "beta_sigma"
  )
  sd <- phase18_truncated_nbinom2_mu_ri_sd(sd)
  phase18_truncated_nbinom2_mu_ri_check_metadata(seed, cell_id, replicate)

  draw <- function() {
    n <- n_group * n_per_group
    id <- factor(rep(seq_len(n_group), each = n_per_group))
    x <- rep(seq(-1, 1, length.out = n_per_group), times = n_group) +
      stats::rnorm(n, sd = 0.05)
    z <- stats::rnorm(n)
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
    mu <- exp(eta_mu)
    sigma <- exp(eta_sigma)
    size <- 1 / sigma^2
    if (
      any(!is.finite(mu)) || any(mu <= 0) ||
        any(!is.finite(sigma)) || any(sigma <= 0) ||
        any(!is.finite(size)) || any(size <= 0)
    ) {
      stop(
        "`beta_mu`, `beta_sigma` and `sd` must yield finite positive ",
        "NB2 means, scales and sizes.",
        call. = FALSE
      )
    }
    p0 <- stats::dnbinom(0, size = size, mu = mu)
    if (
      any(!is.finite(p0)) || any(p0 < 0 | p0 >= 1) ||
        any(!is.finite(mu / (1 - p0)))
    ) {
      stop(
        "`beta_mu`, `beta_sigma` and `sd` must yield a finite ",
        "zero-truncated NB2 mean.",
        call. = FALSE
      )
    }
    count <- stats::qnbinom(
      p0 + stats::runif(n) * (1 - p0),
      size = size,
      mu = mu
    )
    if (any(!is.finite(count)) || any(count > .Machine$integer.max)) {
      stop(
        "`beta_mu`, `beta_sigma` and `sd` must yield finite integer counts.",
        call. = FALSE
      )
    }
    count <- as.integer(count)
    count[count < 1L] <- 1L

    dat <- data.frame(
      count = count,
      x = x,
      z = z,
      id = id,
      eta_mu = eta_mu,
      mu = mu,
      eta_sigma = eta_sigma,
      sigma = sigma,
      p0 = p0,
      fitted_mean = mu / (1 - p0),
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "truncated_nbinom2_mu_random_intercept",
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      sd = sd,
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

phase18_truncated_nbinom2_mu_ri_sd <- function(sd) {
  expected <- "(1 | id)"
  phase18_truncated_nbinom2_mu_ri_check_numeric(
    sd, "sd", 1L, positive = TRUE
  )
  current <- names(sd)
  if (is.null(current) || (!anyNA(current) && !nzchar(current))) {
    names(sd) <- expected
    return(sd)
  }
  if (!identical(current, expected)) {
    stop("`sd` must be unnamed or named with ", expected, ".", call. = FALSE)
  }
  sd
}
