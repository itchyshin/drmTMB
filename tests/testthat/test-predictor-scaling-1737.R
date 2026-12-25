# refs #1737: default drmTMB() fits must keep Wald SEs invariant to predictor
# scale and shift. The issue reproducer uses 150 deterministic rows.

predictor_scaling_1737_data <- function() {
  n <- 150L
  i <- seq_len(n)
  u <- (i * 0.6180339887) %% 1
  x <- 2 * sin(1.7 * i) + cos(0.37 * i)
  yb <- stats::qbinom(u, 8, stats::plogis(0.4 + 0.4 * x))
  d <- data.frame(x = x, s = yb, fl = 8 - yb)
  d$yn <- stats::qnbinom(u, size = 4, mu = exp(0.8 + 0.25 * x))
  d$yp <- stats::qpois(u, exp(0.7 + 0.24 * x))
  d$yg <- stats::qgamma(u, shape = 4, rate = 4 / exp(0.8 + 0.2 * x))
  d$yb <- pmin(
    pmax(
      stats::qbeta(
        u,
        8 * stats::plogis(0.2 + 0.2 * x),
        8 * (1 - stats::plogis(0.2 + 0.2 * x))
      ),
      1e-4
    ),
    1 - 1e-4
  )
  d$x1e4 <- d$x * 1e4
  d$xshift <- d$x + 1000
  d$x1em4 <- d$x * 1e-4
  d
}

predictor_scaling_1737_fit <- function(family, response, d, predictor) {
  d$z <- d[[predictor]]
  formula <- switch(
    family,
    binomial = bf(cbind(s, fl) ~ z),
    nbinom2 = bf(yn ~ z, sigma ~ 1),
    beta_family = bf(yb ~ z, sigma ~ 1),
    poisson = bf(yp ~ z),
    Gamma = bf(yg ~ z, sigma ~ 1)
  )
  fam <- switch(
    family,
    binomial = stats::binomial(),
    nbinom2 = nbinom2(),
    beta_family = beta_family(),
    poisson = stats::poisson(),
    Gamma = stats::Gamma(link = "log")
  )
  suppressWarnings(drmTMB(formula, family = fam, data = d))
}

predictor_scaling_1737_se <- function(fit) {
  V <- tryCatch(stats::vcov(fit), error = function(e) NULL)
  if (is.null(V)) {
    return(NA_real_)
  }
  unname(sqrt(diag(V)))[2L]
}

test_that("the #1737 trigger leaves a well-scaled mu design on the ordinary path", {
  needs_condition <- getFromNamespace("drm_mu_design_needs_condition", "drmTMB")
  X <- cbind(`(Intercept)` = 1, x = stats::rnorm(40))
  expect_false(needs_condition(X))
  expect_true(needs_condition(cbind(X, x1e4 = X[, "x"] * 1e4)))
  expect_true(needs_condition(
    cbind(X[, 1, drop = FALSE], xshift = X[, "x"] + 1000)
  ))
  issue_x <- 2 * sin(1.7 * seq_len(150L)) + cos(0.37 * seq_len(150L))
  expect_true(needs_condition(
    cbind(`(Intercept)` = 1, xshift = issue_x + 1000)
  ))
  expect_true(needs_condition(cbind(X[, 1, drop = FALSE], xsmall = X[, "x"] * 1e-4)))
})

test_that("a well-scaled default Gaussian fit does not store a conditioning record", {
  set.seed(1737)
  x <- stats::rnorm(80)
  d <- data.frame(x = x, y = 0.5 + 0.3 * x + stats::rnorm(80, sd = 0.4))
  fit <- drmTMB(bf(y ~ x), family = stats::gaussian(), data = d)
  expect_null(fit$model$condition_mu_fe)
  expect_identical(convergence_status(fit), "converged")
})

test_that("default binomial slope SE on x * 1e4 matches SE on x divided by 1e4", {
  d <- predictor_scaling_1737_data()
  fit_x <- predictor_scaling_1737_fit("binomial", "s", d, "x")
  fit_1e4 <- predictor_scaling_1737_fit("binomial", "s", d, "x1e4")
  se_x <- predictor_scaling_1737_se(fit_x)
  se_1e4 <- predictor_scaling_1737_se(fit_1e4)
  expect_true(is_converged(fit_1e4))
  expect_false(is.null(fit_1e4$model$condition_mu_fe))
  expect_equal(se_1e4, se_x / 1e4, tolerance = 1e-3)
  expect_equal(
    as.numeric(logLik(fit_x)), as.numeric(logLik(fit_1e4)),
    tolerance = 1e-6
  )
})

test_that("default fits keep slope SEs after scaling or shifting the issue predictors", {
  d <- predictor_scaling_1737_data()
  families <- c("binomial", "nbinom2", "beta_family", "poisson", "Gamma")
  for (family in families) {
    fit_x <- predictor_scaling_1737_fit(family, NULL, d, "x")
    se_x <- predictor_scaling_1737_se(fit_x)
    expect_true(is.finite(se_x), info = family)
    for (predictor in c("x1e4", "xshift", "x1em4")) {
      fit <- predictor_scaling_1737_fit(family, NULL, d, predictor)
      se <- predictor_scaling_1737_se(fit)
      expected <- if (identical(predictor, "x1e4")) {
        se_x / 1e4
      } else if (identical(predictor, "x1em4")) {
        se_x / 1e-4
      } else {
        se_x
      }
      expect_true(is_converged(fit), info = paste(family, predictor))
      expect_identical(convergence_status(fit), "converged", info = paste(family, predictor))
      expect_true(is.finite(se), info = paste(family, predictor))
      expect_equal(
        se, expected,
        tolerance = 1e-3,
        info = paste(family, predictor)
      )
      expect_equal(
        as.numeric(logLik(fit_x)), as.numeric(logLik(fit)),
        tolerance = 1e-6,
        info = paste(family, predictor)
      )
    }
  }
})

test_that("a year-like predictor stays converged with finite slope SE", {
  d <- predictor_scaling_1737_data()
  d$year <- d$x + 2020
  fit_x <- predictor_scaling_1737_fit("binomial", "s", d, "x")
  fit_year <- predictor_scaling_1737_fit("binomial", "s", d, "year")
  se_x <- predictor_scaling_1737_se(fit_x)
  se_year <- predictor_scaling_1737_se(fit_year)
  expect_true(is_converged(fit_year))
  expect_identical(convergence_status(fit_year), "converged")
  expect_equal(se_year, se_x, tolerance = 1e-3)
})

test_that("REML with a shifted predictor does not warn unless conditioning was requested", {
  set.seed(3)
  d <- data.frame(x = stats::rnorm(60) + 1000)
  d$y <- stats::rnorm(60, 0.2 * d$x, 0.5)
  expect_no_warning(
    fit <- drmTMB(bf(y ~ x), family = stats::gaussian(), data = d, REML = TRUE),
    class = "drmTMB_condition_mu_fe_not_applied_warning"
  )
  expect_null(fit$model$condition_mu_fe)
})
