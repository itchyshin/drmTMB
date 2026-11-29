# Rule A (29 Nov): nobs() counts every model-frame row, including zero-weight
# rows. BIC() uses the count of rows with weight > 0, not sum(weights).
# Weights stay prior weights, not frequency weights.

drm_1129_bic_n <- function(fit) {
  ll <- as.numeric(logLik(fit))
  k <- as.numeric(attr(logLik(fit), "df"))
  exp((as.numeric(BIC(fit)) + 2 * ll) / k)
}

test_that("BIC uses the positive-row count; nobs() keeps all rows (#1699, #1895)", {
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
  expect_equal(drm_1129_bic_n(fit_w), 9)
})

test_that("uniform weights are not frequency weights for BIC (#1863)", {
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
  expect_equal(drm_1129_bic_n(f_w), 30)
  expect_equal(drm_1129_bic_n(f_rep), 60)
  expect_equal(drm_1129_bic_n(f_unit), 30)
  expect_false(isTRUE(all.equal(BIC(f_w), BIC(f_rep), tolerance = 1e-6)))
})

test_that("a non-unit positive weight still counts as one BIC row (#1863)", {
  set.seed(3)
  d <- data.frame(y = rnorm(12), x = rnorm(12))
  d$w <- c(0, 2, 0.5, rep(1, 9))
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = d,
    family = gaussian(),
    weights = d$w,
    control = drm_control(se = FALSE)
  )
  expect_equal(nobs(fit), 12L)
  expect_equal(sum(d$w), 11.5)
  expect_equal(drm_1129_bic_n(fit), sum(d$w > 0))
  expect_false(isTRUE(all.equal(drm_1129_bic_n(fit), sum(d$w))))
})
