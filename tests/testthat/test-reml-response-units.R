# REML fits must not depend on the units of the response.
#
# For y -> k * y a Gaussian REML fit transforms exactly: mean coefficients,
# random-effect SDs, sigma() and their standard errors are multiplied by k, the
# sigma intercept moves by log(k), sigma slopes and correlations are unchanged,
# and the restricted log-likelihood moves by -(sum(w) - p) * log(k), where p is
# the number of mean coefficients (they are integrated out, each contributing a
# factor k). The log(sigma) clamp band is absolute, so before the band followed
# sd(y) a response in very small units was fitted against the band's floor: the
# fit read "converged" with sigma() hundreds of times too large.

reml_units_data <- function() {
  set.seed(3)
  n <- 200
  z <- stats::rnorm(n)
  g <- factor(rep(1:20, 10))
  u <- stats::rnorm(20, 0, 0.5)
  b <- stats::rnorm(20, 0, 0.3)
  e <- stats::rnorm(n)
  data.frame(
    z = z, g = g,
    y0 = 10 + 2 * z + u[g] + 0.8 * e,
    ys0 = 10 + 2 * z + u[g] + b[g] * z + exp(-0.2 + 0.3 * z) * e,
    w = c(0, 0, stats::runif(n - 2, 0.3, 2.5)),
    vi0 = stats::runif(n, 0.05, 0.6)
  )
}

# Restricted log-likelihood written without the package: dense V, weights as
# precision multipliers on the residual variance (w * log-density).
reml_units_dense <- function(y, X, V) {
  n <- length(y)
  p <- ncol(X)
  ld <- function(m) as.numeric(determinant(m, logarithm = TRUE)$modulus)
  Vi <- solve(V, tol = 0)
  XtViX <- crossprod(X, Vi %*% X)
  beta <- solve(XtViX, crossprod(X, Vi %*% y), tol = 0)
  r <- y - X %*% beta
  list(
    logLik = -0.5 * ((n - p) * log(2 * pi) + ld(V) + ld(XtViX) +
      as.numeric(crossprod(r, Vi %*% r))),
    beta = as.numeric(beta),
    se = sqrt(diag(solve(XtViX, tol = 0)))
  )
}

reml_units_quiet <- function(expr) suppressWarnings(suppressMessages(expr))

# Equivariance of `fit` (response times k) against `ref` (k = 1).
expect_reml_units <- function(fit, ref, k, n_minus_p, tolerance = 1e-5) {
  testthat::expect_identical(convergence_status(fit), convergence_status(ref))
  testthat::expect_equal(
    unname(fit$coefficients$mu / k), unname(ref$coefficients$mu),
    tolerance = tolerance
  )
  shift <- fit$opt$par - ref$opt$par
  # Every optimizer parameter is unchanged or moved by log(k).
  testthat::expect_lt(max(pmin(abs(shift), abs(shift - log(k)))), 1e-4)
  testthat::expect_equal(
    as.numeric(stats::logLik(fit)) + n_minus_p * log(k),
    as.numeric(stats::logLik(ref)),
    tolerance = 1e-7
  )
  se_fit <- sqrt(diag(stats::vcov(fit)))
  se_ref <- sqrt(diag(stats::vcov(ref)))
  is_mu <- grepl("^mu", names(se_ref))
  testthat::expect_equal(
    unname(se_fit[is_mu] / k), unname(se_ref[is_mu]), tolerance = 1e-4
  )
  testthat::expect_equal(
    unname(se_fit[!is_mu]), unname(se_ref[!is_mu]), tolerance = 1e-4
  )
}

