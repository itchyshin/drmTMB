# REML fits must not depend on the units of the response.
#
# For y -> k * y a Gaussian REML fit transforms exactly: mean coefficients,
# random-effect SDs, sigma() and their standard errors are multiplied by k, the
# sigma intercept moves by log(k), sigma slopes and correlations are unchanged,
# and the restricted log-likelihood moves by -(sum(w) - p) * log(k), where p is
# the number of mean coefficients (they are integrated out, each contributing a
# factor k). The log(sigma) clamp band is absolute, so before the band was widened
# to sd(y) a response in very small units was fitted against the band's floor: the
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
    # Set from the curvature of the mean coefficients, below TMB's 1e-8.
    expect_lt(fit$obj$env$inner.control$tol, 1e-8)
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
  # The user's band is widened to reach sd(y); neither limit is tightened.
  expect_equal(fit$model$tmb_data$logsigma_clamp[1:2],
               c(-8 + log(stats::sd(d$ys0 * 1e-9)), 9))
  expect_equal(fit$model$reml_clamp_band,
               fit$model$tmb_data$logsigma_clamp[1:2])
  # No band at all: nothing to widen.
  off <- fit_k(1e-9, drm_control(logsigma_clamp = NULL))
  expect_null(off$model$reml_clamp_band)
  expect_reml_units(off, ref, 1e-9, n - 2)

  start_k <- function(k) {
    drm_control(start = list(
      "fixef:sigma:(Intercept)" = log(k) + 0.3, "sd:mu:(1 | g)" = 0.7 * k
    ))
  }
  # A start in the response's units is inside the widened band: no warning.
  expect_no_warning(
    started <- drmTMB(
      bf(y ~ z + (1 | g), sigma ~ z), data = transform(d, y = ys0 * 1e-9),
      REML = TRUE, control = start_k(1e-9)
    ),
    message = "clamp"
  )
  expect_reml_units(started, fit_k(1, start_k(1)), 1e-9, n - 2)
})

test_that("ordinary units and fits made on y / sd(y) keep the band as set", {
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
  expect_equal(ml$model$tmb_data$logsigma_clamp[1:2],
               c(-12, 12) + log(ml$model$rescale_y$scale))
  # The band function itself.
  spec <- ml$model
  spec$tmb_data$logsigma_clamp[1:2] <- c(-12, 12)
  # The band is widened, never moved: no limit is tighter than the one set.
  expect_equal(
    drmTMB:::drm_reml_clamp_band(spec),
    c(-12 + log(stats::sd(d$ys0 * 1e-9)), 12)
  )
  large <- spec
  large$tmb_data$y <- spec$tmb_data$y * 1e15
  expect_equal(
    drmTMB:::drm_reml_clamp_band(large),
    c(-12, 12 + log(stats::sd(d$ys0 * 1e6)))
  )
  spec$tmb_data$use_logsigma_clamp <- 0L
  expect_null(drmTMB:::drm_reml_clamp_band(spec))
})

test_that("each response of a bivariate REML fit is treated on its own", {
  d <- reml_units_data()
  spec <- list(
    model_type = "biv_gaussian",
    tmb_random_names = c("beta_mu1", "beta_mu2"),
    tmb_data = list(
      y1 = d$y0 * 1e-9, y2 = rep(3, nrow(d)),
      observed_y1 = rep(1L, nrow(d)), observed_y2 = rep(1L, nrow(d)),
      weights = rep(1, nrow(d)), use_logsigma_clamp = 1L,
      logsigma_clamp = c(-12, 12, 3)
    )
  )
  # A constant second response has no sd(y); the first is still treated.
  scale <- drmTMB:::drm_reml_response_log_scale(spec)
  expect_equal(scale, c(log(stats::sd(d$y0 * 1e-9)), NA))
  expect_equal(drmTMB:::drm_reml_clamp_band(spec), c(-12 + scale[[1L]], 12))
  # Fewer than three values.
  spec$tmb_data$y2 <- d$y0 * 1e6
  spec$tmb_data$observed_y2 <- c(1L, 1L, rep(0L, nrow(d) - 2L))
  expect_equal(drmTMB:::drm_reml_response_log_scale(spec), scale)
  spec$tmb_data$observed_y2 <- rep(1L, nrow(d))
  expect_equal(
    drmTMB:::drm_reml_clamp_band(spec),
    c(-12 + scale[[1L]], 12 + log(stats::sd(d$y0 * 1e6)))
  )
  spec$model_type <- "poisson"
  expect_null(drmTMB:::drm_reml_response_log_scale(spec))
})

