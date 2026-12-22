# Issue #1931: for a constant residual correlation, summary()'s Wald interval
# on the correlation parameter and confint(parm = "rho12") are the same
# correlation-scale interval. The coefficient row rho12:(Intercept) is the
# linear predictor and is not this parameter.

test_that("summary() Wald CI for rho12 matches confint() on the correlation scale (#1931)", {
  set.seed(271127803)
  n <- 100
  dat <- data.frame(x = stats::rnorm(n))
  z1 <- stats::rnorm(n)
  z2 <- 0.55 * z1 + sqrt(1 - 0.55^2) * stats::rnorm(n)
  dat$y1 <- 0.2 + 0.4 * dat$x + z1
  dat$y2 <- -0.1 + 0.25 * dat$x + z2
  fit <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1),
    family = biv_gaussian(),
    data = dat,
    control = drm_control(parallel = "none", se = TRUE)
  )

  sm <- summary(fit, conf.int = TRUE, method = "wald")
  ci <- confint(fit, parm = "rho12", method = "wald")
  row <- sm$parameters["rho12", ]

  expect_equal(row$component, "residual-correlation")
  expect_equal(row$scale, "response")
  expect_equal(unname(ci$scale), "response")
  expect_equal(unname(ci$transformation), "rho12_tanh")
  expect_equal(row$conf.low, unname(ci$lower))
  expect_equal(row$conf.high, unname(ci$upper))
  expect_equal(row$conf.status, "wald")
  expect_equal(unname(ci$conf.status), "wald")
  expect_equal(row$estimate, unique(rho12(fit)))
  expect_lt(row$conf.low, row$estimate)
  expect_gt(row$conf.high, row$estimate)
  expect_true(row$conf.low > -1 && row$conf.high < 1)

  stored <- sm$confint[sm$confint$parm == "rho12", , drop = FALSE]
  expect_equal(nrow(stored), 1L)
  expect_equal(stored$lower, unname(ci$lower))
  expect_equal(stored$upper, unname(ci$upper))

  # The coefficient row stays on the atanh link: its estimate is the linear
  # predictor and its bounds map to the correlation bounds through the guarded
  # transform rho = 0.999999 * tanh(eta).
  coef_row <- sm$coefficients["rho12:(Intercept)", ]
  expect_equal(coef_row$estimate, unname(fit$coefficients$rho12))
  expect_equal(
    0.999999 * tanh(coef_row$conf.low),
    unname(ci$lower),
    tolerance = 1e-10
  )
  expect_equal(
    0.999999 * tanh(coef_row$conf.high),
    unname(ci$upper),
    tolerance = 1e-10
  )
})
