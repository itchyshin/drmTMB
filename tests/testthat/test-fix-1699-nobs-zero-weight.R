# Issue #1699 / RULE A: nobs() counts every likelihood row (zero weights included);
# BIC() uses the effective count sum(weights > 0), matching a fit that drops
# zero-weight rows for the penalty only. logLik and AIC are unchanged.

drm_1699_ctrl <- function() {
  drm_control(se = FALSE)
}

drm_1699_effective_n <- function(fit) {
  w <- weights(fit)
  sum(w > 0)
}

drm_1699_bic_n <- function(fit) {
  ll <- as.numeric(logLik(fit))
  k <- as.numeric(attr(logLik(fit), "df"))
  exp((as.numeric(BIC(fit)) + 2 * ll) / k)
}

drm_1699_aicc_from_nobs <- function(fit) {
  ll <- as.numeric(logLik(fit))
  k <- as.numeric(attr(logLik(fit), "df"))
  n <- as.numeric(nobs(fit))
  aic <- -2 * ll + 2 * k
  aic + 2 * k * (k + 1) / (n - k - 1)
}

test_that("nobs() counts all rows; BIC uses positive weights (#1699, #1895)", {
  set.seed(1)
  d <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    w = c(rep(0, 5), rep(1, 15))
  )
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w,
    control = drm_1699_ctrl()
  )
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d[d$w > 0, ],
    control = drm_1699_ctrl()
  )
  glm_fit <- stats::glm(y ~ x, data = d, weights = d$w)

  expect_equal(nobs(fit_w), nrow(d))
  expect_equal(nobs(fit_d), sum(d$w > 0))
  expect_gt(nobs(fit_w), nobs(fit_d))
  expect_equal(nobs(glm_fit), sum(d$w > 0))
  expect_equal(attr(logLik(fit_w), "nobs"), nobs(fit_w))
  expect_equal(BIC(fit_w), BIC(fit_d))
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)))
  expect_equal(AIC(fit_w), AIC(fit_d))
  expect_equal(attr(logLik(fit_w), "df"), attr(logLik(fit_d), "df"))
  expect_equal(df.residual(fit_w), nobs(fit_w) - attr(logLik(fit_w), "df"))
  expect_equal(df.residual(fit_d), nobs(fit_d) - attr(logLik(fit_d), "df"))
  expect_equal(aicc(fit_w), drm_1699_aicc_from_nobs(fit_w))
  expect_equal(aicc(fit_d), drm_1699_aicc_from_nobs(fit_d))
  expect_false(isTRUE(all.equal(aicc(fit_w), aicc(fit_d))))
  expect_equal(length(fitted(fit_w)), nrow(d))
  expect_equal(length(residuals(fit_w)), nrow(d))
  expect_equal(weights(fit_w), d$w)
})

test_that("issue #1895 repro: row nobs with single zero weight", {
  dat <- data.frame(y = 1:10, x = 1:10)
  w <- rep(1, 10)
  w[5] <- 0
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    weights = w,
    control = drm_1699_ctrl()
  )
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat[-5, ],
    control = drm_1699_ctrl()
  )
  expect_equal(nobs(fit_w), 10)
  expect_equal(nobs(fit_d), 9)
  expect_equal(weights(fit_w)[5], 0)
  expect_equal(as.numeric(logLik(fit_w) - logLik(fit_d)), 0, tolerance = 1e-8)
  expect_equal(BIC(fit_w), BIC(fit_d))
})

test_that("a positive non-unit weight still counts as one row for nobs()", {
  set.seed(1)
  d <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    w = c(0, 0, 0.5, 2, rep(1, 16))
  )
  keep <- d$w > 0
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w,
    control = drm_1699_ctrl()
  )
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d[keep, ],
    weights = d$w[keep],
    control = drm_1699_ctrl()
  )

  expect_equal(sum(d$w), 18.5)
  expect_equal(nobs(fit_w), nrow(d))
  expect_equal(nobs(fit_d), sum(keep))
  expect_equal(drm_1699_effective_n(fit_w), nobs(fit_d))
  expect_equal(attr(logLik(fit_w), "nobs"), nobs(fit_w))
  expect_equal(BIC(fit_w), BIC(fit_d))
  expect_equal(drm_1699_bic_n(fit_w), sum(keep))
  expect_false(isTRUE(all.equal(drm_1699_bic_n(fit_w), sum(d$w[keep]))))
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)))
  expect_equal(AIC(fit_w), AIC(fit_d))
  expect_equal(length(fitted(fit_w)), nrow(d))
  expect_equal(length(residuals(fit_w)), nrow(d))
  expect_equal(weights(fit_w), d$w)
})

test_that("nobs() counts complete cases; BIC uses positive weights only", {
  set.seed(1)
  d <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    w = c(rep(0, 5), rep(1, 15))
  )
  d$y[18] <- NA_real_
  keep <- d$w > 0 & !is.na(d$y)
  used <- !is.na(d$y)
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w,
    control = drm_1699_ctrl()
  )
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d[keep, ],
    control = drm_1699_ctrl()
  )

  expect_equal(nobs(fit_w), sum(used))
  expect_equal(nobs(fit_d), sum(keep))
  expect_equal(drm_1699_effective_n(fit_w), nobs(fit_d))
  expect_equal(BIC(fit_w), BIC(fit_d))
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)))
  expect_equal(AIC(fit_w), AIC(fit_d))
  expect_equal(length(fitted(fit_w)), sum(used))
  expect_equal(length(residuals(fit_w)), sum(used))
  expect_equal(weights(fit_w), d$w[used])
})

