# Exercise the screening geometry without requiring a sparse GLM fitting route.
sparse_mle_fit <- function(X, y, type = "binomial") {
  list(model = list(
    model_type = type,
    estimator = "ml",
    X = list(mu = X),
    y = y,
    failures = if (identical(type, "binomial")) 1 - y else NULL,
    sparse_fixed = list(mu = inherits(X, "sparseMatrix"))
  ))
}

expect_sparse_mle_parity <- function(dense, sparse) {
  expect_identical(
    drmTMB:::drm_glm_ray_screen(sparse),
    drmTMB:::drm_glm_ray_screen(dense)
  )
  expect_identical(
    drmTMB:::drm_mle_nonexistent(sparse),
    drmTMB:::drm_mle_nonexistent(dense)
  )
  expect_identical(
    drmTMB:::drm_mle_nonexistent_is_true(sparse),
    drmTMB:::drm_mle_nonexistent_is_true(dense)
  )
  expect_identical(
    drmTMB:::check_mle_existence(sparse),
    drmTMB:::check_mle_existence(dense)
  )
}

testthat::test_that("sparse fixed-effect designs detect complete binomial separation", {
  dat <- data.frame(x = c(-3, -2, -1, 1, 2, 3), y = c(0, 0, 0, 1, 1, 1))
  terms <- stats::terms(y ~ x)
  dense <- sparse_mle_fit(drmTMB:::drm_fixed_effect_matrix(terms, dat), dat$y)
  sparse <- sparse_mle_fit(
    drmTMB:::drm_fixed_effect_matrix(terms, dat, sparse = TRUE), dat$y
  )
  expect_s4_class(sparse$model$X$mu, "dgCMatrix")
  expect_sparse_mle_parity(dense, sparse)

  hit <- drmTMB:::drm_mle_nonexistent(sparse)
  expect_identical(hit$reason, "binomial_separation")
  expect_identical(hit$flagged, c("(Intercept)", "x"))
  expect_true(hit$conclusive)
  expect_true(drmTMB:::drm_mle_nonexistent_is_true(sparse))
  row <- drmTMB:::check_mle_existence(sparse)
  expect_identical(row$status, "warning")
  expect_identical(row$value, "binomial_separation")
  expect_s4_class(sparse$model$X$mu, "dgCMatrix")
})

testthat::test_that("Matrix designs preserve quasi-separation and overlap verdicts", {
  X <- cbind(intercept = 1, x = c(-2, -1, 0, 0, 1, 2))
  y <- c(0, 0, 0, 1, 1, 1)
  overlap <- c(0, 1, 0, 1, 0, 1)
  for (sparse in c(TRUE, FALSE)) {
    Xm <- Matrix::Matrix(X, sparse = sparse)
    fit <- sparse_mle_fit(Xm, y)
    expect_sparse_mle_parity(sparse_mle_fit(X, y), fit)
    expect_identical(drmTMB:::drm_glm_ray_screen(fit)$flagged, "x")

    ok <- sparse_mle_fit(Xm, overlap)
    expect_sparse_mle_parity(sparse_mle_fit(X, overlap), ok)
    expect_null(drmTMB:::drm_mle_nonexistent(ok))
    expect_identical(drmTMB:::check_mle_existence(ok)$status, "ok")
    expect_identical(drmTMB:::check_mle_existence(ok)$value, "finite")
  }
})

testthat::test_that("sparse Poisson and NB2 designs detect count nonexistence", {
  X <- cbind(intercept = 1, x = c(-3, -2, -1, 1, 2, 3))
  Xs <- Matrix::Matrix(X, sparse = TRUE)
  for (type in c("poisson", "nbinom2")) {
    for (y in list(rep(0, 6), c(0, 0, 0, 0, 0, 2))) {
      fit <- sparse_mle_fit(Xs, y, type)
      expect_sparse_mle_parity(sparse_mle_fit(X, y, type), fit)
      hit <- drmTMB:::drm_mle_nonexistent(fit)
      expect_identical(hit$reason, "count_mle_nonexistent")
      expect_true(hit$conclusive)
      row <- drmTMB:::check_mle_existence(fit)
      expect_identical(row$status, "warning")
      expect_identical(row$value, "count_mle_nonexistent")
    }
    y <- c(0, 1, 0, 2, 1, 3)
    ok <- sparse_mle_fit(Xs, y, type)
    expect_sparse_mle_parity(sparse_mle_fit(X, y, type), ok)
    expect_null(drmTMB:::drm_mle_nonexistent(ok))
  }
})

testthat::test_that("sparse screening respects observed responses and positive weights", {
  X <- cbind(intercept = 1, x = c(-3, -2, -1, 1, 2, 3))
  y <- c(1, 0, 0, 1, 1, 0)
  dense <- sparse_mle_fit(X, y)
  sparse <- sparse_mle_fit(Matrix::Matrix(X, sparse = TRUE), y)
  expect_null(drmTMB:::drm_glm_ray_screen(sparse))

  dense$model$weights <- sparse$model$weights <- c(0, 1, 1, 1, 1, 1)
  dense$model$missing_data <- sparse$model$missing_data <- list(
    observed_y = c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE)
  )
  dense$model$failures <- sparse$model$failures <- NULL
  dense$model$trials <- sparse$model$trials <- rep(1, 6)
  expect_sparse_mle_parity(dense, sparse)
  expect_identical(
    drmTMB:::drm_glm_ray_screen(sparse)$reason, "binomial_separation"
  )

  dense$model$weights <- sparse$model$weights <- rep(0, 6)
  expect_sparse_mle_parity(dense, sparse)
  expect_null(drmTMB:::drm_glm_ray_screen(sparse))
})

testthat::test_that("the cone solver accepts sparse designs directly", {
  X <- cbind(1, c(-3, -2, -1, 1, 2, 3))
  Xs <- Matrix::Matrix(X, sparse = TRUE)
  y <- c(0, 0, 0, 1, 1, 1)
  expect_identical(
    drmTMB:::drm_sep_constraints(Xs, y, 1 - y),
    drmTMB:::drm_sep_constraints(X, y, 1 - y)
  )
  det <- drmTMB:::drm_detect_separation(Xs, y, 1 - y)
  expect_identical(det, drmTMB:::drm_detect_separation(X, y, 1 - y))
  expect_true(det$separated)
  expect_identical(det$flagged, c(1L, 2L))
  fit <- sparse_mle_fit(Xs, y)
  expect_identical(drmTMB:::drm_glm_ray_screen(fit)$flagged, c("x1", "x2"))
})

testthat::test_that("sparse screening preserves empty-design and applicability guards", {
  y <- c(0, 0, 1, 1)
  empty <- Matrix::sparseMatrix(
    i = integer(), j = integer(), x = numeric(), dims = c(4L, 0L)
  )
  for (X in list(NULL, numeric(4), data.frame(x = 1:4), empty)) {
    expect_null(drmTMB:::drm_glm_ray_screen(sparse_mle_fit(X, y)))
  }
  X <- Matrix::Matrix(cbind(1, c(-2, -1, 1, 2)), sparse = TRUE)
  fit <- sparse_mle_fit(X, y)
  fit$model$estimator <- "mspl"
  expect_null(drmTMB:::drm_glm_ray_screen(fit))
})
