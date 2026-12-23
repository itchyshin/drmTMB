# refs #1988. A likelihood weight of 0 keeps the row and contributes nothing
# to the fit. Pearson residuals and simulate() are NA on that row.
# Response residuals stay the ordinary residual. Positive weights are
# log-likelihood multipliers and are not folded into the Pearson denominator.
# stats::glm() is a different convention: its Pearson residual multiplies by
# sqrt(weights), so a zero weight is 0, and Gaussian simulate.glm() divides
# the variance by the weight, so a zero weight is non-finite.

test_that("zero-weight helper masks vectors, matrices, and data frames", {
  object <- list(model = list(weights = c(0, 1, 2)))
  expect_equal(
    drmTMB:::drm_mask_zero_weight_values(object, c(3, 4, 5)),
    c(NA_real_, 4, 5)
  )
  expect_identical(
    drmTMB:::drm_mask_zero_weight_values(
      list(model = list(weights = c(1, 1))),
      c(3, 4)
    ),
    c(3, 4)
  )
  expect_identical(
    drmTMB:::drm_mask_zero_weight_values(
      list(model = list(weights = NULL)),
      c(3, 4)
    ),
    c(3, 4)
  )

  mat <- cbind(y1 = c(1, 2, 3), y2 = c(4, 5, 6))
  masked <- drmTMB:::drm_mask_zero_weight_values(object, mat)
  expect_true(all(is.na(masked[1, ])))
  expect_equal(masked[2:3, ], mat[2:3, ])

  sims <- data.frame(sim_1 = c(1, 2, 3), sim_2 = c(4, 5, 6))
  masked_sims <- drmTMB:::drm_mask_zero_weight_values(object, sims)
  expect_true(all(is.na(masked_sims[1, ])))
  expect_equal(masked_sims[2:3, ], sims[2:3, ])
  expect_named(masked_sims, c("sim_1", "sim_2"))

  expect_error(
    drmTMB:::drm_mask_zero_weight_values(object, c(3, 4)),
    "length mismatch"
  )
})

test_that("Pearson residuals and simulate() are NA on zero-weight Gaussian rows (#1988)", {
  set.seed(112921)
  d <- data.frame(y = rnorm(20), x = rnorm(20), w = c(rep(0, 5), rep(1, 15)))
  zero <- d$w == 0
  ctrl <- drm_control(se = FALSE)

  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d,
    weights = d$w,
    control = ctrl
  )
  fit_drop <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = d[!zero, , drop = FALSE],
    control = ctrl
  )

  expect_equal(nobs(fit), nrow(d))
  expect_equal(length(fitted(fit)), nrow(d))
  expect_true(all(is.finite(fitted(fit))))
  expect_equal(
    as.numeric(logLik(fit)),
    as.numeric(logLik(fit_drop)),
    tolerance = 1e-6
  )

  pearson <- residuals(fit, type = "pearson")
  expect_length(pearson, nrow(d))
  expect_true(all(is.na(pearson[zero])))
  expect_true(all(is.finite(pearson[!zero])))
  expect_equal(
    pearson[!zero],
    residuals(fit_drop, type = "pearson"),
    tolerance = 1e-6
  )
  expect_equal(
    pearson[!zero],
    ((d$y - fitted(fit)) / as.numeric(sigma(fit)))[!zero],
    tolerance = 1e-8
  )

  response <- residuals(fit, type = "response")
  expect_true(all(is.finite(response)))
  expect_equal(response, d$y - fitted(fit), tolerance = 1e-8)

  set.seed(112922)
  sims <- simulate(fit, nsim = 2)
  expect_equal(nrow(sims), nrow(d))
  expect_true(all(is.na(as.matrix(sims)[zero, ])))
  expect_true(all(is.finite(as.matrix(sims)[!zero, ])))
})

test_that("positive likelihood weights keep finite Pearson residuals and draws (#1988)", {
  set.seed(112923)
  d <- data.frame(y = rnorm(16), x = rnorm(16))
  w <- rep(c(1, 2, 3, 4), length.out = nrow(d))
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = d,
    weights = w,
    control = drm_control(se = FALSE)
  )

  pearson <- residuals(fit, type = "pearson")
  expect_true(all(is.finite(pearson)))
  expect_equal(
    pearson,
    (d$y - fitted(fit)) / as.numeric(sigma(fit)),
    tolerance = 1e-8
  )
  expect_true(all(is.finite(residuals(fit, type = "response"))))
  sims <- simulate(fit, nsim = 2, seed = 1)
  expect_true(all(is.finite(as.matrix(sims))))
})

test_that("Poisson zero-weight rows are NA in Pearson residuals and simulate() (#1988)", {
  set.seed(112924)
  d <- data.frame(
    y = rpois(18, lambda = 3),
    x = rnorm(18),
    w = c(0, 0, rep(1, 16))
  )
  zero <- d$w == 0
  fit <- drmTMB(
    bf(y ~ x),
    family = poisson(),
    data = d,
    weights = d$w,
    control = drm_control(se = FALSE)
  )

  mu <- predict(fit, dpar = "mu")
  pearson <- residuals(fit, type = "pearson")
  expect_true(all(is.na(pearson[zero])))
  expect_true(all(is.finite(pearson[!zero])))
  expect_equal(
    pearson[!zero],
    ((d$y - mu) / sqrt(mu))[!zero],
    tolerance = 1e-8
  )
  expect_true(all(is.finite(residuals(fit, type = "response"))))
  expect_equal(nobs(fit), nrow(d))

  sims <- simulate(fit, nsim = 1, seed = 2)
  expect_true(all(is.na(sims[[1]][zero])))
  expect_true(all(is.finite(sims[[1]][!zero])))
})

