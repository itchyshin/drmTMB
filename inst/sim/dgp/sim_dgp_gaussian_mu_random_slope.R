phase18_gaussian_mu_rs_count <- function(x, name, scalar = FALSE) {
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

phase18_gaussian_mu_rs_size <- function(n_group, n_per_group) {
  if (
    as.double(max(n_group)) * max(n_per_group) > .Machine$integer.max ||
      as.double(max(n_group)) * 3 > .Machine$integer.max
  ) {
    stop(
      "`n_group` and `n_per_group` must define representable observation and random-effect counts.",
      call. = FALSE
    )
  }
  invisible(NULL)
}

phase18_gaussian_mu_rs_scale <- function(x, name) {
  if (any(x <= 0)) {
    stop("`", name, "` values must be positive.", call. = FALSE)
  }
  variance <- x^2
  if (any(!is.finite(variance) | variance <= 0)) {
    stop("`", name, "` must define positive finite variances.", call. = FALSE)
  }
  invisible(x)
}

phase18_gaussian_mu_rs_conditions <- function(
  n_group = c(24L, 40L),
  n_per_group = c(7L, 10L),
  sd_intercept = 0.45,
  sd_x1 = 0.30,
  sd_x2 = 0.24,
  cor_intercept_x1 = 0.25,
  cor_intercept_x2 = -0.15,
  cor_x1_x2 = 0.10,
  beta_mu_intercept = 0.20,
  beta_mu_x1 = 0.55,
  beta_mu_x2 = -0.35,
  sigma = 0.70
) {
  phase18_gaussian_mu_rs_count(n_group, "n_group")
  phase18_gaussian_mu_rs_count(n_per_group, "n_per_group")
  phase18_gaussian_mu_rs_size(n_group, n_per_group)
  size <- as.double(length(n_group)) * length(n_per_group)
  if (size > .Machine$integer.max) {
    stop("The condition grid is too large.", call. = FALSE)
  }
  values <- list(
    sd_intercept = sd_intercept,
    sd_x1 = sd_x1,
    sd_x2 = sd_x2,
    cor_intercept_x1 = cor_intercept_x1,
    cor_intercept_x2 = cor_intercept_x2,
    cor_x1_x2 = cor_x1_x2,
    beta_mu_intercept = beta_mu_intercept,
    beta_mu_x1 = beta_mu_x1,
    beta_mu_x2 = beta_mu_x2,
    sigma = sigma
  )
  for (name in names(values)) {
    x <- values[[name]]
    if (!is.numeric(x) || !is.null(dim(x)) || !length(x) || any(!is.finite(x))) {
      stop("`", name, "` must be a non-empty finite numeric vector.", call. = FALSE)
    }
    if (size %% length(x) != 0L) {
      stop(
        "`", name, "` must have length one or a length dividing the number of conditions.",
        call. = FALSE
      )
    }
  }
  for (name in c("sd_intercept", "sd_x1", "sd_x2", "sigma")) {
    phase18_gaussian_mu_rs_scale(values[[name]], name)
  }
  cor_names <- c("cor_intercept_x1", "cor_intercept_x2", "cor_x1_x2")
  for (name in cor_names) {
    if (any(abs(values[[name]]) >= 1)) {
      stop("`", name, "` values must have absolute value below 1.", call. = FALSE)
    }
  }
  conditions <- expand.grid(
    n_group = as.integer(n_group),
    n_per_group = as.integer(n_per_group),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  for (name in names(values)) {
    conditions[[name]] <- values[[name]]
  }
  correlations <- unique(conditions[cor_names])
  for (i in seq_len(nrow(correlations))) {
    phase18_gaussian_mu_rs_corr(unname(unlist(correlations[i, ], use.names = FALSE)))
  }
  conditions
}

phase18_dgp_gaussian_mu_rs <- function(
  n_group,
  n_per_group,
  beta_mu = c("(Intercept)" = 0.20, x1 = 0.55, x2 = -0.35),
  sigma = 0.70,
  sd = c("(Intercept)" = 0.45, x1 = 0.30, x2 = 0.24),
  cor = c(
    "cor((Intercept),x1 | id)" = 0.25,
    "cor((Intercept),x2 | id)" = -0.15,
    "cor(x1,x2 | id)" = 0.10
  ),
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  phase18_gaussian_mu_rs_count(n_group, "n_group", scalar = TRUE)
  phase18_gaussian_mu_rs_count(n_per_group, "n_per_group", scalar = TRUE)
  phase18_gaussian_mu_rs_size(n_group, n_per_group)
  beta_mu <- phase18_named_numeric(
    beta_mu,
    c("(Intercept)", "x1", "x2"),
    "beta_mu"
  )
  sd <- phase18_named_numeric(sd, c("(Intercept)", "x1", "x2"), "sd")
  phase18_gaussian_mu_rs_scale(sd, "sd")
  if (!is.null(dim(sigma))) {
    stop("`sigma` must be one positive finite number.", call. = FALSE)
  }
  assert_phase18_positive_number(sigma, "sigma")
  phase18_gaussian_mu_rs_scale(sigma, "sigma")
  cor <- phase18_named_numeric(
    cor,
    c(
      "cor((Intercept),x1 | id)",
      "cor((Intercept),x2 | id)",
      "cor(x1,x2 | id)"
    ),
    "cor"
  )
  corr <- phase18_gaussian_mu_rs_corr(cor)
  covariance <- diag(sd) %*% corr %*% diag(sd)
  if (any(!is.finite(covariance)) || any(diag(covariance) <= 0)) {
    stop("`sd` and `cor` must define a finite covariance matrix with positive variances.", call. = FALSE)
  }
  root <- tryCatch(chol(covariance), error = function(e) NULL)
  if (is.null(root) || any(!is.finite(root))) {
    stop("`sd` and `cor` must define a positive-definite covariance matrix.", call. = FALSE)
  }

  draw <- function() {
    n <- n_group * n_per_group
    id <- factor(rep(seq_len(n_group), each = n_per_group))
    x1 <- rep(seq(-1, 1, length.out = n_per_group), times = n_group)
    x2 <- stats::rnorm(n)
    latent <- matrix(stats::rnorm(n_group * 3L), ncol = 3L) %*% root
    colnames(latent) <- names(sd)
    if (any(!is.finite(latent))) {
      stop("`sd` and `cor` must produce finite random effects.", call. = FALSE)
    }

    mu <- unname(
      beta_mu[["(Intercept)"]] +
        beta_mu[["x1"]] * x1 +
        beta_mu[["x2"]] * x2 +
        latent[id, "(Intercept)"] +
        latent[id, "x1"] * x1 +
        latent[id, "x2"] * x2
    )
    if (any(!is.finite(mu))) {
      stop("`beta_mu` and the random effects must produce finite means.", call. = FALSE)
    }
    y <- stats::rnorm(n, mean = mu, sd = sigma)
    if (any(!is.finite(y))) {
      stop("Generated `y` values must be finite.", call. = FALSE)
    }

    dat <- data.frame(
      y = y,
      x1 = x1,
      x2 = x2,
      id = id,
      mu = mu,
      sigma = sigma,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "gaussian_mu_random_slope",
      beta_mu = beta_mu,
      sigma = sigma,
      sd = stats::setNames(
        sd,
        paste0("(1 + x1 + x2 | id):", names(sd))
      ),
      cor = cor,
      n_group = n_group,
      n_per_group = n_per_group
    )
    dat
  }

  if (is.null(seed)) {
    return(draw())
  }
  phase18_gaussian_mu_rs_count(seed, "seed", scalar = TRUE)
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

phase18_named_numeric <- function(x, expected, name) {
  if (
    !is.numeric(x) || !is.null(dim(x)) ||
      length(x) != length(expected) ||
      any(!is.finite(x))
  ) {
    stop(
      "`",
      name,
      "` must be a finite numeric vector of length ",
      length(expected),
      ".",
      call. = FALSE
    )
  }
  current <- names(x)
  if (is.null(current) || (!anyNA(current) && all(!nzchar(current)))) {
    names(x) <- expected
    return(x)
  }
  if (anyNA(current) || any(!nzchar(current)) || !setequal(current, expected)) {
    stop(
      "`",
      name,
      "` must be unnamed or named with ",
      paste(expected, collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  x[expected]
}

phase18_gaussian_mu_rs_corr <- function(cor) {
  cor <- phase18_named_numeric(
    cor,
    c(
      "cor((Intercept),x1 | id)",
      "cor((Intercept),x2 | id)",
      "cor(x1,x2 | id)"
    ),
    "cor"
  )
  for (name in names(cor)) {
    assert_phase18_correlation(cor[[name]], name)
  }
  corr <- matrix(
    c(
      1,
      cor[["cor((Intercept),x1 | id)"]],
      cor[["cor((Intercept),x2 | id)"]],
      cor[["cor((Intercept),x1 | id)"]],
      1,
      cor[["cor(x1,x2 | id)"]],
      cor[["cor((Intercept),x2 | id)"]],
      cor[["cor(x1,x2 | id)"]],
      1
    ),
    nrow = 3L,
    dimnames = list(c("(Intercept)", "x1", "x2"), c("(Intercept)", "x1", "x2"))
  )
  smallest <- min(eigen(corr, symmetric = TRUE, only.values = TRUE)$values)
  if (!is.finite(smallest) || smallest <= 1e-8) {
    stop("`cor` must define a positive-definite 3 by 3 matrix.", call. = FALSE)
  }
  corr
}