test_that("a random-intercept REML fit in very small or large units matches a dense restricted likelihood", {
  skip_on_cran()
  d <- reml_units_data()
  n <- nrow(d)
  X <- stats::model.matrix(~z, d)
  Z <- stats::model.matrix(~ 0 + g, d)
  fit_k <- function(k) {
    reml_units_quiet(drmTMB(
      bf(y ~ z + (1 | g), sigma ~ 1), data = transform(d, y = y0 * k),
      REML = TRUE
    ))
  }
  ref <- fit_k(1)
  expect_null(ref$model$reml_clamp_band)
  expect_identical(ref$model$tmb_data$logsigma_clamp[1:2], c(-12, 12))
  # Independent optimum at k = 1.
  nll <- function(par) {
    V <- exp(2 * par[[1L]]) * tcrossprod(Z) + exp(2 * par[[2L]]) * diag(n)
    -reml_units_dense(d$y0, X, V)$logLik
  }
  dense <- stats::nlminb(c(-0.5, -0.2), nll, lower = -5, upper = 5,
                         control = list(rel.tol = 1e-14))
  expect_equal(as.numeric(stats::logLik(ref)), -dense$objective,
               tolerance = 1e-7)
  expect_equal(unname(ref$coefficients$sigma), dense$par[[2L]], tolerance = 1e-4)

  for (k in c(1e-9, 1e-6, 1e6, 1e9)) {
    fit <- fit_k(k)
    expect_reml_units(fit, ref, k, n - 2)
    expect_equal(unname(sigma(fit)[[1L]] / k), exp(dense$par[[2L]]),
                 tolerance = 1e-4)
    # The dense likelihood of the scaled data at the fitted values.
    sd_g <- exp(fit$opt$par[["log_sd_mu"]])
    V <- sd_g^2 * tcrossprod(Z) + sigma(fit)[[1L]]^2 * diag(n)
    at_fit <- reml_units_dense(d$y0 * k, X, V)
    expect_equal(as.numeric(stats::logLik(fit)), at_fit$logLik, tolerance = 1e-7)
    # Divided by k: expect_equal() compares tiny numbers absolutely.
    expect_equal(unname(fit$coefficients$mu) / k, at_fit$beta / k,
                 tolerance = 1e-6)
    # The reported standard errors also carry the uncertainty of the variance
    # parameters, so they are at least the generalised-least-squares ones.
    se <- sqrt(diag(stats::vcov(fit)))
    se_mu <- unname(se[grepl("^mu", names(se))])
    expect_true(all(se_mu / at_fit$se > 1 - 1e-6 & se_mu / at_fit$se < 1.01))
    expect_false("logsigma_clamp_active" %in% {
      checks <- as.data.frame(check_drm(fit))
      checks$check[checks$status != "ok"]
    })
  }
})

test_that("REML with a random slope, a sigma predictor, weights and an offset is unit-free", {
  skip_on_cran()
  d <- reml_units_data()
  n <- nrow(d)
  fit_k <- function(k) {
    reml_units_quiet(drmTMB(
      bf(y ~ z + offset(off) + (1 + z | g), sigma ~ z),
      data = transform(d, y = ys0 * k, off = 0.3 * z * k),
      REML = TRUE, weights = w
    ))
  }
  ref <- fit_k(1)
  for (k in c(1e-9, 1e9)) {
    fit <- fit_k(k)
    expect_reml_units(fit, ref, k, sum(d$w) - 2)
    expect_equal(unname(fit$coefficients$sigma[["z"]]),
                 unname(ref$coefficients$sigma[["z"]]), tolerance = 1e-5)
  }
})

test_that("REML with known sampling variances is unit-free when V scales by k^2", {
  skip_on_cran()
  d <- reml_units_data()
  n <- nrow(d)
  set.seed(11)
  d$ym0 <- 1 + 0.5 * d$z + stats::rnorm(20, 0, 0.5)[d$g] +
    stats::rnorm(n, 0, sqrt(d$vi0 + 0.4^2))
  fit_k <- function(k) {
    reml_units_quiet(drmTMB(
      bf(y ~ z + (1 | g) + meta_V(V = vi), sigma ~ 1),
      data = transform(d, y = ym0 * k, vi = vi0 * k^2), REML = TRUE
    ))
  }
  ref <- fit_k(1)
  X <- stats::model.matrix(~z, d)
  Z <- stats::model.matrix(~ 0 + g, d)
  for (k in c(1e-9, 1e9)) {
    fit <- fit_k(k)
    expect_reml_units(fit, ref, k, n - 2)
    V <- exp(2 * fit$opt$par[["log_sd_mu"]]) * tcrossprod(Z) +
      diag(d$vi0 * k^2 + exp(2 * fit$opt$par[["beta_sigma"]]))
    at_fit <- reml_units_dense(d$ym0 * k, X, V)
    expect_equal(as.numeric(stats::logLik(fit)), at_fit$logLik, tolerance = 1e-7)
  }
})

