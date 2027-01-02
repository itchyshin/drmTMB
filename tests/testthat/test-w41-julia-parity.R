# Use the closed-form lognormal ML fit for the Julia transport stub. The
# bridge sends a median in both fitted and dpars$mu, and an SD on log(y).
w41_lognormal_data <- function() {
  i <- seq_len(80)
  x <- seq(-1, 1, length.out = length(i))
  z <- 0.18 * cos(i / 7)
  data.frame(x, z, y = exp(0.7 + 0.25 * x + z + 0.24 * sin(2.1 * i)))
}

w41_lognormal_result <- function(data, offset = 0) {
  ols <- stats::lm.fit(cbind(1, data$x), log(data$y) - offset)
  mu <- ols$fitted.values + offset
  sigma <- sqrt(mean(ols$residuals^2))
  list(
    coef_names = c("mu_(Intercept)", "mu_x", "sigma_(Intercept)"),
    coefficients = c(ols$coefficients, log(sigma)),
    vcov = matrix(NA_real_, 3, 3), nobs = nrow(data), converged = TRUE,
    fitted = exp(mu), residuals = data$y - exp(mu),
    dpars = list(mu = exp(mu), sigma = rep(sigma, nrow(data)))
  )
}

test_that("lognormal bridge fitted means and residuals include the mu offset (#2177)", {
  dat <- w41_lognormal_data()
  form <- bf(y ~ x + offset(z), sigma ~ 1)
  tmb <- drmTMB(form, family = lognormal(), data = dat, engine = "tmb")
  result <- w41_lognormal_result(dat, dat$z)
  jul <- new_drmTMB_julia(result, quote(drmTMB()), form, lognormal(), dat, "lognormal")
  mu <- log(result$dpars$mu)
  expected <- exp(mu + result$dpars$sigma^2 / 2)

  expect_gt(min(expected - result$fitted), 0.01)
  expect_equal(fitted(jul), expected, tolerance = 1e-12)
  expect_equal(residuals(jul), dat$y - expected, tolerance = 1e-12)
  expect_equal(fitted(jul), fitted(tmb), tolerance = 1e-12)
  expect_equal(residuals(jul, type = "response"), residuals(tmb), tolerance = 1e-12)
  expect_equal(predict(jul, dpar = "mu"), mu, tolerance = 1e-12)
  nd <- dat[c(8, 1, 8), ]
  nd$z <- nd$z + log(2)
  expect_equal(predict(jul, nd, dpar = "mu"), mu[c(8, 1, 8)] + log(2), tolerance = 1e-12)
  expect_equal(predict(jul, nd, dpar = "mu"), predict(tmb, nd, dpar = "mu"), tolerance = 1e-12)
  nd$z[1] <- Inf
  expect_error(predict(jul, nd, dpar = "mu"), "finite")
  expect_error(predict(jul, dat["x"], dpar = "mu"), "missing.*z")
})

test_that("only fixed lognormal location offsets pass the Julia bridge (#2177)", {
  dat <- w41_lognormal_data()
  dat$g <- factor(rep(1:8, each = 10))
  testthat::local_mocked_bindings(
    drm_julia_call_bridge = function(formula, family, data, tree, options) {
      expect_identical(family, "lognormal")
      expect_match(formula$mu, "offset(z)", fixed = TRUE)
      expect_equal(data$z, dat$z)
      expect_identical(unlist(options$coef_labels$mu), c("(Intercept)", "x"))
      w41_lognormal_result(data, data$z)
    }
  )
  fit <- function(form) drmTMB(form, family = lognormal(), data = dat, engine = "julia")
  expect_error(fit(bf(y ~ x, sigma ~ offset(z))), class = "drmTMB_julia_offset_unsupported")
  expect_error(fit(bf(y ~ x + offset(z) + (1 | g))), class = "drmTMB_julia_offset_unsupported")
  jul <- fit(bf(y ~ x + offset(z), sigma ~ 1))
  expect_equal(fitted(jul)[1], 1.9136581136788393, tolerance = 1e-12)
  expect_equal(predict_parameters(jul, dpar = "mu")$estimate,
               predict(jul, dpar = "mu"), tolerance = 1e-12)
})

