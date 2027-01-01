# #1891: Wald confint() warns and marks conf.status when a limit is non-finite.
# The issue's NB2 fixture sits at the Poisson limit, where the limits are now NA
# and not Inf (#1535, ruling of 23 December 2026).

test_that("wald confint warns for an NB2 fit at the Poisson limit and gives no Inf limit (#1891)", {
  set.seed(11)
  d <- data.frame(y = stats::rnbinom(60, mu = 2, size = 5), x = stats::rnorm(60))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = d, family = nbinom2())
  expect_identical(convergence_status(fit), "boundary")
  ci <- NULL
  expect_warning(
    ci <- stats::confint(fit, method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  sigma_row <- ci[ci$parm == "sigma", , drop = FALSE]
  expect_equal(sigma_row$conf.status, "wald_unavailable")
  expect_true(is.na(sigma_row$lower) && is.na(sigma_row$upper))
})

test_that("wald confint warns on a non-finite sigma limit away from the Poisson limit (#1891)", {
  set.seed(3)
  d <- data.frame(y = stats::rnbinom(200, mu = 5, size = 2), x = stats::rnorm(200))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = d, family = nbinom2())
  expect_identical(convergence_status(fit), "converged")
  # A standard error of 1000 on the log scale overflows on the response scale.
  at_sigma <- which(names(fit$opt$par) == "beta_sigma")
  fit$sdr$cov.fixed[at_sigma, at_sigma] <- 1e6
  ci <- NULL
  expect_warning(
    ci <- stats::confint(fit, method = "wald"),
    class = "drmTMB_wald_nonfinite_warning"
  )
  sigma_row <- ci[ci$parm == "sigma", , drop = FALSE]
  expect_equal(sigma_row$conf.status, "wald_nonfinite")
  expect_false(is.finite(sigma_row$upper))
})
