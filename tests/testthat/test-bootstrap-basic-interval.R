# Issue #1315: opt-in basic (reflected) bootstrap interval.

test_that("bootstrap_basic_interval reflects quantiles about the seed estimate", {
  target <- data.frame(
    transformation = "linear_predictor", estimate = 1, link_estimate = 1
  )
  draws <- data.frame(estimate = seq(0, 1, length.out = 101), link_estimate = NA_real_)
  probs <- c(0.025, 0.975)
  q <- stats::quantile(draws$estimate, probs, names = FALSE, type = 8)
  expect_equal(drmTMB:::bootstrap_basic_interval(draws, target, probs), 2 - rev(q))
  expect_gt(
    drmTMB:::bootstrap_basic_interval(draws, target, probs)[[1L]],
    drmTMB:::bootstrap_percentile_interval(draws, target, probs)[[1L]]
  )
})

test_that("basic interval reflects exp-linked draws before back-transforming", {
  target <- data.frame(
    transformation = "exp", estimate = exp(-0.5), link_estimate = -0.5
  )
  link <- c(-2.1, -1.3, -0.9, -0.8, -0.6, -0.2, 0, 0.5)
  draws <- data.frame(estimate = exp(link), link_estimate = link)
  probs <- c(0.15, 0.85)
  q_link <- stats::quantile(link, probs, names = FALSE, type = 8)
  out <- drmTMB:::bootstrap_basic_interval(draws, target, probs)
  expect_equal(out, exp(2 * target$link_estimate - rev(q_link)))
  expect_true(all(out > 0))
  expect_lt(out[[1L]], out[[2L]])

  # An SD estimated at zero has no finite link value to reflect about.
  zero <- data.frame(transformation = "exp", estimate = 0, link_estimate = -Inf)
  expect_equal(
    drmTMB:::bootstrap_basic_interval(draws, zero, probs),
    drmTMB:::bootstrap_percentile_interval(draws, zero, probs)
  )
})

test_that("confint(method = 'bootstrap') accepts bootstrap_interval", {
  set.seed(1)
  d <- data.frame(x = stats::rnorm(60))
  d$y <- 0.3 + 0.5 * d$x + stats::rnorm(60) * exp(0.1 * d$x)
  fit <- drmTMB(bf(y ~ x, sigma ~ x), family = gaussian(), data = d)
  pct <- confint(fit, parm = "fixef:sigma:(Intercept)", method = "bootstrap", R = 30, seed = 1)
  bas <- confint(fit, parm = "fixef:sigma:(Intercept)", method = "bootstrap", R = 30, seed = 1,
                 bootstrap_interval = "basic")
  expect_identical(bas$conf.status, "bootstrap")
  expect_true(all(is.finite(c(bas$lower, bas$upper))) && bas$lower < bas$upper)
  expect_false(isTRUE(all.equal(pct$lower, bas$lower)))
  expect_error(
    confint(fit, parm = "fixef:sigma:(Intercept)", method = "bootstrap", R = 30,
            bootstrap_interval = "bca")
  )
})

test_that("basic bootstrap refits a Gaussian REML fit by REML", {
  d <- data.frame(x = seq_len(12L))
  d$y <- 0.3 + 0.5 * d$x +
    c(-1, 0.2, 1.3, -0.4, 0.8, -0.7, 0.5, -1.2, 0.9, 0.1, -0.3, 0.6)
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = d, REML = TRUE)
  sims <- stats::simulate(fit, nsim = 10L, seed = 42L)
  design <- stats::model.matrix(~x, d)
  # Exact log residual SD by least squares: df = n - p for REML, n for ML.
  log_sd <- function(y, df) {
    0.5 * log(sum(stats::lm.fit(design, y)$residuals^2) / df)
  }
  run <- function(type) {
    out <- confint(
      fit, parm = "sigma", method = "bootstrap", R = 10L, seed = 42L,
      bootstrap_interval = type, level = 0.8
    )
    draws <- attr(out, "bootstrap.diagnostics")
    list(out = out, used = draws[draws$draw_used, , drop = FALSE])
  }

  basic <- run("basic")
  expect_identical(basic$out$conf.status, "bootstrap")
  reml_draws <- unname(vapply(sims[basic$used$bootstrap], log_sd, numeric(1L), df = 10))
  expect_equal(basic$used$link_estimate, reml_draws, tolerance = 1e-6)
  q_link <- stats::quantile(reml_draws, c(0.1, 0.9), names = FALSE, type = 8)
  expect_equal(
    c(basic$out$lower, basic$out$upper),
    exp(2 * log_sd(d$y, 10) - rev(q_link)),
    tolerance = 1e-6
  )

  # The default percentile path is unchanged: ML refits.
  pct <- run("percentile")
  ml_draws <- unname(vapply(sims[pct$used$bootstrap], log_sd, numeric(1L), df = 12))
  expect_equal(pct$used$link_estimate, ml_draws, tolerance = 1e-6)
})
