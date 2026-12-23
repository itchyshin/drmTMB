# #1459: a row weight multiplies the Gaussian mi() imputation prior as well
# as the response term, so weight k on a row with observed x is the same as
# k repeated rows. A weight other than 1 on a row with missing x is refused.

test_that("unit weights are detected as unit, non-unit weights are not", {
  expect_true(drmTMB:::drm_weights_are_unit(NULL))
  expect_true(drmTMB:::drm_weights_are_unit(rep(1, 5)))
  expect_false(drmTMB:::drm_weights_are_unit(rep(2, 5)))
  expect_false(drmTMB:::drm_weights_are_unit(c(1, 1, 2)))
  expect_false(drmTMB:::drm_weights_are_unit(c(1, NA, 1)))
})

test_that("a non-unit weight on a missing Gaussian mi() row is refused by the helper", {
  f <- drmTMB:::drm_abort_mi_gaussian_weight_missing
  mp <- list(
    enabled = TRUE, family = "gaussian", variable = "x",
    observed = c(TRUE, FALSE, TRUE, FALSE)
  )
  expect_false(f(NULL, mp))
  expect_false(f(rep(1, 4), mp))
  expect_false(f(c(2, 1, 0, 1), mp))
  expect_false(f(rep(2, 3), mp))
  expect_error(f(c(1, 2, 1, 1), mp), class = "drmTMB_mi_gaussian_weight_missing")
  expect_error(f(rep(2, 4), mp), class = "drmTMB_mi_gaussian_weight_missing")
  expect_error(
    f(c(1, 1, 1, 0.5), mp[names(mp) != "family"]),
    class = "drmTMB_mi_gaussian_weight_missing"
  )
  expect_false(f(rep(2, 4), utils::modifyList(mp, list(family = "beta"))))
  expect_false(f(rep(2, 4), utils::modifyList(mp, list(enabled = FALSE))))
  expect_false(f(rep(2, 4), NULL))
})

test_that("weight 0 or NA on a missing mi() covariate is a named error", {
  observed <- c(TRUE, FALSE, TRUE, FALSE)
  expect_false(drmTMB:::drm_abort_mi_zero_weight_missing(NULL, observed, "x"))
  expect_false(drmTMB:::drm_abort_mi_zero_weight_missing(rep(1, 4), observed, "x"))
  expect_false(drmTMB:::drm_abort_mi_zero_weight_missing(c(2, 1, 1, 1), observed, "x"))
  expect_error(
    drmTMB:::drm_abort_mi_zero_weight_missing(c(1, 0, 1, 1), observed, "x"),
    class = "drmTMB_mi_zero_weight_missing"
  )
  expect_error(
    drmTMB:::drm_abort_mi_zero_weight_missing(c(1, NA, 1, 1), observed, "x"),
    class = "drmTMB_mi_zero_weight_missing"
  )
  expect_error(
    drmTMB:::drm_abort_mi_zero_weight_missing(c(1, 1, 1, 0), observed, "x"),
    class = "drmTMB_mi_zero_weight_missing"
  )
  dat <- data.frame(x = c(0.1, NA_real_, 0.3), y = 1:3)
  impute <- list(x = x ~ 1)
  expect_false(drmTMB:::drm_abort_mi_zero_weight_missing_in_data(dat, NULL, impute))
  expect_false(drmTMB:::drm_abort_mi_zero_weight_missing_in_data(dat, rep(1, 3), impute))
  expect_error(
    drmTMB:::drm_abort_mi_zero_weight_missing_in_data(dat, c(1, 0, 1), impute),
    class = "drmTMB_mi_zero_weight_missing"
  )
  expect_error(
    drmTMB:::drm_abort_mi_zero_weight_missing_in_data(dat, c(1, NA, 1), impute),
    class = "drmTMB_mi_zero_weight_missing"
  )
})

test_that("predict/simulate refuse an explicit weights argument on an mi() fit", {
  object <- list(missing_data = list(predictors = list(x = list(variable = "x"))))
  expect_false(drmTMB:::drm_abort_mi_weights_predict(object, list()))
  expect_false(drmTMB:::drm_abort_mi_weights_predict(
    list(missing_data = list(predictors = list())),
    list(weights = 1)
  ))
  expect_false(drmTMB:::drm_abort_mi_weights_predict(object, list(weights = 1)))
  expect_false(drmTMB:::drm_abort_mi_weights_predict(object, list(weights = rep(1, 3))))
  expect_error(
    drmTMB:::drm_abort_mi_weights_predict(object, list(weights = rep(2, 3))),
    class = "drmTMB_mi_weights_predict_unsupported"
  )
})

