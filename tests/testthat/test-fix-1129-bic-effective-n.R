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

test_that("the #1699 reproduction: zero-weight BIC equals the dropped-row fit", {
  set.seed(1)
  d <- data.frame(y = rnorm(20), x = rnorm(20), w = c(rep(0, 5), rep(1, 15)))
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w
  )
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d[d$w > 0, ]
  )
  expect_equal(nobs(fit_w), 20L)
  expect_equal(nobs(fit_d), 15L)
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)), tolerance = 1e-8)
  expect_equal(AIC(fit_w), AIC(fit_d), tolerance = 1e-8)
  expect_equal(BIC(fit_w), BIC(fit_d), tolerance = 1e-8)
  expect_equal(drm_1129_bic_n(fit_w), 15)
})

test_that("BIC drops rows that are both zero-weight and missing-response (#1699)", {
  set.seed(1)
  d <- data.frame(y = rnorm(20), x = rnorm(20), w = c(rep(0, 5), rep(1, 15)))
  d$y[c(2, 10)] <- NA
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w
  )
  keep <- d$w > 0 & !is.na(d$y)
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d[keep, ]
  )
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)), tolerance = 1e-8)
  expect_equal(BIC(fit_w), BIC(fit_d), tolerance = 1e-8)
  expect_equal(drm_1129_bic_n(fit_w), sum(keep))
})

test_that("BIC(fit1, fit2) applies the positive-row n to every drmTMB fit (#1699)", {
  set.seed(1)
  d <- data.frame(y = rnorm(20), x = rnorm(20), w = c(rep(0, 5), rep(1, 15)))
  fit_a <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w
  )
  fit_b <- drmTMB(
    bf(y ~ 1, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w
  )
  tab <- BIC(fit_a, fit_b)
  expect_equal(tab$BIC[1], BIC(fit_a), tolerance = 1e-12)
  expect_equal(tab$BIC[2], BIC(fit_b), tolerance = 1e-12)
  expect_equal(drm_1129_bic_n(fit_b), 15)
})

test_that("bivariate Gaussian BIC ignores zero-weight rows (#1699)", {
  set.seed(2)
  b <- data.frame(
    y1 = rnorm(30), y2 = rnorm(30), x = rnorm(30),
    w = c(rep(0, 6), rep(1, 24))
  )
  form <- bf(
    mu1 = y1 ~ x, mu2 = y2 ~ x,
    sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1
  )
  fit_w <- drmTMB(form, family = biv_gaussian(), data = b, weights = b$w)
  fit_d <- drmTMB(form, family = biv_gaussian(), data = b[b$w > 0, ])
  expect_equal(nobs(fit_w), 30L)
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)), tolerance = 1e-8)
  expect_equal(BIC(fit_w), BIC(fit_d), tolerance = 1e-8)
})
