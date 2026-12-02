# #2012: native fits sd(g) regression together with `sigma ~ covariate` for
# beta, Gamma and NB2, but DRM.jl needs `sigma ~ 1` there and used to raise a
# raw ArgumentError. The bridge now refuses in R with a classed drmTMB message.

sd_sigma_data <- function() {
  set.seed(218L)
  ng <- 20L; m <- 6L; n <- ng * m
  g <- factor(rep(seq_len(ng), each = m))
  x <- rnorm(n); z <- rnorm(n); xg <- rnorm(ng)
  eta <- 0.2 + 0.5 * x + rnorm(ng, 0, exp(-0.7 + 0.5 * xg))[as.integer(g)]
  p <- plogis(eta)
  data.frame(
    yb = rbeta(n, p * 8, (1 - p) * 8),
    yg = rgamma(n, shape = 5, rate = 5 / exp(eta)),
    yn = rnbinom(n, mu = exp(eta), size = 3),
    x = x, z = z, g = g, x_g = xg[as.integer(g)]
  )
}

test_that("engine = 'julia' refuses sd() with a sigma predictor in R", {
  d <- sd_sigma_data()
  expect_error(
    drmTMB(bf(yb ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g),
           family = beta_family(), data = d, engine = "julia"),
    class = "drmTMB_julia_sd_sigma_predictor_unsupported"
  )
  expect_error(
    drmTMB(bf(yg ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g),
           family = Gamma(link = "log"), data = d, engine = "julia"),
    class = "drmTMB_julia_sd_sigma_predictor_unsupported"
  )
  expect_error(
    drmTMB(bf(yn ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g),
           family = nbinom2(), data = d, engine = "julia"),
    class = "drmTMB_julia_sd_sigma_predictor_unsupported"
  )
})

test_that("the sd()/sigma guard leaves sigma ~ 1 and non-sd fits alone", {
  f_ok <- bf(yb ~ x + (1 | g), sigma ~ 1, sd(g) ~ x_g)
  f_nosd <- bf(yb ~ x + (1 | g), sigma ~ z)
  expect_null(drm_julia_refuse_sd_with_sigma_predictor(f_ok, "beta"))
  expect_null(drm_julia_refuse_sd_with_sigma_predictor(f_nosd, "beta"))
})
