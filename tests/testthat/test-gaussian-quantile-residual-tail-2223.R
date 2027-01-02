# Gaussian quantile residuals stay finite in extreme tails (#2223).

test_that("univariate gaussian quantile residuals match standardized residuals in the upper tail (#2223)", {
  train <- data.frame(y = c(stats::qnorm(stats::ppoints(400)), 16, -16))
  fit <- drmTMB(
    bf(y ~ 1, sigma ~ 1),
    family = gaussian(),
    data = train,
    control = drm_control(se = FALSE)
  )
  expect_true(convergence_info(fit)$converged)
  standardized <- residuals(fit) / predict(fit, dpar = "sigma")
  quantile <- residuals(fit, type = "quantile")
  tail_df <- tail(data.frame(y = train$y, standardized, quantile), 2)
  expect_true(all(is.finite(tail_df$quantile)))
  expect_equal(tail_df$quantile, tail_df$standardized, tolerance = 1e-6)
  expect_equal(tail_df$quantile[1L], -tail_df$quantile[2L], tolerance = 1e-6)
})

test_that("bivariate gaussian marginal quantile residuals stay finite in the tail (#2223)", {
  set.seed(2223)
  n <- 200L
  y1 <- c(stats::qnorm(stats::ppoints(n - 2L)), 14, -14)
  y2 <- stats::rnorm(n, sd = 1.2)
  dat <- data.frame(y1 = y1, y2 = y2)
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ 1,
      mu2 = y2 ~ 1,
      sigma1 = ~ 1,
      sigma2 = ~ 1,
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  expect_true(convergence_info(fit)$converged)
  for (resp in c(1L, 2L)) {
    y <- if (resp == 1L) dat$y1 else dat$y2
    dpar_mu <- if (resp == 1L) "mu1" else "mu2"
    dpar_sigma <- if (resp == 1L) "sigma1" else "sigma2"
    standardized <- (y - predict(fit, dpar = dpar_mu, type = "response")) /
      predict(fit, dpar = dpar_sigma)
    quantile <- residuals(fit, type = "quantile", response = resp)
    if (resp == 1L) {
      tail_idx <- (n - 1L):n
      expect_true(all(is.finite(quantile[tail_idx])))
      expect_equal(
        quantile[tail_idx],
        standardized[tail_idx],
        tolerance = 1e-6
      )
    } else {
      expect_true(all(is.finite(quantile)))
    }
  }
})