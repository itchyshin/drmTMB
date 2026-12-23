# DRModels.jl scorecard #1689: jo_estimation_method and the fitted-model
# curvature check from re_gaussian_sigma_re. Julia's integration_diagnostics()
# reports quadrature errors for PairAssociation objects.
# The Julia flag is positive-definiteness of the stored covariance, vcov().
# Data: y, x, z, f, g from scorecard main.csv (gen_data.R, seed 20261203).
# Reference: tools/drmjl-parity/make-reference-jo-fitinfo.jl.
test_that("Gaussian estimator labels and Laplace curvature match DRModels.jl", {
  fixture <- testthat::test_path("fixtures", "drmjl-parity")
  dat <- utils::read.csv(file.path(fixture, "data-jo-fitinfo.csv"))
  ref <- utils::read.csv(file.path(fixture, "reference-jo-fitinfo.csv"))
  dat$f <- factor(dat$f, levels = c("a", "b"))
  stats::contrasts(dat$f) <- stats::contr.treatment(levels(dat$f))

  fixed <- bf(y ~ x + f, sigma ~ z)
  ml <- drmTMB(fixed, family = gaussian(), data = dat, engine = "tmb")
  reml <- drmTMB(fixed, family = gaussian(), data = dat, engine = "tmb", REML = TRUE)

  expect_true(is_converged(ml))
  expect_true(is_converged(reml))
  expect_identical(ml$estimator, ref$ml_method)
  expect_identical(reml$estimator, ref$reml_method)

  laplace <- drmTMB(
    bf(y ~ x + f, sigma ~ 1 + (1 | g)),
    family = gaussian(), data = dat, engine = "tmb"
  )
  info <- convergence_info(laplace)
  expect_true(info$converged)
  expect_true(info$pd_hessian)
  expect_identical(info$pd_hessian, ref$laplace_pd_hessian)
  expect_lt(abs(as.numeric(logLik(laplace)) - ref$laplace_loglik), 1e-6)
})