# A large sd(y) does not mean a large residual scale. Each of these fits has
# sd(y) above 100 and a true sigma far below it; a band moved up by log(sd(y))
# cut the small sigma off and the fit still read "converged".
test_that("a large sd(y) does not cut off a small residual sigma", {
  skip_on_cran()
  dense_fit <- function(y, X, Xs, start) {
    nll <- function(par) {
      -reml_units_dense(y, X, diag(exp(2 * drop(Xs %*% par))))$logLik
    }
    stats::nlminb(start, nll, control = list(rel.tol = 1e-14, iter.max = 500))
  }
  check <- function(fit, y, X, Xs, start) {
    expect_identical(convergence_status(fit), "converged")
    expect_identical(fit$model$tmb_data$logsigma_clamp[[1L]], -12)
    dense <- dense_fit(y, X, Xs, start)
    expect_equal(as.numeric(stats::logLik(fit)), -dense$objective,
                 tolerance = 1e-6)
    expect_equal(unname(fit$coefficients$sigma), dense$par, tolerance = 1e-3)
    at_fit <- reml_units_dense(
      y, X, diag(exp(2 * drop(Xs %*% fit$coefficients$sigma)))
    )
    expect_equal(unname(fit$coefficients$mu), at_fit$beta, tolerance = 1e-6)
  }
  # sigma from 4.5e-5 to 2.2e4 along a predictor.
  set.seed(1)
  x <- seq(-1, 1, length.out = 120)
  d <- data.frame(x, y = 1 + exp(10 * x) * stats::rnorm(120))
  expect_gt(stats::sd(d$y), 100)
  fit <- reml_units_quiet(drmTMB(bf(y ~ 1, sigma ~ x), data = d, REML = TRUE))
  check(fit, d$y, cbind(rep(1, 120)), stats::model.matrix(~x, d), c(0, 10))
  expect_lt(min(sigma(fit)), 1e-4)
  # Three groups with residual SDs 1e-3, 1 and 1e4.
  set.seed(1)
  f <- gl(3, 40)
  d <- data.frame(f, y = c(1, 5, 50)[f] + c(1e-3, 1, 1e4)[f] * stats::rnorm(120))
  fit <- reml_units_quiet(drmTMB(bf(y ~ f, sigma ~ f), data = d, REML = TRUE))
  check(fit, d$y, stats::model.matrix(~f, d), stats::model.matrix(~f, d),
        c(log(1e-3), log(1e3), log(1e7)))
  expect_equal(sigma(fit)[[1L]], stats::sd(d$y[1:40]), tolerance = 1e-6)
  # A strong predictor: sd(y) is 1e6, the residual SD about 0.5.
  set.seed(1)
  z <- stats::rnorm(120)
  d <- data.frame(z, y = 1 + 1e6 * z + 0.5 * exp(0.3 * z) * stats::rnorm(120))
  fit <- reml_units_quiet(drmTMB(bf(y ~ z, sigma ~ z), data = d, REML = TRUE))
  check(fit, d$y, stats::model.matrix(~z, d), stats::model.matrix(~z, d),
        c(log(0.5), 0.3))
})

test_that("a huge random-intercept SD beside a small residual keeps a tolerance the solve can meet", {
  skip_on_cran()
  set.seed(2)
  g <- gl(20, 10)
  z <- stats::rnorm(200)
  d <- data.frame(
    z, g, y = 5 + z + stats::rnorm(20, 0, 3e4)[g] + 0.5 * stats::rnorm(200)
  )
  expect_gt(stats::sd(d$y), 1e4)
  fit <- reml_units_quiet(drmTMB(
    bf(y ~ z + (1 | g), sigma ~ 1), data = d, REML = TRUE
  ))
  # The gradient in the mean coefficients is set by the residual SD (0.5), not
  # by sd(y) (3e4). Cutting TMB's tolerance of 1e-8 by sd(y) gave 3e-13, which
  # the solve could not meet; the curvature rule stays within a factor of 10.
  tolerance <- fit$obj$env$inner.control$tol
  expect_true(is.null(tolerance) || tolerance > 1e-9)
  expect_identical(convergence_status(fit), "converged")
  # Judge the step left to the optimum in standard errors, as
  # convergence_status() does. The raw gradient of this fit is 1.7e-4 or
  # 1.05e-3 depending on the processor's BLAS kernel.
  expect_lt(drmTMB:::drm_newton_step_se(fit), 1e-3)
  expect_equal(unname(sigma(fit)[[1L]]), 0.5, tolerance = 0.1)
})

