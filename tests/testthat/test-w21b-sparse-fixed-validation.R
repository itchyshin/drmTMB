test_that("fixed-effect matrices require a single logical sparse flag", {
  dat <- data.frame(x = 0:2)
  terms <- stats::terms(~ x)
  for (flag in list(NA, c(TRUE, FALSE), "yes", 1, NULL, logical(0))) {
    expect_error(
      drmTMB:::drm_fixed_effect_matrix(terms, dat, sparse = flag),
      "sparse.*must be a single non-missing logical value"
    )
  }

  dense <- drmTMB:::drm_fixed_effect_matrix(terms, dat, sparse = FALSE)
  sparse <- drmTMB:::drm_fixed_effect_matrix(terms, dat, sparse = TRUE)
  expect_identical(dense, stats::model.matrix(terms, dat))
  expect_s4_class(sparse, "dgCMatrix")
  expect_identical(dim(dense), dim(sparse))
  expect_equal(as.vector(dense), as.vector(as.matrix(sparse)))
})

test_that("sparse flag lookup requires one non-empty parameter name", {
  fit <- list(model = list(sparse_fixed = list(mu = TRUE, sigma = FALSE)))
  for (name in list(NA_character_, "", c("mu", "sigma"), 1, NULL, character(0))) {
    expect_error(
      drmTMB:::drm_fixed_effect_is_sparse(fit, name),
      "dpar.*must be a single non-empty character string"
    )
  }

  expect_true(drmTMB:::drm_fixed_effect_is_sparse(fit, "mu"))
  expect_false(drmTMB:::drm_fixed_effect_is_sparse(fit, "sigma"))
  expect_false(drmTMB:::drm_fixed_effect_is_sparse(fit, "nu"))
})

test_that("sparse parity checks beta length before type and finiteness", {
  dat <- data.frame(x = 0:2)
  terms <- stats::terms(~ x)
  for (beta in list(1, "bad", Inf, numeric(0), 1:3)) {
    expect_error(
      drmTMB:::drm_sparse_fixed_parity(terms, dat, beta = beta),
      "`beta` must have length equal to the design-matrix column count.",
      fixed = TRUE
    )
  }
  for (beta in list(c("1", "2"), c(TRUE, FALSE), list(1, 2))) {
    expect_error(
      drmTMB:::drm_sparse_fixed_parity(terms, dat, beta = beta),
      "beta.*must be numeric"
    )
  }
  for (bad in c(NA_real_, NaN, Inf, -Inf)) {
    expect_error(
      drmTMB:::drm_sparse_fixed_parity(terms, dat, beta = c(1, bad)),
      "beta.*must contain only finite values"
    )
  }
})

test_that("dense and sparse designs agree for finite and default beta", {
  dat <- data.frame(x = 0:2)
  terms <- stats::terms(~ x)
  for (beta in list(c(-0.5, 1.25), 1:2, NULL)) {
    result <- drmTMB:::drm_sparse_fixed_parity(terms, dat, beta = beta)
    expect_true(result$same_shape)
    expect_true(result$same_names)
    expect_lt(result$max_abs_matrix_diff, 1e-12)
    expect_lt(result$max_abs_eta_diff, 1e-12)
  }
})
