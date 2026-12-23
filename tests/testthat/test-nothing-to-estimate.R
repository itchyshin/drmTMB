# A model with no free parameter made TMB::MakeADFun() end the R process
# (a segfault while taping). drmTMB() must stop before TMB is called.

nothing_to_estimate_data <- function() {
  set.seed(20261223)
  data.frame(
    y = stats::rpois(40, 2),
    z = stats::rbinom(40, 1, 0.4),
    s = stats::rbinom(40, 5, 0.4),
    x = stats::rnorm(40),
    e = stats::runif(40, 1, 3),
    g = factor(rep(1:8, 5)),
    c1 = stats::rnorm(40),
    c2 = stats::rnorm(40),
    pos = stats::rgamma(40, 2, 1),
    p = stats::rbeta(40, 2, 2),
    p01 = c(rep(0, 6), rep(1, 3), stats::rbeta(31, 2, 2)),
    yp = stats::rpois(40, 2) + 1L
  )
}

test_that("drmTMB() stops before TMB when nothing can be estimated", {
  d <- nothing_to_estimate_data()
  ctl <- drm_control(parallel = "none", se = FALSE)
  cls <- "drmTMB_nothing_to_estimate_error"

  expect_error(
    drmTMB(bf(y ~ 0), family = poisson(), data = d, control = ctl),
    class = cls
  )
  expect_error(
    drmTMB(bf(y ~ 0), family = poisson(), data = d, control = ctl),
    "nothing to estimate"
  )
  expect_error(
    drmTMB(bf(y ~ -1), family = poisson(), data = d, control = ctl),
    class = cls
  )
  expect_error(
    drmTMB(bf(y ~ 0 + offset(log(e))), family = poisson(), data = d, control = ctl),
    class = cls
  )
  expect_error(
    drmTMB(bf(z ~ 0), family = binomial(), data = d, control = ctl),
    class = cls
  )
  expect_error(
    drmTMB(bf(cbind(s, 5 - s) ~ 0), family = binomial(), data = d, control = ctl),
    class = cls
  )
})

# A formula such as `sigma ~ 0` gives a design without columns. The start
# value kept for it is not a parameter of the model, so a model whose formulas
# are all empty has nothing to estimate in a family with a scale parameter too.
# Before, these calls returned a fit with df = 1 or more.
test_that("drmTMB() stops when every formula of a scale family is empty", {
  d <- nothing_to_estimate_data()
  ctl <- drm_control(parallel = "none", se = FALSE)
  cls <- "drmTMB_nothing_to_estimate_error"
  expect_refused <- function(formula, family, ...) {
    expect_error(
      drmTMB(formula, family = family, data = d, control = ctl, ...),
      class = cls
    )
  }

  expect_refused(bf(c1 ~ 0, sigma ~ 0), gaussian())
  expect_refused(bf(c1 ~ 0, sigma ~ 0), gaussian(), REML = TRUE)
  expect_refused(bf(y ~ 0, sigma ~ 0), nbinom2())
  expect_refused(bf(y ~ 0 + offset(log(e)), sigma ~ 0), nbinom2())
  expect_refused(bf(pos ~ 0, sigma ~ 0), Gamma(link = "log"))
  expect_refused(bf(pos ~ 0, sigma ~ 0), lognormal())
  expect_refused(bf(p ~ 0, sigma ~ 0), beta_family())
  expect_refused(bf(cbind(s, 5 - s) ~ 0, sigma ~ 0), beta_binomial())
  expect_refused(bf(c1 ~ 0, sigma ~ 0, nu ~ 0), student())
  expect_refused(bf(c1 ~ 0, sigma ~ 0, nu ~ 0), skew_normal())
  expect_refused(
    bf(p01 ~ 0, sigma ~ 0, zoi ~ 0, coi ~ 0),
    zero_one_beta()
  )
  expect_refused(bf(yp ~ 0, sigma ~ 0), truncated_nbinom2())
  expect_refused(
    bf(mu1 = c1 ~ 0, mu2 = c2 ~ 0, sigma1 ~ 0, sigma2 ~ 0, rho12 ~ 0),
    biv_gaussian()
  )
})

test_that("a coefficient without a design column is not counted", {
  start <- list(
    beta_mu = numeric(0), beta_sigma = 0, beta_zoi = 0, beta_coi = 0,
    beta_sd_mu = 0, log_sd_mu = 0
  )
  empty <- matrix(0, 3L, 0L)
  one <- matrix(1, 3L, 1L)
  tmb_data <- list(
    X_mu = empty, X_sigma = empty, X_zi = empty, X_nu = one, X_sd_mu = empty,
    has_mi = 0L
  )
  # Only the listed response coefficients are dropped: `beta_sd_mu` stays.
  expect_named(
    drm_starts_with_design_columns(start, tmb_data),
    c("beta_mu", "beta_coi", "beta_sd_mu", "log_sd_mu")
  )
  tmb_data$X_sigma <- one
  expect_named(
    drm_starts_with_design_columns(start, tmb_data),
    c("beta_mu", "beta_sigma", "beta_coi", "beta_sd_mu", "log_sd_mu")
  )
  # A zero-one beta missing predictor reads `beta_zoi` without a design.
  tmb_data$has_mi <- 1L
  expect_named(
    drm_starts_with_design_columns(start, tmb_data),
    c("beta_mu", "beta_sigma", "beta_zoi", "beta_coi", "beta_sd_mu", "log_sd_mu")
  )
})