# Maximum likelihood, outside the fits that are made on y / sd(y): the
# Hessian step of 0.001 was many standard errors long for a mean coefficient
# of a response in small units, and the standard errors came out too large.
test_that("ML standard errors of mean coefficients do not depend on small units", {
  skip_on_cran()
  set.seed(5)
  g <- gl(16, 10)
  z <- stats::rnorm(160)
  y <- 3 + z + exp(-0.4 + stats::rnorm(16, 0, 0.4)[g]) * stats::rnorm(160)
  se_k <- function(k) {
    fit <- reml_units_quiet(drmTMB(
      bf(y ~ z, sigma ~ 1 + (1 | g)), data = data.frame(z, g, y = k * y)
    ))
    expect_null(fit$model$rescale_y)
    se <- sqrt(diag(stats::vcov(fit)))
    c(se[1:2] / k, se[-(1:2)])
  }
  ref <- se_k(1)
  for (k in c(0.05, 1e-3, 1e-4)) {
    expect_equal(se_k(k), ref, tolerance = 1e-4)
  }
  # The step factor itself: from the fitted sigma, continuous at 0.1, each
  # response its own.
  scale <- drmTMB:::drm_hessian_response_scale
  fake <- function(code, par, report) {
    list(
      par = par,
      env = list(data = list(model_type = code), last.par = par,
                 last.par.best = par),
      report = function(par) report
    )
  }
  par <- c(beta_mu = 0, beta_mu = 0, beta_sigma = 0)
  expect_equal(scale(fake(1L, par, list(sigma = rep(2e-4, 5)))),
               list(beta_mu = 2e-3))
  expect_equal(scale(fake(3L, par, list(sigma = rep(0.0999, 5)))),
               list(beta_mu = 0.999))
  expect_identical(scale(fake(1L, par, list(sigma = rep(0.1, 5)))), list())
  expect_identical(scale(fake(1L, par, list(sigma = rep(1e6, 5)))), list())
  # Mean coefficients integrated out (REML), another family, no report.
  expect_identical(scale(fake(1L, par[3], list(sigma = rep(1e-6, 5)))), list())
  expect_identical(scale(fake(6L, par, list(sigma = rep(1e-6, 5)))), list())
  expect_identical(scale(fake(1L, par, list())), list())
  # The most precise rows set the scale (harmonic mean of the variances), and
  # a known sampling variance counts with sigma^2.
  expect_equal(scale(fake(1L, par, list(sigma = c(1e-4, 1, 1, 1)))),
               list(beta_mu = 10 / sqrt(mean(1 / c(1e-4, 1, 1, 1)^2))))
  known <- fake(1L, par, list(sigma = rep(1e-6, 4)))
  known$env$data$V_known <- rep(4e-4, 4)
  expect_equal(scale(known), list(beta_mu = sqrt(4e-4 + 1e-12) / 0.1))
  known$env$data$V_known <- rep(1, 4)
  expect_identical(scale(known), list())
  biv <- c(beta_mu1 = 0, beta_mu2 = 0)
  expect_equal(
    scale(fake(2L, biv, list(sigma1 = rep(1e-6, 5), sigma2 = rep(3, 5)))),
    list(beta_mu1 = 1e-5)
  )
})

