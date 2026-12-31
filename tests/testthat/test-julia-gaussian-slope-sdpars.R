# Gaussian `(1 + x | g)` on mu through engine = "julia" returns the block as
# log-Cholesky coordinates `recov_g:L11/L22/L21`. The bridge now translates
# them into `sdpars$mu` and `corpars$mu` with the native engine's labels
# (ledger row gaussian_random_slope_mu).

test_that("a Gaussian correlated slope block is translated with native labels", {
  formula <- bf(y ~ x + (1 + x | g), sigma ~ 1)
  # L = [[0.5, 0], [0.12, 0.3]]: intercept SD 0.5, slope SD sqrt(0.12^2 + 0.3^2).
  coefficients <- c(
    "recov_g:L11" = log(0.5),
    "recov_g:L22" = log(0.3),
    "recov_g:L21" = 0.12
  )
  out <- drmTMB:::drm_julia_structured_parameters(coefficients, formula)
  slope_sd <- sqrt(0.12^2 + 0.3^2)
  expect_named(
    out$sdpars$mu,
    c("(1 + x | g):(Intercept)", "(1 + x | g):x")
  )
  expect_equal(unname(out$sdpars$mu), c(0.5, slope_sd), tolerance = 1e-12)
  expect_length(out$sdpars$sigma, 0L)
  expect_named(out$corpars$mu, "cor((Intercept),x | g)")
  expect_equal(unname(out$corpars$mu), 0.12 / slope_sd, tolerance = 1e-12)

  # The order of the three coordinates does not matter.
  shuffled <- drmTMB:::drm_julia_structured_parameters(
    coefficients[c(3L, 1L, 2L)], formula
  )
  expect_equal(shuffled, out)
})

test_that("only the unlabelled Gaussian (1 + x | g) block on mu is translated", {
  coefficients <- c(
    "recov_g:L11" = log(0.5),
    "recov_g:L22" = log(0.3),
    "recov_g:L21" = 0.12
  )
  translate <- function(formula, coefficients) {
    drmTMB:::drm_julia_structured_parameters(coefficients, formula)
  }
  empty <- function(out) {
    expect_length(out$sdpars$mu, 0L)
    expect_length(out$corpars, 0L)
  }
  # Coordinates of another group do not match this term.
  empty(translate(
    bf(y ~ x + (1 + x | h), sigma ~ 1),
    coefficients
  ))
  # A labelled covariance block and an intercept-only term are not this shape.
  empty(translate(bf(y ~ x + (1 + x | p | g), sigma ~ 1), coefficients))
  empty(translate(bf(y ~ x + (1 | g), sigma ~ 1), coefficients))
  # A block that is missing a coordinate is left alone, not partly read.
  empty(translate(
    bf(y ~ x + (1 + x | g), sigma ~ 1),
    coefficients[c("recov_g:L11", "recov_g:L22")]
  ))
})

test_that("Julia and TMB agree on SDs and correlation of a Gaussian slope block", {
  skip_if_not_installed("JuliaCall")
  drm_skip_live_julia()
  jl_path <- drm_test_drmjl_path("DRM_JL_PATH")
  skip_if(!nzchar(jl_path) || !dir.exists(jl_path), "DRM_JL_PATH not available")

  # One draw: 15 groups x 10 rows, intercept SD 0.5, slope SD 0.4, cor 0.3.
  set.seed(20261231)
  groups <- 15L
  per_group <- 10L
  g <- factor(rep(seq_len(groups), each = per_group))
  x <- stats::rnorm(groups * per_group)
  z <- matrix(stats::rnorm(2L * groups), ncol = 2L)
  b0 <- 0.5 * z[, 1L]
  b1 <- 0.4 * (0.3 * z[, 1L] + sqrt(1 - 0.3^2) * z[, 2L])
  y <- 1 + 0.6 * x + b0[g] + b1[g] * x + stats::rnorm(length(x), sd = 0.5)
  dat <- data.frame(y = y, x = x, g = g)
  formula <- bf(y ~ x + (1 + x | g), sigma ~ 1)

  fit_tmb <- drmTMB(formula, family = gaussian(), data = dat)
  fit_julia <- drmTMB(
    formula, family = gaussian(), data = dat, engine = "julia"
  )

  expect_true(is_converged(fit_tmb))
  expect_true(is_converged(fit_julia))
  expect_identical(names(fit_julia$sdpars$mu), names(fit_tmb$sdpars$mu))
  expect_identical(names(fit_julia$corpars$mu), names(fit_tmb$corpars$mu))
  expect_equal(
    unname(fit_julia$sdpars$mu), unname(fit_tmb$sdpars$mu),
    tolerance = 1e-4
  )
  expect_equal(
    unname(fit_julia$corpars$mu), unname(fit_tmb$corpars$mu),
    tolerance = 1e-4
  )

  # R reference, computed on Totoro with drmTMB 0.9.0 at fe68249fe0a6 (R 4.6.1)
  # for this exact draw: SDs 0.504307612008 and 0.384356285226, correlation
  # -0.024439377386. The Julia fit reproduced them to 3.9e-11.
  expect_equal(
    unname(fit_julia$sdpars$mu), c(0.504307612008, 0.384356285226),
    tolerance = 1e-6
  )
  expect_equal(unname(fit_julia$corpars$mu), -0.024439377386, tolerance = 1e-5)
})
