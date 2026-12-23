# A constant response that the location model reproduces has no finite maximum
# likelihood estimate (#1857, #1875), so the fit is "degenerate" and
# logLik(), AIC() and BIC() warn.

constant_fit <- function(formula, family, data, ...) {
  suppressWarnings(drmTMB(
    formula,
    family = family,
    data = data,
    control = drm_control(se = FALSE, parallel = "none"),
    ...
  ))
}

test_that("an all-zero or constant response is degenerate without standard errors", {
  dat <- data.frame(zero = rep(0, 15), const = rep(3.5, 15))
  fits <- list(
    constant_fit(bf(zero ~ 1), gaussian(), dat),
    constant_fit(bf(const ~ 1), gaussian(), dat),
    constant_fit(bf(zero ~ 1), student(), dat),
    constant_fit(bf(const ~ 1), student(), dat),
    constant_fit(bf(zero ~ 1), tweedie(), dat)
  )
  for (fit in fits) {
    expect_identical(as.integer(fit$opt$convergence), 0L)
    expect_identical(convergence_status(fit), "degenerate")
    expect_false(is_converged(fit))
    checks <- check_drm(fit)
    row <- checks[checks$check == "mle_existence", ]
    expect_identical(row$status, "warning")
    expect_identical(row$value, "constant_response")
    expect_warning(
      ll <- as.numeric(stats::logLik(fit)),
      class = "drmTMB_ic_convergence_warning"
    )
    expect_equal(ll, as.numeric(fit$logLik))
    expect_warning(AIC(fit), class = "drmTMB_ic_convergence_warning")
    expect_warning(BIC(fit), class = "drmTMB_ic_convergence_warning")
  }
})

test_that("a constant-response fit warns at fit time", {
  dat <- data.frame(y = rep(0, 15))
  expect_warning(
    drmTMB(bf(y ~ 1), family = student(), data = dat,
      control = drm_control(se = FALSE, parallel = "none")),
    "same value",
    class = "drmTMB_degenerate_status_warning"
  )
})

test_that("a constant response with a random effect is degenerate, not boundary", {
  dat <- data.frame(y = rep(2, 24), g = factor(rep(1:6, 4)))
  fit <- constant_fit(bf(y ~ 1 + (1 | g), sigma ~ 1), gaussian(), dat)
  # The status rule is tested on a finished fit; the optimizer itself may stop
  # with a failure code on this unbounded likelihood.
  fit$opt$convergence <- 0L
  fit$sdpars$mu[] <- 1e-8
  expect_gt(nrow(drmTMB:::drm_native_boundary_params(fit)), 0L)
  expect_identical(convergence_status(fit), "degenerate")
})

test_that("the constant-response screen reads observed rows and the design", {
  screen <- function(y, X, type = "gaussian", ...) {
    drmTMB:::drm_constant_response(list(
      model = list(model_type = type, y = y, X = list(mu = X), ...)
    ))
  }
  one <- matrix(1, 4L, 1L)
  x <- matrix(c(-1, 0, 1, 2), 4L, 1L)
  expect_identical(screen(rep(2, 4), one)$reason, "constant_response")
  expect_null(screen(c(2, 2, 2, 2.1), one))
  # y = 2 is not in the span of a through-origin slope; y = 0 always is.
  expect_null(screen(rep(2, 4), x))
  expect_identical(screen(rep(0, 4), x)$reason, "constant_response")
  # Zero-weight and missing rows are not part of the likelihood.
  expect_identical(
    screen(c(2, 2, 2, 9), one, weights = c(1, 1, 1, 0))$reason,
    "constant_response"
  )
  expect_identical(
    screen(c(2, 2, 2, NA), one,
      missing_data = list(observed_y = c(TRUE, TRUE, TRUE, FALSE)))$reason,
    "constant_response"
  )
  # An offset that varies must be matched by the design too.
  expect_null(screen(rep(2, 4), one, offset = list(mu = c(0, 1, 2, 5))))
  # Tweedie is on the log link.
  expect_identical(screen(rep(3, 4), one, "tweedie")$reason, "constant_response")
  expect_null(screen(rep(3, 4), x, "tweedie"))
  expect_identical(screen(rep(0, 4), x, "tweedie")$reason, "constant_response")
  # A known sampling variance bounds the likelihood.
  expect_null(screen(rep(2, 4), one, has_known_v = TRUE))
  expect_null(screen(rep(2, 4), one, "poisson"))
})

test_that("a constant response with known sampling variances is not flagged", {
  dat <- data.frame(y = rep(0.3, 12), v = seq(0.05, 0.2, length.out = 12))
  fit <- suppressWarnings(
    drmTMB(bf(y ~ 1 + meta_V(V = v), sigma ~ 1), data = dat)
  )
  expect_false(
    "constant_response" %in% drmTMB:::drm_mle_nonexistent(fit)$reason
  )
})
