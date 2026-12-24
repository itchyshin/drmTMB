test_that("weights = NULL counts as no weights for the Julia bridge (#1450)", {
  expect_true(drm_julia_weights_absent(TRUE, NULL, data.frame(), globalenv()))
  expect_true(drm_julia_weights_absent(FALSE, quote(NULL), data.frame(x = 1), globalenv()))
  w <- NULL
  expect_true(drm_julia_weights_absent(FALSE, quote(w), data.frame(x = 1), environment()))
  expect_false(drm_julia_weights_absent(FALSE, quote(wt), data.frame(wt = 2), globalenv()))
  expect_false(drm_julia_weights_absent(FALSE, quote(nonexistent_col), data.frame(x = 1), globalenv()))
})

test_that("drmTMB(engine = 'julia') hands the bridge weights_missing = TRUE for no weights", {
  dat <- data.frame(y = c(0.1, 0.4, 0.2, 0.9, 0.5), x = c(-1, 0, 1, 2, 3), wt = 1:5)
  seen <- NULL
  testthat::local_mocked_bindings(
    drmTMB_julia_bridge = function(..., weights_missing) {
      seen <<- weights_missing
      structure(list(), class = "mock_bridge_fit")
    }
  )
  fit_args <- function(..., shadow = NULL) {
    null_weights <- shadow
    seen <<- NA
    drmTMB(bf(y ~ x), data = dat, engine = "julia", ...)
    seen
  }
  null_weights <- NULL
  # No weights: missing, explicit NULL, a variable that is NULL.
  expect_true(fit_args())
  expect_true(fit_args(weights = NULL))
  expect_true(fit_args(weights = null_weights))
  expect_true(fit_args(weights = null_weights, shadow = dat$wt))
  fit_from_formal <- function(w) fit_args(weights = w)
  expect_true(fit_from_formal(null_weights))
  # Weights: a column, a vector (including all ones), an unevaluable name.
  expect_false(fit_args(weights = wt))
  expect_false(fit_args(weights = rep(2, 5)))
  expect_false(fit_args(weights = rep(1, 5)))
  expect_false(fit_args(weights = nonexistent_weights_object))
  wt <- NULL
  expect_false(fit_args(weights = wt))
})

test_that("weights = NULL with an SD prior reaches the bridge as no weights (#1450)", {
  dat <- data.frame(
    y = c(0.1, 0.4, 0.2, 0.9, 0.5, 0.7),
    site = factor(rep(1:2, each = 3)),
    unit = 1
  )
  priors <- drm_priors(drm_prior_sd_gamma(group = "site", shape = 2, rate = 3))
  testthat::local_mocked_bindings(
    drmTMB_julia_bridge = function(..., weights_missing, weights = NULL) {
      list(weights_missing = weights_missing, weights = weights)
    }
  )
  fit <- function(...) {
    drmTMB(
      bf(y ~ 1 + (1 | site)), data = dat, engine = "julia", priors = priors, ...
    )
  }
  none <- list(weights_missing = TRUE, weights = NULL)
  null_weights <- NULL
  expect_identical(fit(), none)
  expect_identical(fit(weights = NULL), none)
  expect_identical(fit(weights = null_weights), none)
  # Unit weights still travel to the bridge; other weights are still refused.
  expect_identical(
    fit(weights = unit),
    list(weights_missing = FALSE, weights = dat$unit)
  )
  expect_error(fit(weights = rep(2, 6)), "unit weights")
})

test_that("non-NULL weights are still refused by the bridge gate before Julia starts", {
  dat <- data.frame(y = c(0.1, 0.4, 0.2, 0.9, 0.5), x = c(-1, 0, 1, 2, 3), wt = 1:5)
  for (w in list(quote(wt), quote(rep(1, 5)), quote(rep(2, 5)))) {
    expect_error(
      eval(bquote(drmTMB(bf(y ~ x), data = dat, engine = "julia", weights = .(w)))),
      "does not support.*weights"
    )
  }
})

test_that("a forwarding wrapper cannot hide a non-NULL Julia weight argument", {
  dat <- data.frame(y = c(0.1, 0.4, 0.2, 0.9, 0.5), x = c(-1, 0, 1, 2, 3))
  fit_forwarded <- function(...) {
    w <- NULL
    drmTMB(bf(y ~ x), data = dat, engine = "julia", ...)
  }
  w <- c(1, 4, 2, 2, 5)
  expect_error(fit_forwarded(weights = w), "does not support.*weights")
})

test_that("weights = NULL fits the same as no weights on the live Julia engine (#1450)", {
  drm_skip_live_julia()
  set.seed(1450)
  dat <- data.frame(x = rnorm(60))
  dat$y <- 0.5 + 0.3 * dat$x + rnorm(60)
  fit_default <- drmTMB(bf(y ~ x), data = dat, engine = "julia")
  fit_null <- drmTMB(bf(y ~ x), data = dat, engine = "julia", weights = NULL)
  expect_equal(as.numeric(logLik(fit_null)), as.numeric(logLik(fit_default)))
  expect_equal(coef(fit_null), coef(fit_default))

  fit_forwarded <- function(...) {
    w <- rep(2, nrow(dat))
    drmTMB(bf(y ~ x), data = dat, engine = "julia", ...)
  }
  w <- NULL
  fit_forwarded_null <- fit_forwarded(weights = w)
  expect_equal(as.numeric(logLik(fit_forwarded_null)), as.numeric(logLik(fit_default)))
  expect_equal(coef(fit_forwarded_null), coef(fit_default))
})

test_that("forwarded weights keep the caller's scope with an SD prior", {
  dat <- data.frame(
    y = c(0.1, 0.4, 0.2, 0.9, 0.5, 0.7),
    site = factor(rep(1:2, each = 3))
  )
  priors <- drm_priors(drm_prior_sd_gamma(group = "site", shape = 2, rate = 3))
  testthat::local_mocked_bindings(
    drmTMB_julia_bridge = function(..., weights_missing, weights = NULL) {
      list(weights_missing = weights_missing, weights = weights)
    }
  )
  fit_forwarded <- function(...) {
    w <- NULL
    drmTMB(
      bf(y ~ 1 + (1 | site)), data = dat, engine = "julia", priors = priors, ...
    )
  }
  w <- rep(1, 6)
  expect_identical(
    fit_forwarded(weights = w),
    list(weights_missing = FALSE, weights = w)
  )
})

test_that("the native engine reads forwarded weights in the caller's scope", {
  set.seed(1792)
  dat <- data.frame(x = rnorm(30))
  dat$y <- 0.5 + 0.3 * dat$x + rnorm(30)
  w <- seq(0.2, 3, length.out = 30)
  direct <- drmTMB(bf(y ~ x), data = dat, weights = w)
  fit_forwarded <- function(...) {
    w <- NULL
    drmTMB(bf(y ~ x), data = dat, ...)
  }
  expect_equal(coef(fit_forwarded(weights = w)), coef(direct))
  expect_false(isTRUE(all.equal(
    coef(direct), coef(drmTMB(bf(y ~ x), data = dat))
  )))
})
