# Issue #1987: vcov() must not return an all-NaN matrix when pdHess is TRUE.

test_that("vcov() aborts when pdHess is TRUE and the coefficient covariance is NaN", {
  dat <- data.frame(
    y = c(0.2, 0.5, 1.1, 1.4),
    x = c(-1, 0, 1, 2)
  )
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
  expect_true(isTRUE(fit$sdr$pdHess))
  healthy <- stats::vcov(fit)
  expect_true(all(is.finite(healthy)))

  fit$sdr$cov.fixed[] <- NaN
  expect_true(isTRUE(fit$sdr$pdHess))
  expect_error(
    stats::vcov(fit),
    regexp = "NaN",
    class = "drmTMB_vcov_nonfinite"
  )
  coef_tab <- summary(fit)$coefficients
  expect_true(all(is.na(coef_tab[, "std_error"])))
  expect_identical(
    unique(coef_tab$std_error.status),
    "covariance_nonfinite"
  )
  expect_match(attr(coef_tab, "std_error.message"), "NaN", fixed = TRUE)
})

test_that("beta n = 3 does not return a silent all-NaN vcov", {
  # Reported case (Ubuntu 24.04, R 4.3.3): beta_family(), y ~ x, n = 3,
  # pdHess TRUE, cov.fixed entirely NaN. A later platform may return a
  # finite matrix or the existing non-positive-Hessian abort. Neither may
  # be a NaN matrix with no error.
  dat <- data.frame(
    x = c(-1, 0, 1),
    y = c(0.2, 0.5, 0.8)
  )
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = beta_family(),
    data = dat
  )
  result <- tryCatch(stats::vcov(fit), error = function(e) e)
  nan_hessian <- isTRUE(fit$sdr$pdHess) &&
    is.matrix(fit$sdr$cov.fixed) &&
    any(is.nan(fit$sdr$cov.fixed))
  if (nan_hessian) {
    expect_s3_class(result, "drmTMB_vcov_nonfinite")
    expect_match(conditionMessage(result), "NaN", fixed = TRUE)
  } else if (inherits(result, "error")) {
    expect_false(inherits(result, "drmTMB_vcov_nonfinite"))
  } else {
    expect_true(is.matrix(result))
    expect_false(any(is.nan(result)))
  }
})

test_that("a NaN in one block leaves the other coefficients usable", {
  dat <- data.frame(
    y = c(0.2, 0.5, 1.1, 1.4),
    x = c(-1, 0, 1, 2)
  )
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
  healthy <- summary(fit)$coefficients
  expect_null(attr(healthy, "std_error.message"))
  mu_vcov <- stats::vcov(fit, dpar = "mu")
  basis_vcov <- drmTMB:::drm_fixed_effect_basis_covariance
  mu_basis <- basis_vcov(fit, "mu", c("(Intercept)", "x"))

  sigma_cell <- which(names(fit$opt$par) == "beta_sigma")
  expect_length(sigma_cell, 1L)
  fit$sdr$cov.fixed[sigma_cell, sigma_cell] <- NaN

  expect_error(stats::vcov(fit), class = "drmTMB_vcov_nonfinite")
  expect_error(stats::vcov(fit, dpar = "sigma"), class = "drmTMB_vcov_nonfinite")
  expect_equal(stats::vcov(fit, dpar = "mu"), mu_vcov)
  expect_equal(basis_vcov(fit, "mu", c("(Intercept)", "x")), mu_basis)
  expect_error(basis_vcov(fit, "sigma", "(Intercept)"), "unavailable entries")

  broken <- summary(fit)$coefficients
  mu_rows <- startsWith(row.names(broken), "mu:")
  expect_equal(broken$std_error[mu_rows], healthy$std_error[mu_rows])
  expect_true(all(is.na(broken$std_error[!mu_rows])))
  expect_match(attr(broken, "std_error.message"), "NaN", fixed = TRUE)

  check <- check_drm(fit)
  row <- check[check$check == "standard_errors_finite", ]
  expect_identical(row$status, "warning")
  expect_match(row$message, "non-finite", fixed = TRUE)
})
