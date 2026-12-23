# refs #1737: Wald SEs must follow affine reparameterisation of numeric predictors
# when condition_mu_fe is enabled.

ctrl_affine <- drm_control(condition_mu_fe = TRUE)

test_that("default fit path matches condition_mu_fe = FALSE", {
  n <- 80L
  set.seed(1737L)
  x <- rnorm(n)
  d <- data.frame(
    x = x,
    y = rnorm(n, 0.5 + 0.3 * x, 0.4)
  )
  fit_default <- suppressWarnings(
    drmTMB(bf(y ~ x), family = gaussian(), data = d)
  )
  fit_off <- suppressWarnings(
    drmTMB(
      bf(y ~ x),
      family = gaussian(),
      data = d,
      control = drm_control(condition_mu_fe = FALSE)
    )
  )
  expect_equal(
    as.numeric(fixef(fit_default, dpar = "mu")),
    as.numeric(fixef(fit_off, dpar = "mu"))
  )
  expect_equal(
    as.numeric(logLik(fit_default)),
    as.numeric(logLik(fit_off))
  )
  expect_equal(
    unname(sqrt(diag(stats::vcov(fit_default)))),
    unname(sqrt(diag(stats::vcov(fit_off))))
  )
})

test_that("binomial slope SE on x * 1e4 matches SE on x divided by 1e4", {
  n <- 150L
  i <- seq_len(n)
  u <- (i * 0.6180339887) %% 1
  x <- 2 * sin(1.7 * i) + cos(0.37 * i)
  yb <- stats::qbinom(u, 8, stats::plogis(0.4 + 0.4 * x))
  d <- data.frame(x = x, s = yb, fl = 8 - yb)
  d$x1e4 <- d$x * 1e4
  fit_x <- suppressWarnings(
    drmTMB(
      bf(cbind(s, fl) ~ x),
      family = binomial(),
      data = d,
      control = ctrl_affine
    )
  )
  fit_1e4 <- suppressWarnings(
    drmTMB(
      bf(cbind(s, fl) ~ x1e4),
      family = binomial(),
      data = d,
      control = ctrl_affine
    )
  )
  se_x <- unname(sqrt(diag(stats::vcov(fit_x))))[2L]
  se_1e4 <- unname(sqrt(diag(stats::vcov(fit_1e4))))[2L]
  expect_true(is_converged(fit_1e4))
  expect_equal(se_1e4, se_x / 1e4, tolerance = se_x / 1e4 * 1e-3)
  expect_equal(as.numeric(logLik(fit_x)), as.numeric(logLik(fit_1e4)),
    tolerance = 1e-6)
})

test_that("poisson slope SE is invariant to shifting a numeric predictor by 1000", {
  n <- 150L
  i <- seq_len(n)
  u <- (i * 0.6180339887) %% 1
  x <- 2 * sin(1.7 * i) + cos(0.37 * i)
  d <- data.frame(
    x = x,
    yp = stats::qpois(u, exp(0.7 + 0.24 * x))
  )
  d$xshift <- d$x + 1000
  fit_x <- suppressWarnings(
    drmTMB(
      bf(yp ~ x),
      family = poisson(),
      data = d,
      control = ctrl_affine
    )
  )
  fit_shift <- suppressWarnings(
    drmTMB(
      bf(yp ~ xshift),
      family = poisson(),
      data = d,
      control = ctrl_affine
    )
  )
  se_x <- unname(sqrt(diag(stats::vcov(fit_x))))[2L]
  se_shift <- unname(sqrt(diag(stats::vcov(fit_shift))))[2L]
  expect_true(is_converged(fit_shift))
  expect_equal(se_shift, se_x, tolerance = se_x * 1e-3)
})

# refs #1862: the fit that is returned holds the ORIGINAL design, so every
# accessor works in the user's units.

test_that("fitted(), predict(), residuals() and simulate() use the user's units", {
  set.seed(11)
  n <- 200L
  d <- data.frame(x = stats::rnorm(n))
  d$xb <- d$x * 1e4 + 5e4
  d$y <- stats::rpois(n, exp(0.5 + 0.3 * d$x))
  reference <- stats::glm(y ~ xb, family = stats::poisson(), data = d)
  fit <- drmTMB(bf(y ~ xb), family = stats::poisson(), data = d, control = ctrl_affine)

  expect_identical(convergence_status(fit), "converged")
  expect_equal(unname(fit$model$X$mu), unname(stats::model.matrix(~xb, d)))
  expect_false(is.null(fit$model$condition_mu_fe))
  expect_equal(unname(coef(fit)$mu), unname(stats::coef(reference)), tolerance = 1e-5)
  expect_equal(
    as.numeric(logLik(fit)), as.numeric(stats::logLik(reference)),
    tolerance = 1e-8
  )
  expect_equal(unname(fitted(fit)), unname(stats::fitted(reference)), tolerance = 1e-5)
  expect_equal(
    as.numeric(predict(fit)), unname(stats::fitted(reference)),
    tolerance = 1e-5
  )
  expect_equal(
    as.numeric(predict(fit, newdata = d)), unname(stats::fitted(reference)),
    tolerance = 1e-5
  )
  expect_equal(
    unname(residuals(fit)), unname(d$y - stats::fitted(reference)),
    tolerance = 1e-5
  )
  sim <- simulate(fit, nsim = 20, seed = 1)
  expect_lt(abs(mean(unlist(sim)) - mean(d$y)), 0.2)
  # The whole covariance matrix is mapped, not only the diagonal.
  expect_equal(
    unname(stats::vcov(fit)), unname(stats::vcov(reference)),
    tolerance = 1e-4
  )
  # The stored optimum, the TMB object and the reported objective agree.
  expect_equal(as.numeric(fit$obj$fn(fit$opt$par)), fit$opt$objective, tolerance = 1e-10)
})

