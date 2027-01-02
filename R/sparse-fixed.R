drm_fixed_effect_matrix <- function(terms, data, sparse = FALSE, contrasts.arg = NULL) {
  if (!is.logical(sparse) || length(sparse) != 1L || is.na(sparse)) {
    cli::cli_abort("{.arg sparse} must be a single non-missing logical value.")
  }
  if (sparse) {
    return(Matrix::sparse.model.matrix(terms, data, contrasts.arg = contrasts.arg))
  }
  stats::model.matrix(terms, data, contrasts.arg = contrasts.arg)
}

drm_fixed_effect_is_sparse <- function(object, dpar) {
  if (!is.character(dpar) || length(dpar) != 1L || is.na(dpar) || !nzchar(dpar)) {
    cli::cli_abort("{.arg dpar} must be a single non-empty character string.")
  }
  is.list(object$model$sparse_fixed) &&
    isTRUE(object$model$sparse_fixed[[dpar]])
}

drm_sparse_fixed_tmb_data <- function(spec) {
  use_sparse_mu <- is.list(spec$sparse_fixed) &&
    isTRUE(spec$sparse_fixed$mu)
  dummy_sparse <- Matrix::sparseMatrix(
    i = integer(0),
    j = integer(0),
    x = numeric(0),
    dims = c(1L, 1L)
  )
  list(
    use_sparse_X_mu = as.integer(use_sparse_mu),
    X_mu_sparse = if (use_sparse_mu) spec$X$mu else dummy_sparse
  )
}

drm_sparse_fixed_parity <- function(terms, data, beta = NULL) {
  dense <- drm_fixed_effect_matrix(terms, data, sparse = FALSE)
  sparse <- drm_fixed_effect_matrix(terms, data, sparse = TRUE)

  same_shape <- identical(dim(dense), dim(sparse))
  # Only the column names are load-bearing: they map beta coefficients. Row names
  # and other dimname attributes routinely differ between stats::model.matrix and
  # Matrix::sparse.model.matrix even when the two designs are numerically
  # identical, so comparing full dimnames spuriously reports a parity failure.
  same_names <- identical(colnames(dense), colnames(sparse))
  max_abs_matrix_diff <- max(abs(dense - as.matrix(sparse)), 0)

  if (is.null(beta)) {
    beta <- seq_len(ncol(dense)) / max(ncol(dense), 1L)
  }
  if (length(beta) != ncol(dense)) {
    cli::cli_abort(
      "{.arg beta} must have length equal to the design-matrix column count."
    )
  }
  if (!is.numeric(beta)) {
    cli::cli_abort("{.arg beta} must be numeric.")
  }
  if (!all(is.finite(beta))) {
    cli::cli_abort("{.arg beta} must contain only finite values.")
  }
  eta_dense <- as.vector(dense %*% beta)
  eta_sparse <- as.vector(sparse %*% beta)

  list(
    dense = dense,
    sparse = sparse,
    same_shape = same_shape,
    same_names = same_names,
    max_abs_matrix_diff = max_abs_matrix_diff,
    max_abs_eta_diff = max(abs(eta_dense - eta_sparse), 0)
  )
}