test_that("lognormal parameter tables retain meanlog across rows and scales (#2180)", {
  dat <- w41_lognormal_data()
  form <- bf(y ~ x, sigma ~ 1)
  tmb <- drmTMB(form, family = lognormal(), data = dat, engine = "tmb")
  result <- w41_lognormal_result(dat)
  jul <- new_drmTMB_julia(result, quote(drmTMB()), form, lognormal(), dat, "lognormal")
  rows <- c(4, 80, 1, 4)
  params <- function(fit, type, dpar, data = NULL) {
    predict_parameters(fit, newdata = data, dpar = dpar, type = type)$estimate
  }
  expect_equal(jul$bridge$dpars$mu[4], 1.6460760412905504, tolerance = 1e-12)
  for (type in c("response", "link")) {
    mu <- params(jul, type, "mu")
    expect_equal(mu[4], 0.49839429881267938, tolerance = 1e-12)
    expect_equal(mu, log(result$dpars$mu), tolerance = 1e-12)
    expect_equal(mu, params(tmb, type, "mu"), tolerance = 1e-12)
    expect_equal(mu[rows], params(jul, type, "mu", dat[rows, ]), tolerance = 1e-12)
    sigma <- params(jul, type, "sigma")
    expect_equal(sigma, params(tmb, type, "sigma"), tolerance = 1e-12)
    expect_equal(sigma[rows], params(jul, type, "sigma", dat[rows, ]), tolerance = 1e-12)
  }
  expect_identical(jul$bridge$dpars, result$dpars)
  jul$model <- NULL
  expect_equal(params(jul, "response", "mu"), params(jul, "link", "mu"), tolerance = 0)
})

test_that("lognormal tables retain locations too small to recover from the median", {
  dat <- w41_lognormal_data()
  result <- w41_lognormal_result(dat)
  result$coefficients[1:2] <- c(0, 1e-17)
  mu <- dat$x * 1e-17
  result$dpars$mu <- result$fitted <- exp(mu)
  result$residuals <- dat$y - result$fitted
  jul <- new_drmTMB_julia(result, quote(drmTMB()), bf(y ~ x, sigma ~ 1),
                         lognormal(), dat, "lognormal")
  expect_true(all(result$dpars$mu == 1))
  expect_identical(predict_parameters(jul, dpar = "mu")$estimate, mu)
})

test_that("binomial correlation at the transform guard remains discoverable (#2212)", {
  i <- seq_len(240)
  g <- factor(rep(seq_len(20), each = 12))
  x <- rep(seq(-1.5, 1.5, length.out = 12), 20)
  k <- as.integer(g)
  eta <- 0.15 + 0.45 * x + 0.8 * sin(k * 0.7) +
    (0.4 * cos(k * 0.8) + 0.3 * sin(k * 0.7)) * x
  y <- as.integer(round(12 * plogis(eta) + sin(i * 0.6)))
  dat <- data.frame(y, failures = 12L - y, x, g)
  form <- bf(cbind(y, failures) ~ x + (1 + x | g),
             sd(g, coef = "(Intercept)") ~ 1, sd(g, coef = "x") ~ 1)
  tmb <- drmTMB(form, data = dat, family = binomial(), engine = "tmb")
  # Replay the TMB estimates at the same response-scale correlation. Julia
  # transports the correlation as a guarded atanh coordinate.
  guard <- 0.99999999
  payload <- drm_julia_bridge_payload(form, "binomial", dat, environment())
  labels <- payload$coef_labels
  result <- list(
    coef_names = unlist(Map(function(block, terms) paste0(block, "_", terms),
                            names(labels), labels), use.names = FALSE),
    coefficients = c(unlist(coef(tmb)), atanh(tmb$corpars$mu / guard)),
    vcov = matrix(NA_real_, 5, 5), nobs = nrow(dat), converged = TRUE
  )
  jul <- new_drmTMB_julia(result, quote(drmTMB()), form, binomial(), dat,
                         "binomial", bridge_payload = payload)
  interior <- profile_targets(jul)
  native <- profile_targets(tmb, ready_only = TRUE)
  cor <- interior$target_class == "random-effect-correlation"
  expect_equal(nrow(interior), 5L)
  expect_equal(sum(cor), 1L)
  expect_true(all(interior$profile_ready))
  expect_identical(interior$parm, native$parm)
  expect_equal(interior$estimate, native$estimate, tolerance = 1e-12)
  expect_equal(interior$link_estimate, native$link_estimate, tolerance = 1e-12)
  expect_equal(interior$link_estimate[cor], atanh(interior$estimate[cor] / guard))

  jul$corpars$mu[] <- guard - .Machine$double.eps
  near <- profile_targets(jul, ready_only = TRUE)
  expect_identical(near$parm, interior$parm)
  expect_equal(near$link_estimate[cor], atanh((guard - .Machine$double.eps) / guard))

  for (rho in c(guard, -guard, 1, -1)) {
    jul$corpars$mu[] <- rho
    all_targets <- profile_targets(jul)
    expect_identical(all_targets$parm, interior$parm)
    expect_identical(all_targets$estimate[cor], rho)
    expect_identical(all_targets$link_estimate[cor], NA_real_)
    expect_false(all_targets$profile_ready[cor])
    expect_identical(all_targets$profile_note[cor], "correlation_at_transform_boundary")
    expect_identical(profile_targets(jul, ready_only = TRUE), interior[!cor, ])
  }
  expect_error(confint(jul, parm = interior$parm[cor], method = "profile"),
               "correlation_at_transform_boundary")
})