mi_weights_1459_data <- function() {
  n <- 48
  z <- seq(-1.5, 1.5, length.out = n)
  x <- 0.25 + 0.8 * z + 0.08 * sin(seq_len(n))
  y <- 0.7 + 1.4 * x - 0.35 * z + 0.12 * cos(seq_len(n) / 3)
  dat <- data.frame(y = y, z = z, x = x)
  dat$x[c(6, 18, 30)] <- NA_real_
  dat
}

mi_weight_warnings <- function(expr) {
  warns <- list()
  value <- withCallingHandlers(
    eval.parent(substitute(expr)),
    warning = function(w) {
      warns <<- c(warns, list(w))
      invokeRestart("muffleWarning")
    }
  )
  list(value = value, warnings = warns)
}

fit_mi_weights_1459 <- function(dat, weights = NULL) {
  drmTMB(
    bf(y ~ z + mi(x), sigma ~ 1),
    data = dat,
    impute = list(x = x ~ z),
    missing = miss_control(predictor = "model"),
    control = drm_control(se = FALSE),
    weights = weights
  )
}

test_that("weights = 1 with mi() matches the unweighted fit exactly (#1459)", {
  dat <- mi_weights_1459_data()
  cap0 <- mi_weight_warnings(fit_mi_weights_1459(dat))
  cap1 <- mi_weight_warnings(
    fit_mi_weights_1459(dat, weights = rep(1, nrow(dat)))
  )
  fit0 <- cap0$value
  fit1 <- cap1$value
  expect_length(cap0$warnings, 0L)
  expect_length(cap1$warnings, 0L)
  expect_equal(unname(unlist(coef(fit0))), unname(unlist(coef(fit1))), tolerance = 1e-10)
  expect_equal(as.numeric(logLik(fit0)), as.numeric(logLik(fit1)), tolerance = 1e-10)
  expect_equal(
    as.numeric(fit0$obj$fn(fit0$opt$par)),
    as.numeric(fit1$obj$fn(fit1$opt$par)),
    tolerance = 1e-10
  )
})

test_that("a weight on an observed-x row equals repeated rows in a Gaussian mi() fit (#1459)", {
  dat <- mi_weights_1459_data()
  rows <- c(2L, 11L, 25L, 40L)
  w <- rep(1, nrow(dat))
  w[rows] <- c(2, 4, 4, 3)
  cap_w <- mi_weight_warnings(fit_mi_weights_1459(dat, weights = w))
  expect_length(cap_w$warnings, 0L)
  fit_w <- cap_w$value
  dat_dup <- rbind(dat, dat[rep(rows, c(1, 3, 3, 2)), , drop = FALSE])
  fit_dup <- fit_mi_weights_1459(dat_dup)
  expect_equal(fit_w$opt$convergence, 0L)
  expect_equal(fit_dup$opt$convergence, 0L)
  # Same objective at any parameter value, not only at the optimum.
  for (p in list(fit_w$opt$par, fit_w$opt$par + 0.05)) {
    expect_equal(
      as.numeric(fit_dup$obj$fn(p)),
      as.numeric(fit_w$obj$fn(p)),
      tolerance = 1e-9
    )
  }
  expect_equal(
    unname(unlist(coef(fit_w))),
    unname(unlist(coef(fit_dup))),
    tolerance = 1e-5
  )
  expect_equal(
    as.numeric(logLik(fit_w)),
    as.numeric(logLik(fit_dup)),
    tolerance = 1e-7
  )
})