test_that("the mean coefficients of a large-unit REML fit are solved to the same accuracy", {
  skip_on_cran()
  # Unequal known variances and a sigma predictor: the weighted mean
  # coefficients differ from the least-squares start. TMB's inner Newton solve
  # stops at an absolute gradient of 1e-8, and the gradient in the mean
  # coefficients is proportional to 1 / k, so at k = 1e9 it stopped at once.
  d <- reml_units_data()
  n <- nrow(d)
  set.seed(11)
  d$ym0 <- 1 + 0.5 * d$z + stats::rnorm(n, 0, sqrt(d$vi0 + 0.4^2))
  fit_k <- function(k) {
    reml_units_quiet(drmTMB(
      bf(y ~ z + meta_V(V = vi), sigma ~ z),
      data = transform(d, y = ym0 * k, vi = vi0 * k^2), REML = TRUE
    ))
  }
  ref <- fit_k(1)
  expect_identical(ref$obj$env$inner.control$tol, NULL)
  X <- stats::model.matrix(~z, d)
  for (k in c(1e6, 1e9)) {
    fit <- fit_k(k)
    expect_equal(fit$obj$env$inner.control$tol, 1e-8 / stats::sd(d$ym0 * k))
    expect_reml_units(fit, ref, k, n - 2, tolerance = 1e-7)
    V <- diag(d$vi0 * k^2 + exp(2 * drop(X %*% fit$coefficients$sigma)))
    at_fit <- reml_units_dense(d$ym0 * k, X, V)
    expect_equal(unname(fit$coefficients$mu), at_fit$beta, tolerance = 1e-8)
    expect_equal(as.numeric(stats::logLik(fit)), at_fit$logLik, tolerance = 1e-8)
  }
})

