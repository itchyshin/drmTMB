nbinom2_q2_data <- function(
  n_group = 56L,
  n_each = 14L,
  sd_intercept = 0.65,
  sd_slope = 0.42,
  rho = 0.45,
  sigma = exp(-0.70),
  seed = 20260816L
) {
  set.seed(seed)
  id <- factor(rep(seq_len(n_group), each = n_each))
  n <- length(id)
  x <- stats::rnorm(n)
  z_intercept <- stats::rnorm(n_group)
  z_slope <- stats::rnorm(n_group)
  u_intercept <- sd_intercept * z_intercept
  u_slope <- sd_slope * (rho * z_intercept + sqrt(1 - rho^2) * z_slope)
  eta <- -0.25 + 0.70 * x + u_intercept[id] + u_slope[id] * x
  list(
    data = data.frame(
      count = stats::rnbinom(n, size = 1 / sigma^2, mu = exp(eta)),
      x = x,
      id = id
    ),
    truth = c(`(Intercept)` = sd_intercept, x = sd_slope, rho = rho)
  )
}

test_that("NB2 q2 parser admits only one unlabelled intercept-slope block", {
  sim <- nbinom2_q2_data(n_group = 12L, n_each = 8L, seed = 20260817L)
  fit <- drmTMB(
    bf(count ~ x + (1 + x | id), sigma ~ 1),
    family = nbinom2(),
    data = sim$data,
    control = drm_control(se = FALSE)
  )
  expect_equal(fit$model$random$mu$n_terms, 2L)
  expect_equal(fit$model$random$mu$n_cors, 1L)
  expect_named(fit$corpars$mu, "cor((Intercept),x | id)")
  raw_par <- selected_tmb_par_list(fit)
  expect_equal(
    unname(fit$corpars$mu),
    0.99999999 * tanh(unname(raw_par$eta_cor_mu)),
    tolerance = 1e-12
  )
  report <- fit$obj$report()
  expect_true(all(c("eta_cor_mu", "rho_mu_re") %in% names(report)))
  expect_false("logsech_mu_re" %in% names(report))
  expect_error(
    drmTMB(
      bf(count ~ x + (1 + x | p | id), sigma ~ 1),
      family = nbinom2(),
      data = sim$data
    ),
    "unlabelled Poisson intercept-slope block"
  )
  expect_error(
    drmTMB(
      bf(count ~ x + (1 + x + z | id), sigma ~ 1),
      family = nbinom2(),
      data = transform(sim$data, z = x^2)
    ),
    "unlabelled Poisson intercept-slope block"
  )
})

test_that("NB2 q2 likelihood, fitted effects, and gradients use the design-17 map", {
  skip_if_not_installed("numDeriv")
  sim <- nbinom2_q2_data(n_group = 24L, n_each = 10L, seed = 20260818L)
  fit <- drmTMB(
    bf(count ~ x + (1 + x | id), sigma ~ 1),
    family = nbinom2(),
    data = sim$data
  )
  expect_equal(fit$opt$convergence, 0L)
  expect_true(all(is.finite(c(fit$sdpars$mu, fit$corpars$mu))))
  raw_par <- selected_tmb_par_list(fit)
  latent <- unname(raw_par$u_mu)
  values <- drmTMB:::transform_mu_random_effects(
    latent, raw_par, fit$model$random$mu, fit$model$random_scale$mu,
    tmb_data = fit$model$tmb_data, binomial_q2 = FALSE
  )
  expect_equal(unname(fit$random_effects$mu$values), values, tolerance = 1e-10)

  theta <- fit$obj$par
  ad_gradient <- fit$obj$gr(theta)
  fd_gradient <- numDeriv::grad(
    fit$obj$fn, theta, method = "simple", method.args = list(eps = 1e-5)
  )
  expect_true(all(is.finite(c(ad_gradient, fd_gradient))))
  expect_lt(max(abs(ad_gradient - fd_gradient)) / (1 + max(abs(ad_gradient))), 2e-3)
})

test_that("NB2 q2 ML recovers a correlated random intercept and slope", {
  sim <- nbinom2_q2_data(seed = 20260816L)
  fit <- drmTMB(
    bf(count ~ x + (1 + x | id), sigma ~ 1),
    family = nbinom2(),
    data = sim$data
  )
  expect_equal(fit$opt$convergence, 0L)
  expect_equal(
    names(fit$sdpars$mu),
    c("(1 + x | id):(Intercept)", "(1 + x | id):x")
  )
  sd0 <- unname(fit$sdpars$mu[["(1 + x | id):(Intercept)"]])
  sd1 <- unname(fit$sdpars$mu[["(1 + x | id):x"]])
  rho_re <- unname(fit$corpars$mu[["cor((Intercept),x | id)"]])
  expect_lt(abs(sd0 - sim$truth[["(Intercept)"]]), 0.30)
  expect_lt(abs(sd1 - sim$truth[["x"]]), 0.30)
  expect_lt(abs(rho_re - sim$truth[["rho"]]), 0.30)
  raw_par <- selected_tmb_par_list(fit)
  expect_equal(rho_re, 0.99999999 * tanh(unname(raw_par$eta_cor_mu)), tolerance = 1e-12)
})

test_that("NB2 q2 rejection matrix stays closed", {
  sim <- nbinom2_q2_data(n_group = 10L, n_each = 8L, seed = 20260819L)
  q2 <- bf(count ~ x + (1 + x | id), sigma ~ 1)

  # REML is open for this block since #1742 (values: test-reml-all-families.R).
  expect_identical(
    suppressWarnings(drmTMB(q2, family = nbinom2(), data = sim$data, REML = TRUE))$estimator,
    "REML"
  )

  missing_dat <- sim$data
  missing_dat$count[[1L]] <- NA_integer_
  expect_error(
    drmTMB(
      q2,
      family = nbinom2(),
      data = missing_dat,
      missing = miss_control(response = "include")
    ),
    "missing-response integration",
    fixed = TRUE
  )

  expect_error(
    drmTMB(
      bf(count ~ x + (1 | id) + (1 + x | id), sigma ~ 1),
      family = nbinom2(),
      data = sim$data
    ),
    "unlabelled Poisson intercept-slope block"
  )

  expect_error(
    drmTMB(
      bf(count ~ x + (1 + x | id), sigma ~ 1, zi ~ 1),
      family = nbinom2(),
      data = sim$data
    ),
    "support one ordinary NB2"
  )

  expect_error(
    drmTMB(
      q2,
      family = tweedie(),
      data = transform(sim$data, count = pmax(count, 1))
    ),
    "random intercept"
  )

  const_dat <- sim$data
  const_dat$x <- as.numeric(const_dat$id)
  expect_error(
    drmTMB(q2, family = nbinom2(), data = const_dat),
    "need within-group variation in the slope predictor",
    fixed = TRUE
  )
})