test_that("a weight on an observed row equals repeated rows with two Gaussian mi() terms (#1459)", {
  dat <- mi_weights_1459_data()
  n <- nrow(dat)
  dat$w2 <- -0.2 + 0.5 * dat$z + 0.1 * cos(seq_len(n) / 2)
  dat$y <- dat$y + 0.6 * dat$w2 + 0.05 * sin(seq_len(n) / 5)
  dat$w2[c(9, 21, 33)] <- NA_real_
  fit_fn <- function(data, weights = NULL) {
    drmTMB(
      bf(y ~ z + mi(x) + mi(w2), sigma ~ 1),
      data = data,
      impute = list(x = x ~ z, w2 = w2 ~ z),
      missing = miss_control(predictor = "model"),
      control = drm_control(se = FALSE),
      weights = weights
    )
  }
  rows <- c(2L, 25L, 40L)
  w <- rep(1, n)
  w[rows] <- c(3, 2, 2)
  fit_w <- fit_fn(dat, weights = w)
  fit_dup <- fit_fn(rbind(dat, dat[rep(rows, c(2, 1, 1)), , drop = FALSE]))
  p <- fit_w$opt$par
  expect_equal(
    as.numeric(fit_dup$obj$fn(p)),
    as.numeric(fit_w$obj$fn(p)),
    tolerance = 1e-9
  )
  # Row 9 has observed x and missing w2: a weight there is refused.
  w_bad <- rep(1, n)
  w_bad[[9L]] <- 2
  expect_error(
    fit_fn(dat, weights = w_bad),
    class = "drmTMB_mi_gaussian_weight_missing"
  )
})

test_that("a weight on an observed-x row equals repeated rows for nbinom2 x Gaussian mi() (#1459)", {
  n <- 90
  z <- seq(-1.6, 1.7, length.out = n)
  x <- 0.2 + 0.7 * z + 0.15 * cos(seq_len(n) / 3)
  mu <- exp(0.3 + 0.4 * z + 0.55 * x)
  y <- pmax(0, round(mu + sqrt(mu) * cos(seq_len(n) / 4)))
  dat <- data.frame(y = y, z = z, x = x)
  dat$x[c(8, 19, 31, 46, 57, 70, 83)] <- NA_real_
  fit_fn <- function(data, weights = NULL) {
    drmTMB(
      bf(y ~ z + mi(x), sigma ~ 1),
      data = data,
      family = nbinom2(),
      impute = list(x = impute_model(x ~ z, family = gaussian())),
      missing = miss_control(predictor = "model"),
      control = drm_control(se = FALSE),
      weights = weights
    )
  }
  rows <- c(3L, 40L, 77L)
  w <- rep(1, n)
  w[rows] <- c(4, 2, 3)
  fit_w <- fit_fn(dat, weights = w)
  fit_dup <- fit_fn(rbind(dat, dat[rep(rows, c(3, 1, 2)), , drop = FALSE]))
  p <- fit_w$opt$par
  expect_equal(
    as.numeric(fit_dup$obj$fn(p)),
    as.numeric(fit_w$obj$fn(p)),
    tolerance = 1e-8
  )
  w_bad <- rep(1, n)
  w_bad[[8L]] <- 2
  expect_error(
    fit_fn(dat, weights = w_bad),
    class = "drmTMB_mi_gaussian_weight_missing"
  )
})

test_that("a weight other than 1 on a missing-x Gaussian mi() row is a named error at fit time (#1459)", {
  dat <- mi_weights_1459_data()
  w <- rep(1, nrow(dat))
  w[[6L]] <- 2
  expect_error(
    fit_mi_weights_1459(dat, weights = w),
    class = "drmTMB_mi_gaussian_weight_missing"
  )
  expect_error(
    fit_mi_weights_1459(dat, weights = rep(2, nrow(dat))),
    class = "drmTMB_mi_gaussian_weight_missing"
  )
})

test_that("weight 0 or NA on a missing mi() covariate is a named error at fit time", {
  dat <- mi_weights_1459_data()
  w0 <- rep(1, nrow(dat))
  w0[6] <- 0
  expect_error(
    fit_mi_weights_1459(dat, weights = w0),
    class = "drmTMB_mi_zero_weight_missing"
  )
  w_na <- rep(1, nrow(dat))
  w_na[6] <- NA_real_
  expect_error(
    fit_mi_weights_1459(dat, weights = w_na),
    class = "drmTMB_mi_zero_weight_missing"
  )
})