# The residual scale, not sd(y), sets how long a Hessian step may be: with a
# strong predictor sd(y) is ordinary and the residual small. A rule on sd(y)
# also jumped at sd(y) = 0.1.
test_that("ML standard errors follow the residual scale under a strong predictor", {
  skip_on_cran()
  set.seed(5)
  g <- gl(16, 10)
  z <- stats::rnorm(160)
  r <- exp(stats::rnorm(16, 0, 0.4)[g]) * stats::rnorm(160)
  se_of <- function(sy, q) {
    fit <- reml_units_quiet(drmTMB(
      bf(y ~ z, sigma ~ 1 + (1 | g)), data = data.frame(z, g, y = sy * (z + q * r))
    ))
    expect_identical(convergence_status(fit), "converged")
    sqrt(diag(stats::vcov(fit)))[1:2] / (q * sy)
  }
  ref <- se_of(1, 1)
  for (sy in c(1, 0.11, 0.09)) {
    for (q in c(1e-2, 1e-3)) {
      expect_equal(se_of(sy, q), ref, tolerance = 1e-3)
    }
  }
})

# A sigma that varies over orders of magnitude: the rows with the smallest
# sigma set the standard error of the mean, and a step from the median sigma
# was still far too long (intercept SE 1.05e-6 against 1.65e-7).
test_that("ML standard errors hold when sigma varies over orders of magnitude", {
  skip_on_cran()
  set.seed(1)
  g <- gl(16, 20)
  z <- as.numeric(scale(stats::rnorm(320)))
  x <- stats::rnorm(320)
  y <- 1 + exp(-6 + 4 * z + stats::rnorm(16, 0, 0.3)[g]) * stats::rnorm(320)
  fit <- reml_units_quiet(drmTMB(
    bf(y ~ x, sigma ~ z + (1 | g)), data = data.frame(z, x, g, y)
  ))
  expect_identical(convergence_status(fit), "converged")
  # Weighted least squares at the fitted sigma.
  X <- cbind(1, x)
  gls <- unname(sqrt(diag(solve(crossprod(X / sigma(fit))))))
  # As a ratio: numbers this small are otherwise compared absolutely.
  expect_equal(unname(sqrt(diag(stats::vcov(fit)))[1:2]) / gls, c(1, 1),
               tolerance = 0.05)
})

# Maximum-likelihood fits that are not made on y / sd(y) (here a random
# effect on sigma) met the floor of the band in small units: at 1e-6 the SD of
# the sigma random effect came out at 0.84 against 0.38.
test_that("ML fits outside the rescaling do not meet the floor in small units", {
  skip_on_cran()
  set.seed(5)
  g <- gl(16, 10)
  z <- stats::rnorm(160)
  u <- stats::rnorm(16, 0, 0.6)[g]
  v <- stats::rnorm(16, 0, 0.4)[g]
  y <- 3 + z + u + exp(-0.4 + v) * stats::rnorm(160)
  fit_k <- function(k) {
    reml_units_quiet(drmTMB(
      bf(y ~ z + (1 | g), sigma ~ 1 + (1 | g)), data = data.frame(z, g, y = k * y)
    ))
  }
  ref <- fit_k(1)
  expect_null(ref$model$reml_clamp_band)
  # From about 1e-7 down the optimizer itself fails in these units, and the
  # fit says so ("not_converged"); that is not the floor and is not tested.
  for (k in c(1e-5, 1e-6)) {
    fit <- fit_k(k)
    expect_null(fit$model$rescale_y)
    expect_equal(
      fit$model$tmb_data$logsigma_clamp[1:2],
      c(-12 + min(0, log(stats::sd(k * y))), 12 + max(0, log(stats::sd(k * y))))
    )
    expect_identical(convergence_status(fit), "converged")
    expect_equal(fit$coefficients$mu / k, ref$coefficients$mu, tolerance = 1e-5)
    expect_equal(unname(fit$sdpars$sigma), unname(ref$sdpars$sigma),
                 tolerance = 1e-4)
    expect_equal(unname(fit$sdpars$mu) / k, unname(ref$sdpars$mu),
                 tolerance = 1e-4)
    expect_equal(as.numeric(logLik(fit)) + 160 * log(k),
                 as.numeric(logLik(ref)), tolerance = 1e-6)
    expect_equal(sqrt(diag(stats::vcov(fit)))[1:2] / k,
                 sqrt(diag(stats::vcov(ref)))[1:2], tolerance = 1e-3)
  }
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
               c(-12, 12 + log(stats::sd(d$ys0 * 1e6))))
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
