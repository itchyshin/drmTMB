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

test_that("the sd()/sigma refusal names the model and the way out", {
  d <- sd_sigma_data()
  cases <- list(
    list(f = bf(yb ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g),
         fam = beta_family(), tag = "beta"),
    list(f = bf(yg ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g),
         fam = Gamma(link = "log"), tag = "gamma"),
    list(f = bf(yn ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g),
         fam = nbinom2(), tag = "nbinom2")
  )
  for (cs in cases) {
    err <- tryCatch(
      drmTMB(cs$f, family = cs$fam, data = d, engine = "julia"),
      error = function(e) e
    )
    expect_s3_class(err, "drmTMB_julia_sd_sigma_predictor_unsupported")
    msg <- conditionMessage(err)
    expect_match(msg, cs$tag, fixed = TRUE)
    expect_match(msg, "sigma ~ 1", fixed = TRUE)
    expect_match(msg, "engine = \"tmb\"", fixed = TRUE)
  }
})

test_that("the sd()/sigma guard admits the neighbouring shapes for every named family", {
  for (fam in c("beta", "gamma", "nbinom2")) {
    expect_null(drm_julia_refuse_sd_with_sigma_predictor(
      bf(y ~ x + (1 | g), sigma ~ 1, sd(g) ~ x_g), fam))
    expect_null(drm_julia_refuse_sd_with_sigma_predictor(
      bf(y ~ x + (1 | g), sigma ~ z), fam))
    expect_error(
      drm_julia_refuse_sd_with_sigma_predictor(
        bf(y ~ x + (1 | g), sigma ~ z + x, sd(g) ~ x_g), fam),
      class = "drmTMB_julia_sd_sigma_predictor_unsupported"
    )
  }
  # A transformed-covariate sigma predictor is still a predictor.
  expect_error(
    drm_julia_refuse_sd_with_sigma_predictor(
      bf(y ~ x + (1 | g), sigma ~ log(z^2 + 1), sd(g) ~ x_g), "beta"),
    class = "drmTMB_julia_sd_sigma_predictor_unsupported"
  )
  # Families outside the fence are not refused here (Gaussian fits in DRM.jl).
  expect_null(drm_julia_refuse_sd_with_sigma_predictor(
    bf(y ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g), "gaussian"))
})

test_that("native engine = tmb still fits sd() with a sigma predictor", {
  skip_on_cran()
  d <- sd_sigma_data()
  fit <- drmTMB(bf(yb ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g),
                family = beta_family(), data = d)
  expect_s3_class(fit, "drmTMB")
})

test_that("the sd()/sigma guard leaves the sigma-side sd() routes alone", {
  intercept <- bf(y ~ x, sigma ~ 1 + (1 | id), sd(id, dpar = "sigma") ~ w)
  slope <- bf(
    y ~ x, sigma ~ 1 + (0 + x | id),
    sd(id, dpar = "sigma", coef = "x") ~ w
  )
  covariate <- bf(y ~ x, sigma ~ x + (1 | id), sd(id, dpar = "sigma") ~ w)
  for (f in list(intercept, slope, covariate)) {
    expect_true(drm_julia_gamma_sigma_sd_route_admitted(f))
    expect_true(drm_julia_negbin2_sigma_sd_route_admitted(f))
    expect_null(drm_julia_refuse_sd_with_sigma_predictor(f, "gamma"))
    expect_null(drm_julia_refuse_sd_with_sigma_predictor(f, "nbinom2"))
  }
  # An explicit mean-side target is still refused.
  expect_error(
    drm_julia_refuse_sd_with_sigma_predictor(
      bf(y ~ x + (1 | id), sigma ~ w, sd(id, dpar = "mu") ~ w), "gamma"),
    class = "drmTMB_julia_sd_sigma_predictor_unsupported"
  )
})