test_that("bivariate Gaussian zero-weight rows are NA in both responses (#1988)", {
  set.seed(112925)
  d <- data.frame(
    y1 = rnorm(24),
    y2 = rnorm(24),
    x = rnorm(24),
    w = c(0, 0, 0, rep(1, 21))
  )
  zero <- d$w == 0
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x,
      mu2 = y2 ~ x,
      sigma1 = ~ 1,
      sigma2 = ~ 1,
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = d,
    weights = d$w,
    control = drm_control(se = FALSE)
  )

  pearson <- residuals(fit, type = "pearson")
  expect_true(is.matrix(pearson))
  expect_equal(nrow(pearson), nrow(d))
  expect_true(all(is.na(pearson[zero, ])))
  expect_true(all(is.finite(pearson[!zero, ])))

  response <- residuals(fit, type = "response")
  expect_true(all(is.finite(response)))

  sims <- simulate(fit, nsim = 1, seed = 1)
  expect_equal(nrow(sims), nrow(d))
  expect_true(all(is.na(as.matrix(sims)[zero, ])))
  expect_true(all(is.finite(as.matrix(sims)[!zero, , drop = FALSE])))
})

test_that("a masked missing response and a zero weight are both NA (#1988)", {
  x <- seq(-1.4, 1.6, length.out = 24)
  d <- data.frame(
    y = 0.35 + 0.75 * x + 0.12 * cos(seq_along(x)),
    x = x,
    w = rep(1, length(x))
  )
  d$y[c(4, 11)] <- NA_real_
  d$w[1] <- 0
  d$w[4] <- 0
  zero <- d$w == 0
  observed <- !is.na(d$y)

  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = d,
    weights = d$w,
    missing = miss_control(response = "include"),
    control = drm_control(se = FALSE)
  )

  pearson <- residuals(fit, type = "pearson")
  expect_true(all(is.na(pearson[zero | !observed])))
  expect_true(all(is.finite(pearson[observed & !zero])))

  response <- residuals(fit, type = "response")
  expect_true(all(is.na(response[!observed])))
  expect_true(all(is.finite(response[observed])))

  sims <- simulate(fit, nsim = 1, seed = 3)
  expect_true(all(is.na(sims[[1]][zero | !observed])))
  expect_true(all(is.finite(sims[[1]][observed & !zero])))
})

test_that("quantile residuals are NA on zero-weight rows (#1988)", {
  set.seed(112926)
  d <- data.frame(
    y1 = rnorm(20),
    y2 = rnorm(20),
    n = rpois(20, 3),
    x = rnorm(20),
    w = c(0, 0, rep(1, 18))
  )
  zero <- d$w == 0
  ctrl <- drm_control(se = FALSE)

  gauss <- drmTMB(bf(y1 ~ x, sigma ~ 1), data = d, weights = d$w, control = ctrl)
  q <- residuals(gauss, type = "quantile")
  expect_identical(is.na(q), zero)
  expect_equal(q, residuals(gauss, type = "pearson"), tolerance = 1e-8)

  pois <- drmTMB(
    bf(n ~ x),
    family = poisson(), data = d, weights = d$w, control = ctrl
  )
  draws <- residuals(pois, type = "quantile", nsim = 2, seed = 1)
  expect_identical(is.na(draws[, 1]), zero)
  expect_identical(is.na(draws[, 2]), zero)

  biv <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1),
    family = biv_gaussian(), data = d, weights = d$w, control = ctrl
  )
  expect_identical(is.na(residuals(biv, type = "quantile", response = 2)), zero)

  # The Q-Q data leave these rows out without reporting them as misfit.
  expect_no_warning(qq <- drmTMB:::drm_quantile_residual_qq_data(gauss))
  expect_equal(nrow(qq), sum(!zero))
})

test_that("bootstrap refits keep the zero-weight rows (#1988)", {
  set.seed(112927)
  d <- data.frame(id = factor(rep(1:10, each = 4)), x = rnorm(40))
  d$y <- 0.5 * d$x + rnorm(10)[d$id] + rnorm(40, sd = 0.5)
  # One zero weight inside a group, and one group with only zero weights.
  d$w <- 1
  d$w[1] <- 0
  d$w[d$id == "10"] <- 0
  fit <- drmTMB(
    bf(y ~ x + (1 | id), sigma ~ 1),
    data = d,
    weights = d$w,
    control = drm_control(se = FALSE)
  )
  expect_identical(is.na(simulate(fit, seed = 1)[[1]]), d$w == 0)

  refit_rows <- NULL
  refit_one <- drmTMB:::bootstrap_refit_one
  testthat::local_mocked_bindings(
    bootstrap_refit_one = function(object, simulations, index, ...) {
      refit_rows <<- c(refit_rows, sum(!is.na(simulations[[index]])))
      refit_one(object, simulations, index, ...)
    },
    .package = "drmTMB"
  )
  ci <- suppressWarnings(confint(
    fit,
    parm = c("fixef:mu:x", "sd:mu:(1 | id)"),
    method = "bootstrap",
    R = 20,
    seed = 2
  ))
  expect_identical(refit_rows, rep(nrow(d), 20L))
  expect_true(all(is.finite(c(ci$lower, ci$upper))))

  shard <- drmTMB:::drm_bootstrap_replicate_simulation(fit, 1L, 3L, NA)
  expect_false(anyNA(shard))
})
