test_that("BIC uses likelihood weight mass; nobs() keeps all rows (#1699, #1895)", {
  dat <- data.frame(y = 1:10, x = 1:10)
  w <- rep(1, 10)
  w[5] <- 0
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    weights = w,
    control = drm_control(se = FALSE)
  )
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat[-5, ],
    control = drm_control(se = FALSE)
  )
  expect_equal(nobs(fit_w), 10L)
  expect_equal(nobs(fit_d), 9L)
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)), tolerance = 1e-8)
  expect_equal(BIC(fit_w), BIC(fit_d), tolerance = 1e-8)
})

test_that("uniform weights match replication for BIC; nobs counts rows (#1863)", {
  set.seed(2)
  d <- data.frame(y = rnorm(30), x = rnorm(30))
  f_unit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = d,
    family = gaussian(),
    control = drm_control(se = FALSE)
  )
  d$w <- 2
  f_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = d,
    family = gaussian(),
    weights = d$w,
    control = drm_control(se = FALSE)
  )
  d_rep <- d[rep(seq_len(nrow(d)), each = 2), c("y", "x")]
  f_rep <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = d_rep,
    family = gaussian(),
    control = drm_control(se = FALSE)
  )
  expect_equal(as.numeric(logLik(f_w)), as.numeric(logLik(f_rep)), tolerance = 1e-6)
  expect_equal(AIC(f_w), AIC(f_rep), tolerance = 1e-6)
  expect_equal(nobs(f_w), 30L)
  expect_equal(nobs(f_rep), 60L)
  expect_equal(BIC(f_w), BIC(f_rep), tolerance = 1e-6)
})