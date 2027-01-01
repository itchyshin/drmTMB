# Independent marginal Gaussian likelihood for the meta_V LSS simulations.
#
# Integrate out Gaussian random intercepts analytically. Known sampling
# covariance, residual scale, and each direct-SD random-intercept layer are
# additive on the covariance scale.

meta_v_lss_oracle_count <- function(x, name) {
  if (!is.numeric(x) || !is.null(dim(x)) || length(x) != 1L ||
      !is.finite(x) || x < 1 || x > .Machine$integer.max || x != floor(x)) {
    stop("`", name, "` must be one positive whole number within the integer range.",
      call. = FALSE)
  }
  invisible(x)
}

meta_v_lss_oracle_variance <- function(log_sd, label) {
  sd <- exp(log_sd)
  variance <- sd^2
  if (any(!is.finite(sd)) || any(sd <= 0) ||
      any(!is.finite(variance)) || any(variance <= 0)) {
    stop(label, " produced non-finite or non-positive standard deviations or variances.",
      call. = FALSE)
  }
  variance
}

meta_v_lss_oracle_loglik <- function(
  y,
  X_mu,
  beta_mu,
  V,
  X_sigma,
  beta_sigma,
  study = NULL,
  X_sd_study = NULL,
  beta_sd_study = NULL,
  effect = NULL,
  X_sd_effect = NULL,
  beta_sd_effect = NULL
) {
  y <- meta_v_lss_oracle_numeric(y, "y")
  n <- length(y)
  meta_v_lss_oracle_count(n, "length(y)")
  X_mu <- meta_v_lss_oracle_matrix(X_mu, "X_mu", n_row = n)
  beta_mu <- meta_v_lss_oracle_numeric(beta_mu, "beta_mu")
  if (ncol(X_mu) != length(beta_mu)) {
    stop("`X_mu` columns must match the length of `beta_mu`.", call. = FALSE)
  }
  X_sigma <- meta_v_lss_oracle_matrix(X_sigma, "X_sigma", n_row = n)
  beta_sigma <- meta_v_lss_oracle_numeric(beta_sigma, "beta_sigma")
  if (ncol(X_sigma) != length(beta_sigma)) {
    stop("`X_sigma` columns must match the length of `beta_sigma`.", call. = FALSE)
  }
  # `beta_sigma` is the unconstrained log-SD coefficient vector, matching the
  # fitted TMB parameterization. A finite positive SD can still square to zero
  # or infinity.
  residual_variance <- meta_v_lss_oracle_variance(
    drop(X_sigma %*% beta_sigma), "The residual-scale model (`beta_sigma`)"
  )
  covariance <- meta_v_lss_oracle_known_v(V, n) + diag(residual_variance, n)

  covariance <- covariance + meta_v_lss_oracle_group_covariance(
    group = study,
    X_sd = X_sd_study,
    beta_sd = beta_sd_study,
    layer = "study",
    n = n
  )
  covariance <- covariance + meta_v_lss_oracle_group_covariance(
    group = effect,
    X_sd = X_sd_effect,
    beta_sd = beta_sd_effect,
    layer = "effect",
    n = n
  )
  if (any(!is.finite(covariance))) {
    stop("The model-implied covariance contains non-finite values.", call. = FALSE)
  }

  R <- tryCatch(chol(covariance), error = function(e) NULL)
  if (is.null(R) || any(!is.finite(R)) || any(diag(R) <= 0)) {
    stop("The model-implied covariance is not positive definite.", call. = FALSE)
  }
  residual <- y - drop(X_mu %*% beta_mu)
  if (any(!is.finite(residual))) {
    stop("`y`, `X_mu`, and `beta_mu` produced non-finite residuals.", call. = FALSE)
  }
  whitened <- forwardsolve(t(R), residual)
  if (any(!is.finite(whitened))) {
    stop("The covariance solve produced non-finite standardized residuals.", call. = FALSE)
  }
  # Accumulate half the quadratic form directly to avoid overflowing an
  # intermediate full sum when the final log likelihood is representable.
  quadratic_half <- sum((whitened * 0.5) * whitened)
  loglik <- -0.5 * n * log(2 * pi) - sum(log(diag(R))) - quadratic_half
  if (!is.finite(loglik)) {
    stop("The marginal Gaussian log likelihood is non-finite.", call. = FALSE)
  }
  loglik
}