test_that("a conditioned fit equals the ordinary fit on a well-scaled design", {
  skip_on_cran()
  set.seed(1862)
  n <- 240L
  d <- data.frame(
    x = stats::rnorm(n),
    f = factor(rep(c("a", "b", "c"), length.out = n)),
    g = factor(rep(seq_len(24L), each = 10L))
  )
  u <- stats::rnorm(24L, 0, 0.4)
  d$y <- stats::rnorm(n, 1 + 0.5 * d$x + u[as.integer(d$g)], exp(-0.3 + 0.2 * d$x))
  d$count <- stats::rpois(n, exp(0.3 + 0.4 * d$x + u[as.integer(d$g)]))
  fits <- function(formula, family, ...) {
    list(
      off = suppressWarnings(drmTMB(formula, family = family, data = d, ...)),
      on = suppressWarnings(
        drmTMB(formula, family = family, data = d, control = ctrl_affine, ...)
      )
    )
  }
  same <- function(pair, tolerance = 1e-4) {
    expect_false(is.null(pair$on$model$condition_mu_fe))
    expect_equal(
      as.numeric(logLik(pair$on)), as.numeric(logLik(pair$off)),
      tolerance = 1e-7
    )
    expect_equal(coef(pair$on), coef(pair$off), tolerance = tolerance)
    expect_equal(fitted(pair$on), fitted(pair$off), tolerance = tolerance)
    expect_equal(stats::vcov(pair$on), stats::vcov(pair$off), tolerance = 1e-3)
    expect_identical(convergence_status(pair$on), convergence_status(pair$off))
  }

  # Location and scale, with a factor: the mu-sigma block of vcov is mapped.
  same(fits(bf(y ~ x + f, sigma ~ x), stats::gaussian()))
  # No intercept: columns are scaled but not centred.
  same(fits(bf(y ~ 0 + x + f), stats::gaussian()))
  # A random intercept: conditional modes and the profile interval agree.
  pair <- fits(bf(count ~ x + (1 | g)), stats::poisson())
  same(pair)
  expect_equal(ranef(pair$on), ranef(pair$off), tolerance = 1e-4)
  ci_on <- suppressWarnings(confint(pair$on, parm = "fixef:mu:x", method = "profile"))
  ci_off <- suppressWarnings(confint(pair$off, parm = "fixef:mu:x", method = "profile"))
  expect_equal(ci_on$lower, ci_off$lower, tolerance = 1e-3)
  expect_equal(ci_on$upper, ci_off$upper, tolerance = 1e-3)
})

test_that("condition_mu_fe says so when it cannot be applied", {
  set.seed(3)
  d <- data.frame(x = stats::rnorm(60))
  d$y <- stats::rnorm(60, 0.2 * d$x, 0.5)
  expect_warning(
    fit <- drmTMB(
      bf(y ~ x), family = stats::gaussian(), data = d, REML = TRUE,
      control = ctrl_affine
    ),
    class = "drmTMB_condition_mu_fe_not_applied_warning"
  )
  expect_null(fit$model$condition_mu_fe)
  # Nothing to condition: no warning and the ordinary path.
  expect_no_warning(
    fit_1 <- drmTMB(bf(y ~ 1), family = stats::gaussian(), data = d, control = ctrl_affine),
    class = "drmTMB_condition_mu_fe_not_applied_warning"
  )
  expect_null(fit_1$model$condition_mu_fe)
})

test_that("the conditioning map keeps the linear predictor", {
  set.seed(4)
  X <- cbind(`(Intercept)` = 1, a = stats::rnorm(30) * 1e4 + 3e5, b = stats::runif(30), k = 2)
  beta <- c(0.3, 2e-4, -1, 0.5)
  meta <- drm_condition_mu_meta(X)
  expect_equal(meta$J %*% meta$J_inverse, diag(4), tolerance = 1e-9)
  expect_identical(meta$scale[[4L]], 1)
  X_c <- drm_condition_mu_matrix(X, meta)
  beta_c <- drm_condition_mu_map_par(list(beta_mu = beta), meta, to = "internal")$beta_mu
  expect_equal(drop(X_c %*% beta_c), drop(X %*% beta), tolerance = 1e-10)
  named <- stats::setNames(c(beta_c, 0.7), c(rep("beta_mu", 4L), "beta_sigma"))
  back <- drm_condition_mu_map_par(named, meta, to = "original")
  expect_equal(unname(back), c(beta, 0.7), tolerance = 1e-10)
  # Without an intercept the columns are scaled only.
  meta_0 <- drm_condition_mu_meta(X[, 2:3])
  expect_identical(meta_0$center, c(0, 0))
  expect_null(drm_condition_mu_meta(X[, 1L, drop = FALSE]))
})
