# Regression tests for itchyshin/drmTMB#2279:
# When response = "drop" (the default), a fixed-effect factor level carried
# only by rows with missing responses must be dropped from the factor catalogue
# before building the design matrix, just like an absent level.

test_that("fixed factor level carried only by missing responses is dropped on TMB (#2279)", {
  g <- factor(rep(c("b", "a", "c"), each = 6),
              levels = c("c", "b", "a", "unused"))
  x <- rep(c(-1, 0, 1, -1, 0, 1), 3)
  e <- rep(c(-.2, -.1, -.3, .2, .1, .3), 3)
  d <- data.frame(y = 1 + .3 * x + 1.7 * (g == "a") + e, x, g)
  d$y[d$g == "c"] <- NA_real_
  form <- bf(y ~ x + g)

  msgs <- character()
  fit <- withCallingHandlers(
    drmTMB(form, data = d),
    drmTMB_dropped_factor_levels = function(m) {
      msgs <<- c(msgs, conditionMessage(m))
      invokeRestart("muffleMessage")
    }
  )
  expect_identical(nobs(fit), 12L)
  expect_identical(convergence_status(fit), "converged")
  expect_identical(levels(fit$model$model_frame$mu$g), c("b", "a"))
  expect_identical(colnames(fit$model$X$mu), c("(Intercept)", "x", "ga"))
  expect_true(any(grepl("c", msgs, fixed = TRUE)))
  expect_error(
    predict(fit, newdata = data.frame(x = 0.4, g = "c"), type = "response"),
    "level|factor|c"
  )

  measured <- droplevels(d[!is.na(d$y), ])
  fit_meas <- drmTMB(form, data = measured)
  nd <- data.frame(x = c(0.4, -0.2), g = c("a", "b"))
  expect_equal(
    predict(fit, newdata = nd, type = "response"),
    predict(fit_meas, newdata = nd, type = "response"),
    tolerance = 1e-10
  )
  expect_equal(as.numeric(logLik(fit)), as.numeric(logLik(fit_meas)), tolerance = 1e-10)
})

test_that("explicit predictor = 'fail' still catches missing predictors with missing-response factor levels (#2279)", {
  g <- factor(rep(c("b", "a", "c"), each = 6), levels = c("c", "b", "a"))
  x <- rep(c(-1, 0, 1, -1, 0, 1), 3)
  d <- data.frame(y = 1 + 0.3 * x + 1.7 * (g == "a"), x, g)
  d$y[d$g == "c"] <- NA_real_

  # No missing predictor: fits cleanly after dropping level "c".
  fit <- suppressMessages(drmTMB(
    bf(y ~ x + g),
    data = d,
    missing = miss_control(response = "drop", predictor = "fail")
  ))
  expect_identical(levels(fit$model$model_frame$mu$g), c("b", "a"))

  # Actual missing predictor must still fail.
  d_bad <- d
  d_bad$x[1L] <- NA_real_
  expect_error(
    suppressMessages(drmTMB(
      bf(y ~ x + g),
      data = d_bad,
      missing = miss_control(response = "drop", predictor = "fail")
    )),
    "missing|NA"
  )
})