test_that("models with something to estimate still fit without a mean coefficient", {
  skip_on_cran()
  d <- nothing_to_estimate_data()
  ctl <- drm_control(parallel = "none", se = FALSE)
  fit_quiet <- function(...) {
    suppressWarnings(drmTMB(..., data = d, control = ctl))
  }

  # Random effects only.
  fit_re <- fit_quiet(bf(y ~ 0 + (1 | g)), family = poisson())
  expect_s3_class(fit_re, "drmTMB")
  expect_length(coef(fit_re)$mu, 0L)

  # An offset plus another parameter.
  fit_nb <- fit_quiet(bf(y ~ 0 + offset(log(e))), family = nbinom2())
  expect_s3_class(fit_nb, "drmTMB")
  expect_true(is.finite(as.numeric(logLik(fit_nb))))

  # Only a scale parameter.
  fit_g <- fit_quiet(bf(y ~ 0), family = gaussian())
  expect_s3_class(fit_g, "drmTMB")
  expect_equal(
    unname(sigma(fit_g))[[1L]], sqrt(mean(d$y^2)), tolerance = 1e-4
  )

  # One slope and no intercept.
  fit_x <- fit_quiet(bf(y ~ 0 + x), family = poisson())
  expect_s3_class(fit_x, "drmTMB")
  expect_length(coef(fit_x)$mu, 1L)

  # An empty scale formula next to a mean formula: sigma is fixed at 1.
  fit_s0 <- fit_quiet(bf(c1 ~ x, sigma ~ 0), family = gaussian())
  expect_s3_class(fit_s0, "drmTMB")
  expect_equal(
    as.numeric(logLik(fit_s0)),
    sum(stats::dnorm(
      d$c1, stats::fitted(stats::lm(c1 ~ x, data = d)), 1, log = TRUE
    )),
    tolerance = 1e-6
  )

  # Empty mean and scale formulas, with a random effect or another parameter.
  expect_s3_class(
    fit_quiet(bf(c1 ~ 0 + (1 | g), sigma ~ 0), family = gaussian()),
    "drmTMB"
  )
  expect_s3_class(
    fit_quiet(bf(c1 ~ 0, sigma ~ 0), family = student()),
    "drmTMB"
  )
  expect_s3_class(
    fit_quiet(
      bf(p01 ~ 0, sigma ~ 0, zoi ~ 1, coi ~ 0),
      family = zero_one_beta()
    ),
    "drmTMB"
  )

  # truncated_nbinom2() with `y ~ 0` used to stop with "subscript out of
  # bounds" while the start values were built.
  fit_tr <- fit_quiet(bf(yp ~ 0), family = truncated_nbinom2())
  expect_s3_class(fit_tr, "drmTMB")
  expect_length(coef(fit_tr)$mu, 0L)
  expect_length(coef(fit_tr)$sigma, 1L)
})

test_that("the free-parameter count follows the TMB map", {
  start <- list(beta_mu = numeric(0), beta_sigma = 0, u = c(0, 0, 0))
  expect_identical(drm_count_free_tmb_parameters(start, list()), 4)
  expect_identical(
    drm_count_free_tmb_parameters(
      start,
      list(beta_sigma = factor(NA), u = factor(c(NA, NA, NA)))
    ),
    0
  )
  expect_identical(
    drm_count_free_tmb_parameters(start, list(u = factor(c(1, 1, NA)))),
    2
  )
})

test_that("sigma ~ 0 with aggregate_gaussian = TRUE does not reach TMB's aggregated path", {
  # Both calls used to end the R session with a segfault.
  dat <- data.frame(y = c(0.4, -0.2, 1.1, 0.3, 0.9, -0.5), g = rep(c("a", "b"), 3))
  ctl <- drm_control(aggregate_gaussian = TRUE)
  expect_error(
    drmTMB(bf(y ~ 0, sigma ~ 0), data = dat, control = ctl),
    class = "drmTMB_nothing_to_estimate_error"
  )
  fit <- suppressWarnings(drmTMB(bf(y ~ 1, sigma ~ 0), data = dat, control = ctl))
  full <- suppressWarnings(drmTMB(bf(y ~ 1, sigma ~ 0), data = dat))
  expect_equal(as.numeric(suppressWarnings(logLik(fit))), as.numeric(suppressWarnings(logLik(full))))
  expect_equal(coef(fit)$mu, coef(full)$mu)
  # Aggregation still runs when sigma has a coefficient.
  agg <- drmTMB(bf(y ~ g, sigma ~ 1), data = dat, control = ctl)
  expect_true(agg$model$aggregation$gaussian$enabled)
})
