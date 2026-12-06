# CONV-GRADIENT-CUT (19 Nov 2026): the Newton step in SE units must
# not exceed 1e-3.

expect_gradient_cut_value <- function(actual, expected) {
  if (!is.finite(expected)) {
    expect_identical(actual, expected)
  } else {
    expect_length(actual, 1L)
    tolerance <- max(1e-14, 1e-10 * abs(expected))
    expect_lte(abs(actual - expected), tolerance)
  }
}

expect_gradient_cut_result <- function(fit, expected, status) {
  info <- convergence_info(fit)
  expect_gradient_cut_value(drmTMB:::drm_newton_step_se(fit), expected)
  expect_gradient_cut_value(info$max_gradient, expected)
  expect_identical(info$convergence_status, status)
  expect_identical(convergence_status(fit), status)
}

expect_converged_gradient_cut <- function(
  fit,
  covariance = fit[["sdr"]][["cov.fixed"]]
) {
  # These fixtures are meant to exercise the sdreport path, not the override.
  expect_null(fit[["convergence_covariance"]])
  expect_true(isTRUE(fit[["sdr"]][["pdHess"]]))
  expect_true(is.matrix(covariance))
  gradient <- fit[["gradient"]]
  expect_identical(dim(covariance), rep(length(gradient), 2L))

  step <- drop(covariance %*% gradient)
  expected <- max(abs(step) / sqrt(diag(covariance)))

  expect_lte(expected, 1e-3)
  expect_gradient_cut_result(fit, expected, "converged")

  sm <- summary(fit)
  expect_gradient_cut_value(sm[["max_gradient"]], expected)
  expect_identical(sm[["convergence_status"]], "converged")
}

gradient_cut_gaussian_fit <- function() {
  set.seed(20261016)
  dat <- data.frame(y = rnorm(40, sd = 0.5), x = rnorm(40))
  drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
}

test_that("the Gaussian location-scale fit reports the Newton step in SE units", {
  skip_on_cran()
  expect_converged_gradient_cut(gradient_cut_gaussian_fit())
})

test_that("the Poisson fit reports the Newton step in SE units", {
  skip_on_cran()
  set.seed(20261017)
  x <- rep(c(-1, 1), each = 20L)
  dat <- data.frame(x = x, y = rpois(length(x), exp(0.6 + 0.3 * x)))
  fit <- drmTMB(bf(y ~ x), family = poisson(), data = dat)

  # (rec) Check the public accessor on this intercept-and-slope fit only;
  # do not assume it exposes every optimizer parameter in a mixed fit.
  covariance <- vcov(fit)
  expect_equal(
    unname(covariance),
    unname(fit[["sdr"]][["cov.fixed"]]),
    tolerance = 1e-14
  )
  expect_converged_gradient_cut(fit, covariance)
})

test_that("the Gaussian random-intercept fit reports the Newton step in SE units", {
  skip_on_cran()
  set.seed(20261016)
  g <- factor(rep(seq_len(8L), each = 25L))
  u <- rnorm(nlevels(g), sd = 0.8)
  dat <- data.frame(
    y = rnorm(length(g), sd = 0.4) + u[g],
    x = rnorm(length(g)),
    g = g
  )
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = dat)

  expect_converged_gradient_cut(fit)
})

test_that("the Poisson random-intercept fit reports the Laplace Newton step", {
  skip_on_cran()
  set.seed(20261018)
  g <- factor(rep(seq_len(16L), each = 24L))
  x <- rep(rep(c(-1, 1), each = 12L), times = nlevels(g))
  u <- rnorm(nlevels(g), sd = 0.7)
  dat <- data.frame(
    y = rpois(length(g), exp(1.2 + 0.35 * x + u[g])),
    x = x,
    g = g
  )
  fit <- drmTMB(bf(y ~ x + (1 | g)), family = poisson(), data = dat)

  expect_converged_gradient_cut(fit)
})

test_that("the largest absolute step component determines the inclusive cut", {
  skip_on_cran()
  fit <- gradient_cut_gaussian_fit()
  expect_identical(convergence_status(fit), "converged")
  p <- length(fit[["gradient"]])
  expect_gte(p, 2L)

  # For g = (2t, -t), the winning step is exactly -2t and its SE is 2.
  # Ignoring the off-diagonal would instead report 2t in SE units.
  covariance <- diag(p)
  covariance[1:2, 1:2] <- matrix(c(0.75, 1, 1, 4), nrow = 2L)
  dimnames(covariance) <- dimnames(fit[["sdr"]][["cov.fixed"]])
  fit[["convergence_covariance"]] <- covariance

  # The fallback would double the reported step, exposing a precedence bug.
  fit[["sdr"]][["cov.fixed"]] <- 4 * covariance

  targets <- c(5e-4, 1e-3, 2e-3)
  statuses <- c("converged", "converged", "not_converged")
  for (i in seq_along(targets)) {
    target <- targets[[i]]
    changed <- fit
    changed[["gradient"]] <- c(2 * target, -target, rep(0, p - 2L))

    expect_gradient_cut_result(changed, target, statuses[[i]])
    if (target == 1e-3) {
      expect_identical(drmTMB:::drm_newton_step_se(changed), 1e-3)
      fallback <- changed
      fallback[["convergence_covariance"]] <- NULL
      expect_gradient_cut_result(fallback, 2 * target, "not_converged")
    }
  }
})

test_that("non-finite gradients fail the cut and missing gradients fall through", {
  skip_on_cran()
  fit <- gradient_cut_gaussian_fit()
  expect_identical(convergence_status(fit), "converged")

  non_finite <- fit
  non_finite[["gradient"]][1L] <- Inf
  expect_gradient_cut_result(non_finite, Inf, "not_converged")

  missing <- fit
  missing[["gradient"]] <- NULL
  missing[["pd_hessian"]] <- FALSE
  expect_gradient_cut_result(missing, NA_real_, "degenerate")
})

test_that("penalised convergence requires positive-definite curvature and a usable step", {
  skip_on_cran()
  fit <- gradient_cut_gaussian_fit()
  expect_identical(convergence_status(fit), "converged")

  # (rec) Set the stored fields to isolate the classifier branch; this does
  # not test how a prior fit constructs or stores its penalised covariance.
  p <- length(fit[["gradient"]])
  fit[["penalised"]] <- TRUE
  fit[["pd_hessian"]] <- FALSE
  fit[["pd_hessian_penalised"]] <- TRUE
  fit[["convergence_covariance"]] <- diag(p)
  fit[["gradient"]] <- c(5e-4, rep(0, p - 1L))
  expect_gradient_cut_result(fit, 5e-4, "converged")

  non_pd_penalised <- fit
  non_pd_penalised[["pd_hessian_penalised"]] <- FALSE
  expect_gradient_cut_result(non_pd_penalised, 5e-4, "degenerate")

  unusable <- fit
  unusable[["convergence_covariance"]] <- NULL
  unusable[["sdr"]][["pdHess"]] <- FALSE
  expect_true(is.matrix(unusable[["sdr"]][["cov.fixed"]]))
  expect_gradient_cut_result(unusable, NA_real_, "degenerate")

  unusable[["sdr"]] <- NULL
  expect_gradient_cut_result(unusable, NA_real_, "degenerate")
})