test_that("included missing responses: nobs keeps zero-weight likelihood rows (#1699)", {
  set.seed(1)
  d <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    w = c(rep(0, 5), rep(1, 15))
  )
  d$y[18] <- NA_real_
  keep <- !is.na(d$y) & d$w > 0
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w,
    missing = miss_control(response = "include"),
    control = drm_1699_ctrl()
  )
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d[keep, ],
    control = drm_1699_ctrl()
  )

  # The masked response is not a likelihood row. Zero-weight observed rows are.
  expect_equal(nobs(fit_w), sum(!is.na(d$y)))
  expect_gt(nobs(fit_w), sum(keep))
  expect_equal(nobs(fit_d), sum(keep))
  expect_equal(attr(logLik(fit_w), "nobs"), nobs(fit_w))
  expect_equal(BIC(fit_w), BIC(fit_d))
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)))
  expect_equal(AIC(fit_w), AIC(fit_d))
  expect_equal(df.residual(fit_w), nobs(fit_w) - attr(logLik(fit_w), "df"))
  expect_equal(df.residual(fit_d), nobs(fit_d) - attr(logLik(fit_d), "df"))
  expect_equal(length(fitted(fit_w)), nrow(d))
  expect_equal(length(residuals(fit_w)), nrow(d))
  expect_equal(weights(fit_w), d$w)
})

test_that("REML: row nobs(); BIC uses positive-weight count (#1699)", {
  set.seed(1)
  d <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    w = c(rep(0, 5), rep(1, 15))
  )
  fit_w <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w,
    REML = TRUE,
    control = drm_1699_ctrl()
  )
  fit_d <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d[d$w > 0, ],
    REML = TRUE,
    control = drm_1699_ctrl()
  )

  expect_equal(fit_w$estimator, "REML")
  expect_equal(fit_d$estimator, "REML")
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)))
  expect_equal(attr(logLik(fit_w), "df"), attr(logLik(fit_d), "df"))
  expect_equal(attr(logLik(fit_w), "nobs"), nobs(fit_w))
  expect_equal(nobs(fit_w), nrow(d))
  expect_equal(nobs(fit_d), sum(d$w > 0))
  expect_equal(suppressWarnings(BIC(fit_w)), suppressWarnings(BIC(fit_d)))
  expect_equal(suppressWarnings(AIC(fit_w)), suppressWarnings(AIC(fit_d)))
  expect_equal(df.residual(fit_w), nobs(fit_w) - attr(logLik(fit_w), "df"))
  expect_equal(df.residual(fit_d), nobs(fit_d) - attr(logLik(fit_d), "df"))
  expect_equal(length(fitted(fit_w)), nrow(d))
  expect_equal(weights(fit_w), d$w)
})

test_that("bivariate: nobs() keeps zero-weight rows; BIC effective (#1699)", {
  set.seed(3)
  d <- data.frame(
    y1 = rnorm(24),
    y2 = rnorm(24),
    x = rnorm(24),
    w = c(rep(0, 6), rep(1, 18))
  )
  form <- bf(
    mu1 = y1 ~ x,
    mu2 = y2 ~ x,
    sigma1 = ~ 1,
    sigma2 = ~ 1,
    rho12 = ~ 1
  )
  fit_w <- drmTMB(
    form,
    family = biv_gaussian(),
    data = d,
    weights = d$w,
    control = drm_1699_ctrl()
  )
  fit_d <- drmTMB(
    form,
    family = biv_gaussian(),
    data = d[d$w > 0, ],
    control = drm_1699_ctrl()
  )

  expect_equal(nobs(fit_w), nrow(d))
  expect_equal(nobs(fit_d), sum(d$w > 0))
  expect_equal(attr(logLik(fit_w), "nobs"), nobs(fit_w))
  expect_equal(BIC(fit_w), BIC(fit_d))
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)))
  expect_equal(AIC(fit_w), AIC(fit_d))
  expect_equal(length(fitted(fit_w)), 2L * nrow(d))
  expect_equal(length(residuals(fit_w)), 2L * nrow(d))
  expect_equal(weights(fit_w), d$w)
})

test_that("Poisson: nobs() counts zero-weight rows; BIC matches drop (#1699)", {
  set.seed(2)
  d <- data.frame(
    y = rpois(30, lambda = 2),
    x = rnorm(30),
    w = c(rep(0, 4), rep(1, 26))
  )
  fit_w <- drmTMB(
    bf(y ~ x),
    family = poisson(),
    data = d,
    weights = d$w,
    control = drm_1699_ctrl()
  )
  fit_d <- drmTMB(
    bf(y ~ x),
    family = poisson(),
    data = d[d$w > 0, ],
    control = drm_1699_ctrl()
  )

  expect_equal(nobs(fit_w), nrow(d))
  expect_equal(nobs(fit_d), sum(d$w > 0))
  expect_equal(BIC(fit_w), BIC(fit_d))
  expect_equal(as.numeric(logLik(fit_w)), as.numeric(logLik(fit_d)))
  expect_equal(AIC(fit_w), AIC(fit_d))
  expect_equal(length(fitted(fit_w)), nrow(d))
  expect_equal(weights(fit_w), d$w)
})