meta_v_lss_oracle_known_v <- function(V, n) {
  meta_v_lss_oracle_count(n, "n")
  if (is.numeric(V) && is.null(dim(V))) {
    if (length(V) != n || any(!is.finite(V)) || any(V < 0)) {
      stop("Vector `V` must have one finite non-negative variance per row.", call. = FALSE)
    }
    return(diag(V, n))
  }
  V <- meta_v_lss_oracle_matrix(V, "V", n_row = n, n_col = n)
  variance <- diag(V)
  if (any(variance < 0)) {
    stop("Matrix `V` must have non-negative diagonal variances.", call. = FALSE)
  }

  # A known covariance may be singular, including an all-zero matrix.
  # A zero variance forces both its row and its column to be zero.
  zero <- variance == 0
  if (any(zero)) {
    rows <- V[zero, , drop = FALSE]
    columns <- t(V[, zero, drop = FALSE])
    if (any(rows != columns)) {
      stop("Matrix `V` must be symmetric.", call. = FALSE)
    }
    if (any(rows != 0)) {
      stop("Matrix `V` must be positive semidefinite at zero-variance rows.",
        call. = FALSE)
    }
  }
  if (all(zero)) return(V)

  # Check each pair on its own correlation scale. A global comparison of
  # covariance entries can hide a materially asymmetric small-variance block.
  keep <- !zero
  sd <- sqrt(variance[keep])
  scale <- outer(sd, sd)
  block <- V[keep, keep, drop = FALSE]
  correlation <- block / scale
  tolerance <- 1e-10
  if (any(!is.finite(correlation))) {
    stop("Matrix `V` must be positive semidefinite.", call. = FALSE)
  }
  if (any(abs(correlation - t(correlation)) > tolerance)) {
    stop("Matrix `V` must be symmetric.", call. = FALSE)
  }
  if (any(abs(correlation) > 1 + tolerance)) {
    stop("Matrix `V` must be positive semidefinite.", call. = FALSE)
  }

  # eigen(symmetric = TRUE) and chol() use opposite triangles. Make their
  # inputs agree exactly when the only discrepancy is tolerated roundoff.
  # Copy rather than average to avoid overflow and subnormal underflow.
  if (any(block != t(block))) {
    lower <- lower.tri(block)
    block[lower] <- t(block)[lower]
    V[keep, keep] <- block
    correlation <- block / scale
  }
  diag(correlation) <- 1
  values <- tryCatch(
    eigen(correlation, symmetric = TRUE, only.values = TRUE)$values,
    error = function(e) NULL
  )
  if (is.null(values) || any(!is.finite(values)) ||
      min(values) < -tolerance * max(1, max(abs(values)))) {
    stop("Matrix `V` must be positive semidefinite.", call. = FALSE)
  }
  V
}

meta_v_lss_oracle_group_covariance <- function(
  group,
  X_sd,
  beta_sd,
  layer,
  n
) {
  meta_v_lss_oracle_count(n, "n")
  if ((!is.character(layer) && !is.factor(layer)) || !is.null(dim(layer)) ||
      length(layer) != 1L || anyNA(layer)) {
    stop("`layer` must be one non-empty character label.", call. = FALSE)
  }
  layer <- as.character(layer)
  if (is.na(layer) || !nzchar(layer)) {
    stop("`layer` must be one non-empty character label.", call. = FALSE)
  }
  supplied <- c(!is.null(group), !is.null(X_sd), !is.null(beta_sd))
  if (!any(supplied)) {
    return(matrix(0, n, n))
  }
  if (!all(supplied)) {
    stop(
      sprintf(
        "`%s`, `X_sd_%s`, and `beta_sd_%s` must be supplied together.",
        layer, layer, layer
      ),
      call. = FALSE
    )
  }
  if (!is.atomic(group) || !is.null(dim(group)) || length(group) != n ||
      anyNA(group) || (is.numeric(group) && any(!is.finite(group)))) {
    stop(sprintf("`%s` must be a complete vector with one value per row.", layer),
      call. = FALSE)
  }
  group <- factor(group)
  if (!nlevels(group) || anyNA(group)) {
    stop(sprintf("`%s` must contain complete group labels.", layer), call. = FALSE)
  }
  X_sd <- meta_v_lss_oracle_matrix(
    X_sd,
    sprintf("X_sd_%s", layer),
    n_row = nlevels(group)
  )
  beta_sd <- meta_v_lss_oracle_numeric(beta_sd, sprintf("beta_sd_%s", layer))
  if (ncol(X_sd) != length(beta_sd)) {
    stop(
      sprintf("`X_sd_%s` columns must match the length of `beta_sd_%s`.",
        layer, layer),
      call. = FALSE
    )
  }
  group_variance <- meta_v_lss_oracle_variance(
    drop(X_sd %*% beta_sd), sprintf("The direct-SD `%s` layer", layer)
  )
  # Direct indexing supports a single observed level without factor contrasts.
  # Construct the variance matrix explicitly rather than relying on recycling.
  index <- as.integer(group)
  same_group <- outer(index, index, "==")
  covariance <- matrix(group_variance[index], nrow = n, ncol = n)
  covariance[!same_group] <- 0
  covariance
}

meta_v_lss_oracle_matrix <- function(x, name, n_row = NULL, n_col = NULL) {
  if (!is.matrix(x) || !is.numeric(x) || any(!is.finite(x))) {
    stop(sprintf("`%s` must be a finite numeric matrix.", name), call. = FALSE)
  }
  if (!is.null(n_row)) {
    meta_v_lss_oracle_count(n_row, "n_row")
    if (nrow(x) != n_row) {
      stop(sprintf("`%s` must have %d rows.", name, n_row), call. = FALSE)
    }
  }
  if (!is.null(n_col)) {
    meta_v_lss_oracle_count(n_col, "n_col")
    if (ncol(x) != n_col) {
      stop(sprintf("`%s` must have %d columns.", name, n_col), call. = FALSE)
    }
  }
  if (!nrow(x) || !ncol(x)) {
    stop(sprintf("`%s` must be a non-empty finite numeric matrix.", name), call. = FALSE)
  }
  x
}

meta_v_lss_oracle_numeric <- function(x, name) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) || any(!is.finite(x))) {
    stop(sprintf("`%s` must be a non-empty finite numeric vector.", name), call. = FALSE)
  }
  as.numeric(x)
}
