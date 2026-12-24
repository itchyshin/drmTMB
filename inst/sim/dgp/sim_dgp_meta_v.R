phase18_meta_v_numbers <- function(x, name, positive = FALSE, scalar = FALSE) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x)) ||
      (positive && any(x <= 0))) {
    stop(
      "`", name, "` must contain ", if (scalar) "one " else "",
      if (positive) "positive " else "", "finite numeric value",
      if (scalar) "." else "s.", call. = FALSE
    )
  }
  invisible(x)
}

phase18_meta_v_counts <- function(x, name, scalar = TRUE) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x)) ||
      any(x < 1 | x > .Machine$integer.max | x != floor(x))) {
    stop(
      "`", name, "` must be ",
      if (scalar) "one positive whole number" else "a vector of positive whole numbers",
      " within the integer range.", call. = FALSE
    )
  }
  invisible(x)
}

phase18_meta_v_scales <- function(x, name) {
  phase18_meta_v_numbers(x, name, positive = TRUE)
  variance <- x^2
  if (any(!is.finite(variance)) || any(variance <= 0)) {
    stop("`", name, "` must produce positive finite variances.", call. = FALSE)
  }
  invisible(x)
}

phase18_meta_v_types <- function(x) {
  if ((!is.character(x) && !is.factor(x)) || !is.null(dim(x)) ||
      !length(x) || anyNA(x) || !all(x %in% c("vector", "dense"))) {
    stop("`known_v_type` must contain only 'vector' or 'dense'.", call. = FALSE)
  }
  invisible(x)
}

phase18_meta_v_check_sampling <- function(known_v_type, sampling_sd, sampling_rho) {
  phase18_meta_v_types(known_v_type)
  if (length(known_v_type) != 1L) {
    stop("`known_v_type` must specify one covariance type.", call. = FALSE)
  }
  phase18_meta_v_numbers(sampling_sd, "sampling_sd", positive = TRUE, scalar = TRUE)
  phase18_meta_v_numbers(sampling_rho, "sampling_rho", scalar = TRUE)
  if (abs(sampling_rho) >= 1) {
    stop("`sampling_rho` must have absolute value below 1.", call. = FALSE)
  }
  if (known_v_type == "vector" && sampling_rho != 0) {
    stop("`sampling_rho` must be 0 for vector known-V simulations.", call. = FALSE)
  }
  invisible(NULL)
}

phase18_meta_v_pair <- function(x, expected, name) {
  if (!is.null(dim(x)) || (!is.null(names(x)) && anyNA(names(x)))) {
    stop("`", name, "` must be a finite numeric vector of length 2.", call. = FALSE)
  }
  phase18_named_pair(x, expected, name)
}

# Keep the RNG guard local to these simulations: the general simulation utility
# is also used by unrelated lanes.
phase18_meta_v_with_seed <- function(seed, code) {
  phase18_meta_v_counts(seed, "seed")
  old_seed <- if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
    get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  } else {
    NULL
  }
  on.exit({
    if (is.null(old_seed)) {
      if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
        rm(list = ".Random.seed", envir = .GlobalEnv)
      }
    } else {
      assign(".Random.seed", old_seed, envir = .GlobalEnv)
    }
  }, add = TRUE)
  set.seed(seed)
  code()
}

