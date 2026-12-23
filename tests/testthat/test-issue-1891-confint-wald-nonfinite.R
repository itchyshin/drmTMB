# #1891: Wald confint() warns and marks conf.status when a limit is non-finite.
# The issue's NB2 fixture sits at the Poisson limit; it read "degenerate" when
# the issue was filed and reads "boundary" since #1535.

test_that("wald confint warns on non-finite sigma limit for NB2 at the Poisson limit (#1891)", {
  set.seed(11)
  d <- data.frame(y = stats::rnbinom(60, mu = 2, size = 5), x = stats::rnorm(60))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = d, family = nbinom2())
  expect_identical(convergence_status(fit), "boundary")
  ci <- NULL
  expect_warning(
    ci <- stats::confint(fit, method = "wald"),
    class = "drmTMB_wald_nonfinite_warning"
  )
  sigma_row <- ci[ci$parm == "sigma", , drop = FALSE]
  expect_equal(sigma_row$conf.status, "wald_nonfinite")
  expect_false(is.finite(sigma_row$upper))
})
