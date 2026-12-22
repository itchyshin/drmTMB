# Meta-analysis and response-scale prediction (R/drmTMB.R meta path, R/predict-parameters.R).

test_that("meta_V Gaussian fits support predict_parameters for each study row", {
  set.seed(112586)
  dat <- data.frame(
    y = c(0.1, 0.2, 0.25),
    se = c(0.05, 0.04, 0.05),
    study = factor(1:3)
  )
  V <- diag(dat$se^2)
  fit <- drmTMB(
    bf(y ~ 1 + meta_V(V = V), sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  pp <- predict_parameters(fit, dpar = "mu", type = "response")
  expect_equal(nrow(pp), 3L)
  expect_equal(length(fitted(fit)), 3L)
  # The known sampling variances must enter the likelihood and the weights.
  tau <- predict_parameters(fit, dpar = "sigma", type = "response")$estimate
  total_sd <- sqrt(dat$se^2 + tau^2)
  expect_equal(
    pp$estimate,
    rep(stats::weighted.mean(dat$y, total_sd^-2), 3L),
    tolerance = 1e-5
  )
  expect_equal(
    as.numeric(logLik(fit)),
    sum(stats::dnorm(dat$y, pp$estimate, total_sd, log = TRUE)),
    tolerance = 1e-8
  )
})

test_that("Gamma predict_parameters returns positive response-scale scale", {
  set.seed(112587)
  dat <- data.frame(y = stats::rgamma(16, shape = 2, scale = 2), x = stats::rnorm(16))
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = Gamma(link = "log"),
    data = dat,
    control = drm_control(se = FALSE)
  )
  sig <- predict_parameters(fit, dpar = "sigma", type = "response", newdata = dat[1:2, ])
  expect_equal(nrow(sig), 2L)
  expect_true(all(sig$estimate > 0))
  mu <- predict_parameters(fit, dpar = "mu", type = "response", newdata = dat[1, ])
  expect_gt(mu$estimate, 0)
})