# refs #2209: Student-t nu fixed-effect labels for objective_at().

test_that("objective_at accepts fixef:nu labels on link scale (intercept-only)", {
  set.seed(8952)
  i <- seq_len(360)
  g <- factor(rep(seq_len(12), each = 30))
  x <- sin(0.71 * i)
  y <- 1.2 + 0.43 * x + 0.63 * cos(1.2 * as.integer(g)) +
    0.28 * rt(length(i), df = 4.5)
  dat <- data.frame(y, x, g)
  fit <- drmTMB(
    bf(y ~ x + (1 | g), sigma ~ 1, nu ~ 1),
    family = student(),
    data = dat
  )
  expect_true(is_converged(fit))
  nu_hat <- unname(fixef(fit)$nu[["(Intercept)"]])
  expect_true(is.finite(nu_hat))

  anchor <- objective_at(fit, at = list("fixef:nu:(Intercept)" = nu_hat))
  expect_equal(as.numeric(anchor), -as.numeric(stats::logLik(fit)), tolerance = 1e-6)

  off <- objective_at(fit, at = list("fixef:nu:(Intercept)" = 0.83))
  expect_length(off, 1L)
  expect_true(is.finite(off))
  expect_gt(as.numeric(off), as.numeric(anchor))
})

test_that("objective_at accepts fixef:nu labels with a nu covariate", {
  set.seed(22091)
  n <- 500
  dat <- data.frame(
    x = stats::rnorm(n),
    z = stats::rnorm(n)
  )
  beta_nu <- c("(Intercept)" = log(5), z = 0.12)
  nu <- 2 + exp(beta_nu[[1L]] + beta_nu[[2L]] * dat$z)
  dat$y <- 0.2 + 0.5 * dat$x + stats::rt(n, df = nu) * 0.4
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1, nu ~ z),
    family = student(),
    data = dat
  )
  expect_true(is_converged(fit))
  fx <- fixef(fit)$nu
  at <- list(
    "fixef:nu:(Intercept)" = unname(fx[["(Intercept)"]]),
    "fixef:nu:z" = unname(fx[["z"]])
  )
  expect_equal(as.numeric(objective_at(fit, at = at)), -as.numeric(stats::logLik(fit)), tolerance = 1e-6)
})

test_that("unnamed student nu starts still resolve via design-matrix colnames", {
  set.seed(22092)
  dat <- data.frame(y = stats::rnorm(80), x = stats::rnorm(80), g = factor(rep(1:8, each = 10)))
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1, nu ~ 1), family = student(), data = dat)
  fit$model$start$beta_nu <- unname(fit$model$start$beta_nu)
  expect_null(names(fit$model$start$beta_nu))
  nu_hat <- unname(fixef(fit)$nu[["(Intercept)"]])
  expect_equal(
    as.numeric(objective_at(fit, at = list("fixef:nu:(Intercept)" = nu_hat))),
    -as.numeric(stats::logLik(fit)),
    tolerance = 1e-6
  )
})

test_that("unnamed NB2 sigma starts resolve via design-matrix colnames", {
  set.seed(22093)
  dat <- data.frame(y = stats::rnbinom(80, size = 3, mu = 5), x = stats::rnorm(80))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = nbinom2(), data = dat)
  expect_true(is_converged(fit))
  fit$model$start$beta_sigma <- unname(fit$model$start$beta_sigma)
  expect_null(names(fit$model$start$beta_sigma))
  expect_identical(colnames(fit$model$X$sigma), "(Intercept)")

  sigma_hat <- unname(fixef(fit)$sigma[["(Intercept)"]])
  anchor <- objective_at(
    fit, at = list("fixef:sigma:(Intercept)" = sigma_hat)
  )
  expect_equal(
    as.numeric(anchor), -as.numeric(stats::logLik(fit)), tolerance = 1e-6
  )

  off <- objective_at(
    fit, at = list("fixef:sigma:(Intercept)" = sigma_hat + 0.5)
  )
  expect_length(off, 1L)
  expect_true(is.finite(off))
  expect_false(isTRUE(all.equal(as.numeric(off), as.numeric(anchor))))
})