test_that("weight 0 keeps a -Inf Gaussian density off the tape (#1459)", {
  dat <- mi_weights_1459_data()
  w <- rep(1, nrow(dat))
  w[[4L]] <- 0
  fit0 <- fit_mi_weights_1459(dat, weights = w)
  # A weight-0 row with observed x leaves the imputation model too: the
  # objective is the one for the data without that row.
  fit_drop <- fit_mi_weights_1459(dat[-4L, , drop = FALSE])
  expect_equal(
    as.numeric(fit_drop$obj$fn(fit0$opt$par)),
    as.numeric(fit0$obj$fn(fit0$opt$par)),
    tolerance = 1e-9
  )
  # y = 1e200 on a weight-0 row poisons starting values if we refit from
  # scratch. Rebuild the TMB object at the sane MLE so the pin matches
  # the Code Reviewer check (main: fn = NaN, gr = -Inf).
  data_big <- fit0$obj$env$data
  data_big$y[[4L]] <- 1e200
  obj_big <- TMB::MakeADFun(
    data = data_big,
    parameters = fit0$obj$env$parList(),
    map = fit0$obj$env$map,
    random = fit0$obj$env$random,
    DLL = "drmTMB",
    silent = TRUE
  )
  p <- fit0$opt$par
  fn <- as.numeric(obj_big$fn(p))
  gr <- as.numeric(obj_big$gr(p))
  expect_true(is.finite(fn))
  expect_true(length(gr) > 0L)
  expect_true(all(is.finite(gr)))
})

test_that("Gamma mi() plus non-unit weights is not refused by the Gaussian missing-row check", {
  skip_on_cran()
  n <- 48
  z <- seq(-1.5, 1.5, length.out = n)
  x <- exp(0.4 + 0.25 * z)
  y <- 0.35 + 0.4 * x - 0.15 * z
  dat <- data.frame(y = y, z = z, x = x)
  dat$x[c(8, 20, 32)] <- NA_real_
  w <- rep(2, n)
  cap <- mi_weight_warnings(drmTMB(
    bf(y ~ z + mi(x), sigma ~ 1),
    data = dat,
    impute = list(x = impute_model(x ~ z, family = Gamma(link = "log"))),
    missing = miss_control(predictor = "model"),
    control = drm_control(se = FALSE),
    weights = w
  ))
  expect_true(is.finite(as.numeric(cap$value$obj$fn(cap$value$opt$par))))
})

test_that("Beta mi() plus non-unit weights is not refused by the Gaussian missing-row check", {
  skip_on_cran()
  n <- 48
  z <- seq(-1.5, 1.5, length.out = n)
  cover <- stats::plogis(-0.25 + 0.9 * z + 0.08 * sin(seq_len(n)))
  y <- 0.35 + 1.2 * cover - 0.25 * z + 0.04 * cos(seq_len(n) / 4)
  dat <- data.frame(y = y, z = z, cover = cover)
  dat$cover[c(8, 20, 32)] <- NA_real_
  w <- rep(2, n)
  cap <- mi_weight_warnings(drmTMB(
    bf(y ~ z + mi(cover), sigma ~ 1),
    data = dat,
    impute = list(cover = impute_model(cover ~ z, family = beta_family())),
    missing = miss_control(predictor = "model"),
    control = drm_control(se = FALSE),
    weights = w
  ))
  expect_true(is.finite(as.numeric(cap$value$obj$fn(cap$value$opt$par))))
})

test_that("predict and simulate honour a weighted mi() fit via fitted coefficients", {
  dat <- mi_weights_1459_data()
  w <- rep(1, nrow(dat))
  w[[2L]] <- 2
  fit <- fit_mi_weights_1459(dat, weights = w)
  pred <- predict(fit, dpar = "mu")
  expect_true(all(is.finite(pred)))
  expect_equal(length(pred), nrow(dat))
  sims <- simulate(fit, nsim = 1, seed = 1, re.form = NA)
  expect_true(all(is.finite(as.matrix(sims))))
  pred1 <- predict(fit, dpar = "mu", weights = 1)
  expect_equal(as.numeric(pred1), as.numeric(pred), tolerance = 1e-12)
  expect_error(
    predict(fit, dpar = "mu", weights = w),
    class = "drmTMB_mi_weights_predict_unsupported"
  )
  expect_error(
    simulate(fit, nsim = 1, weights = w),
    class = "drmTMB_mi_weights_predict_unsupported"
  )
})