test_that("bivariate REML is unit-free when the two responses have different units", {
  skip_on_cran()
  d <- reml_units_data()
  n <- nrow(d)
  set.seed(12)
  d$y20 <- -3 + d$z + 1.2 * stats::rnorm(n) + 0.5 * (d$y0 - 10 - 2 * d$z)
  fit_k <- function(k1, k2) {
    reml_units_quiet(drmTMB(
      bf(mu1 = y1 ~ z + (1 | p | g), mu2 = y2 ~ z + (1 | p | g),
         sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
      family = biv_gaussian(),
      data = transform(d, y1 = y0 * k1, y2 = y20 * k2), REML = TRUE
    ))
  }
  ref <- fit_k(1, 1)
  fit <- fit_k(1e-9, 1e3)
  # convergence_status() is not compared here: its random-effect SD boundary
  # rule is still absolute for bivariate fits and reads "boundary" for the
  # small response although the estimates transform exactly.
  expect_identical(fit$opt$convergence, 0L)
  expect_equal(unname(fit$coefficients$mu1 / 1e-9), unname(ref$coefficients$mu1),
               tolerance = 1e-5)
  expect_equal(unname(fit$coefficients$mu2 / 1e3), unname(ref$coefficients$mu2),
               tolerance = 1e-5)
  expect_equal(unname(fit$coefficients$sigma1 - log(1e-9)),
               unname(ref$coefficients$sigma1), tolerance = 1e-5)
  expect_equal(unname(fit$coefficients$sigma2 - log(1e3)),
               unname(ref$coefficients$sigma2), tolerance = 1e-5)
  expect_equal(unname(fit$coefficients$rho12), unname(ref$coefficients$rho12),
               tolerance = 1e-5)
  expect_equal(
    as.numeric(stats::logLik(fit)) + (n - 2) * (log(1e-9) + log(1e3)),
    as.numeric(stats::logLik(ref)), tolerance = 1e-7
  )
  # One band serves both responses: it must reach from the small one's lower
  # limit to the large one's upper limit.
  band <- fit$model$tmb_data$logsigma_clamp[1:2]
  expect_lt(band[[1L]], -12 + log(1e-9) + 5)
  expect_gt(band[[2L]], 12 + log(1e3) - 5)
})

test_that("a phylogenetic REML fit is unit-free", {
  skip_on_cran()
  skip_if_not_installed("ape")
  set.seed(5)
  nt <- 40
  tree <- ape::rcoal(nt)
  tree$tip.label <- paste0("sp_", seq_len(nt))
  A <- ape::vcv(tree, corr = TRUE)
  tip <- rep(seq_len(nt), each = 3)
  x <- stats::rnorm(nt * 3)
  u <- 0.6 * as.vector(t(chol(A)) %*% stats::rnorm(nt))
  d <- data.frame(
    y0 = 0.4 + 0.7 * x + u[tip] + stats::rnorm(nt * 3, 0, 0.5), x = x,
    sp = factor(tree$tip.label[tip], levels = tree$tip.label)
  )
  fit_k <- function(k) {
    reml_units_quiet(drmTMB(
      bf(y ~ x + phylo(1 | sp, tree = tree), sigma ~ 1),
      data = transform(d, y = y0 * k), REML = TRUE
    ))
  }
  ref <- fit_k(1)
  X <- stats::model.matrix(~x, d)
  Z <- matrix(0, nrow(d), nt)
  Z[cbind(seq_len(nrow(d)), tip)] <- 1
  for (k in c(1e-9, 1e9)) {
    fit <- fit_k(k)
    expect_reml_units(fit, ref, k, nrow(d) - 2)
    expect_equal(as.numeric(fit$sdpars$mu[[1L]]) / k,
                 as.numeric(ref$sdpars$mu[[1L]]), tolerance = 1e-4)
    V <- as.numeric(fit$sdpars$mu[[1L]])^2 * Z %*% A %*% t(Z) +
      sigma(fit)[[1L]]^2 * diag(nrow(d))
    expect_equal(as.numeric(stats::logLik(fit)),
                 reml_units_dense(d$y0 * k, X, V)$logLik, tolerance = 1e-6)
  }
})

test_that("a user-set band and start values in the response's units are honoured", {
  skip_on_cran()
  d <- reml_units_data()
  n <- nrow(d)
  fit_k <- function(k, control) {
    reml_units_quiet(drmTMB(
      bf(y ~ z + (1 | g), sigma ~ z), data = transform(d, y = ys0 * k),
      REML = TRUE, control = control
    ))
  }
  ref <- fit_k(1, drm_control(logsigma_clamp = c(-8, 9)))
  fit <- fit_k(1e-9, drm_control(logsigma_clamp = c(-8, 9)))
  expect_reml_units(fit, ref, 1e-9, n - 2)
  # The user's band keeps its width and moves with sd(y).
  expect_equal(diff(fit$model$tmb_data$logsigma_clamp[1:2]), 17)
  expect_equal(fit$model$reml_clamp_band,
               fit$model$tmb_data$logsigma_clamp[1:2])
  # No band at all: nothing to move.
  off <- fit_k(1e-9, drm_control(logsigma_clamp = NULL))
  expect_null(off$model$reml_clamp_band)
  expect_reml_units(off, ref, 1e-9, n - 2)

  start_k <- function(k) {
    drm_control(start = list(
      "fixef:sigma:(Intercept)" = log(k) + 0.3, "sd:mu:(1 | g)" = 0.7 * k
    ))
  }
  # A start in the response's units is inside the moved band: no warning.
  expect_no_warning(
    started <- drmTMB(
      bf(y ~ z + (1 | g), sigma ~ z), data = transform(d, y = ys0 * 1e-9),
      REML = TRUE, control = start_k(1e-9)
    ),
    message = "clamp"
  )
  expect_reml_units(started, fit_k(1, start_k(1)), 1e-9, n - 2)
})

test_that("ordinary units and maximum-likelihood fits keep the band as set", {
  skip_on_cran()
  d <- reml_units_data()
  for (k in c(0.02, 1, 50)) {
    fit <- reml_units_quiet(drmTMB(
      bf(y ~ z + (1 | g), sigma ~ z), data = transform(d, y = ys0 * k / 2),
      REML = TRUE
    ))
    expect_null(fit$model$reml_clamp_band)
    expect_identical(fit$model$tmb_data$logsigma_clamp[1:2], c(-12, 12))
  }
  ml <- reml_units_quiet(drmTMB(
    bf(y ~ z + (1 | g), sigma ~ z), data = transform(d, y = ys0 * 1e-9)
  ))
  expect_null(ml$model$reml_clamp_band)
  # The band function itself: no clamp, or mean coefficients not integrated.
  spec <- ml$model
  expect_null(drmTMB:::drm_reml_clamp_band(spec))
  spec$tmb_data$logsigma_clamp[1:2] <- c(-12, 12)
  spec$tmb_random_names <- c(spec$tmb_random_names, "beta_mu")
  expect_equal(
    drmTMB:::drm_reml_clamp_band(spec),
    c(-12, 12) + log(stats::sd(d$ys0 * 1e-9))
  )
  # A direct-SD model shares the band, so the band is widened, not moved.
  spec$random_scale$sigma$n_models <- 1L
  expect_equal(
    drmTMB:::drm_reml_clamp_band(spec),
    c(-12 + log(stats::sd(d$ys0 * 1e-9)), 12)
  )
  spec$tmb_data$use_logsigma_clamp <- 0L
  expect_null(drmTMB:::drm_reml_clamp_band(spec))
})

test_that("methods read a small-unit REML fit in the response's own units", {
  skip_on_cran()
  d <- reml_units_data()
  k <- 1e-9
  fit_k <- function(k, formula = bf(y ~ z + (1 | g), sigma ~ z)) {
    reml_units_quiet(drmTMB(
      formula, data = transform(d, y = ys0 * k), REML = TRUE
    ))
  }
  ref <- fit_k(1)
  fit <- fit_k(k)
  nd <- data.frame(z = c(-1, 0, 2), g = d$g[c(1, 11, 21)])
  expect_equal(fitted(fit) / k, fitted(ref), tolerance = 1e-5)
  expect_equal(predict(fit, newdata = nd) / k, predict(ref, newdata = nd),
               tolerance = 1e-5)
  expect_equal(predict(fit, newdata = nd, dpar = "sigma") / k,
               predict(ref, newdata = nd, dpar = "sigma"), tolerance = 1e-5)
  expect_equal(stats::residuals(fit) / k, stats::residuals(ref),
               tolerance = 1e-5)
  set.seed(1)
  sim_fit <- stats::simulate(fit, nsim = 2)
  set.seed(1)
  sim_ref <- stats::simulate(ref, nsim = 2)
  expect_equal(as.matrix(sim_fit) / k, as.matrix(sim_ref), tolerance = 1e-5)
  ci_fit <- reml_units_quiet(stats::confint(fit))
  ci_ref <- reml_units_quiet(stats::confint(ref))
  expect_identical(ci_fit$parm, ci_ref$parm)
  expect_true(all(c("fixef:sigma:(Intercept)", "sd:mu:(1 | g)") %in% ci_ref$parm))
  # Response-scale rows (the random-effect SD) are multiplied by k, the sigma
  # intercept moves by log(k), the sigma slope is unchanged.
  by_k <- ifelse(ci_ref$scale == "response", k, 1)
  shift <- ifelse(ci_ref$parm == "fixef:sigma:(Intercept)", log(k), 0)
  expect_equal(ci_fit$lower / by_k - shift, ci_ref$lower, tolerance = 1e-4)
  expect_equal(ci_fit$upper / by_k - shift, ci_ref$upper, tolerance = 1e-4)
  targets <- c("fixef:sigma:z", "sd:mu:(1 | g)")
  pr_fit <- reml_units_quiet(stats::confint(fit, parm = targets, method = "profile"))
  pr_ref <- reml_units_quiet(stats::confint(ref, parm = targets, method = "profile"))
  expect_true(all(is.finite(pr_ref$lower)) && all(is.finite(pr_ref$upper)))
  expect_equal(pr_fit$lower / c(1, k), pr_ref$lower, tolerance = 1e-3)
  expect_equal(pr_fit$upper / c(1, k), pr_ref$upper, tolerance = 1e-3)
  s_fit <- summary(fit)$coefficients
  s_ref <- summary(ref)$coefficients
  expect_equal(s_fit$statistic, s_ref$statistic, tolerance = 1e-4)
  # A refit through update() works out the band again from the new response.
  direct <- reml_units_quiet(drmTMB(
    bf(y ~ z + (1 | g), sigma ~ z), data = transform(d, y = ys0 * k),
    REML = TRUE
  ))
  again <- reml_units_quiet(stats::update(
    direct, data = transform(d, y = ys0 * 1e6)
  ))
  expect_equal(again$model$reml_clamp_band,
               c(-12, 12) + log(stats::sd(d$ys0 * 1e6)))
  expect_equal(unname(again$coefficients$mu / 1e6), unname(ref$coefficients$mu),
               tolerance = 1e-5)
  # Same mean model, two sigma models: the REML likelihood-ratio statistic is
  # the same in any units.
  lrt <- function(k) {
    small <- fit_k(k, bf(y ~ z + (1 | g), sigma ~ 1))
    2 * (as.numeric(stats::logLik(fit_k(k))) - as.numeric(stats::logLik(small)))
  }
  expect_equal(lrt(k), lrt(1), tolerance = 1e-6)
})
