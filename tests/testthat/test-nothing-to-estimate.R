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
    g = factor(rep(1:8, 5))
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