phase18_meta_v_conditions <- function(
  n_study = c(36L, 72L),
  known_v_type = c("vector", "dense"),
  sigma = c(0.15, 0.35),
  sampling_sd = c(0.12, 0.22),
  sampling_rho = c(0, 0.25),
  beta_mu_intercept = 0.20,
  beta_mu_x = 0.45
) {
  phase18_meta_v_counts(n_study, "n_study", scalar = FALSE)
  phase18_meta_v_types(known_v_type)
  phase18_meta_v_scales(sigma, "sigma")
  phase18_meta_v_scales(sampling_sd, "sampling_sd")
  phase18_meta_v_numbers(sampling_rho, "sampling_rho")
  if (any(abs(sampling_rho) >= 1)) {
    stop("`sampling_rho` must have absolute value below 1.", call. = FALSE)
  }
  phase18_meta_v_numbers(beta_mu_intercept, "beta_mu_intercept", scalar = TRUE)
  phase18_meta_v_numbers(beta_mu_x, "beta_mu_x", scalar = TRUE)
  conditions <- expand.grid(
    n_study = as.integer(n_study),
    known_v_type = known_v_type,
    sigma = sigma,
    sampling_sd = sampling_sd,
    sampling_rho = sampling_rho,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  conditions <- conditions[
    conditions$known_v_type == "dense" | conditions$sampling_rho == 0,
    ,
    drop = FALSE
  ]
  if (!nrow(conditions)) {
    stop("`sampling_rho` must include 0 for a vector-only known-V design.", call. = FALSE)
  }
  row.names(conditions) <- NULL
  conditions$beta_mu_intercept <- beta_mu_intercept
  conditions$beta_mu_x <- beta_mu_x
  conditions
}

# Frozen B3 design for the known-V meta-analysis lane. This is deliberately an
# explicit 14-cell design, not the broader factorial returned by
# phase18_meta_v_conditions(): it retains the K = 12, sigma = 0.10 boundary
# reproducer while keeping the formal 1,200-replicate campaign tractable.
phase18_meta_v_b3_conditions <- function(
  beta_mu_intercept = 0.20,
  beta_mu_x = 0.45
) {
  phase18_meta_v_numbers(beta_mu_intercept, "beta_mu_intercept", scalar = TRUE)
  phase18_meta_v_numbers(beta_mu_x, "beta_mu_x", scalar = TRUE)
  boundary_ladder <- data.frame(
    n_study = c(8L, 12L, 16L, 36L, 72L),
    known_v_type = "vector",
    sigma = 0.10,
    sampling_sd = 0.12,
    sampling_rho = 0,
    design_role = "boundary_ladder",
    stringsAsFactors = FALSE
  )
  known_v_stress <- expand.grid(
    sampling_sd = c(0.12, 0.22),
    known_v_type = c("vector", "dense"),
    sampling_rho = c(0, 0.25),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  known_v_stress <- known_v_stress[
    known_v_stress$known_v_type == "dense" |
      known_v_stress$sampling_rho == 0,
    ,
    drop = FALSE
  ]
  known_v_stress$n_study <- 12L
  known_v_stress$sigma <- 0.10
  known_v_stress$design_role <- "known_v_stress"
  known_v_stress <- known_v_stress[
    c("n_study", "known_v_type", "sigma", "sampling_sd", "sampling_rho", "design_role")
  ]
  interior_controls <- expand.grid(
    n_study = c(12L, 36L),
    known_v_type = c("vector", "dense"),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  interior_controls$sigma <- 0.35
  interior_controls$sampling_sd <- 0.12
  interior_controls$sampling_rho <- ifelse(
    interior_controls$known_v_type == "vector", 0, 0.25
  )
  interior_controls$design_role <- "interior_control"
  out <- rbind(boundary_ladder, known_v_stress, interior_controls)
  key <- paste(
    out$n_study, out$known_v_type, out$sigma, out$sampling_sd,
    out$sampling_rho, sep = "\r"
  )
  out <- out[!duplicated(key), , drop = FALSE]
  out$beta_mu_intercept <- beta_mu_intercept
  out$beta_mu_x <- beta_mu_x
  row.names(out) <- NULL
  stopifnot(nrow(out) == 14L)
  out
}

phase18_dgp_meta_v <- function(
  n_study,
  known_v_type = c("vector", "dense"),
  beta_mu = c("(Intercept)" = 0.20, x = 0.45),
  sigma = 0.25,
  sampling_sd = 0.16,
  sampling_rho = 0,
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_meta_v_counts(n_study, "n_study")
  known_v_type <- match.arg(known_v_type)
  beta_mu <- phase18_meta_v_pair(beta_mu, c("(Intercept)", "x"), "beta_mu")
  phase18_meta_v_numbers(sigma, "sigma", positive = TRUE, scalar = TRUE)
  phase18_meta_v_scales(sigma, "sigma")
  phase18_meta_v_check_sampling(known_v_type, sampling_sd, sampling_rho)

  draw <- function() {
    x <- stats::rnorm(n_study)
    mu <- unname(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * x)
    if (any(!is.finite(mu))) {
      stop("`beta_mu` produced non-finite location values.", call. = FALSE)
    }
    V <- phase18_make_meta_v(n_study, known_v_type, sampling_sd, sampling_rho)
    sampling_error <- phase18_draw_known_v_error(V)
    residual_error <- stats::rnorm(n_study, sd = sigma)
    yi <- mu + sampling_error + residual_error
    if (any(!is.finite(yi))) {
      stop("The meta_V simulation produced non-finite `yi` values.", call. = FALSE)
    }

    dat <- data.frame(
      yi = yi,
      x = x,
      mu = mu,
      sampling_var = if (is.matrix(V)) diag(V) else V,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "meta_v",
      beta_mu = beta_mu,
      sigma = sigma,
      n_study = n_study,
      known_v_type = known_v_type,
      sampling_sd = sampling_sd,
      sampling_rho = sampling_rho
    )
    attr(dat, "V") <- V
    dat
  }

  if (is.null(seed)) {
    draw()
  } else {
    phase18_meta_v_with_seed(seed, draw)
  }
}

phase18_make_meta_v <- function(
  n_study,
  known_v_type,
  sampling_sd,
  sampling_rho
) {
  phase18_meta_v_counts(n_study, "n_study")
  phase18_meta_v_check_sampling(known_v_type, sampling_sd, sampling_rho)
  sd_i <- sampling_sd * exp(seq(-0.25, 0.25, length.out = n_study))
  phase18_meta_v_scales(sd_i, "sampling_sd")
  if (known_v_type == "vector") {
    return(sd_i^2)
  }

  distance <- abs(outer(seq_len(n_study), seq_len(n_study), "-"))
  corr <- sampling_rho^distance
  diag(corr) <- 1
  V <- outer(sd_i, sd_i) * corr
  if (any(!is.finite(V))) {
    stop("`sampling_sd` and `sampling_rho` produced a non-finite `V`.", call. = FALSE)
  }
  V
}

phase18_draw_known_v_error <- function(V) {
  if (!is.numeric(V) || !length(V) || any(!is.finite(V))) {
    stop("`V` must be a non-empty finite numeric variance vector or matrix.", call. = FALSE)
  }
  if (is.null(dim(V))) {
    if (any(V < 0)) {
      stop("Vector `V` must contain non-negative variances.", call. = FALSE)
    }
    return(stats::rnorm(length(V), sd = sqrt(V)))
  }
  if (!is.matrix(V) || nrow(V) != ncol(V) ||
      !isTRUE(all.equal(V, t(V), tolerance = 1e-10, check.attributes = FALSE))) {
    stop("Matrix `V` must be square and symmetric.", call. = FALSE)
  }
  R <- tryCatch(chol(V), error = function(e) NULL)
  if (is.null(R) || any(!is.finite(R)) || any(diag(R) <= 0)) {
    stop("Matrix `V` must be positive definite.", call. = FALSE)
  }
  error <- drop(t(R) %*% stats::rnorm(nrow(V)))
  if (any(!is.finite(error))) {
    stop("`V` produced non-finite sampling errors.", call. = FALSE)
  }
  error
}
