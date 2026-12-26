test_that("an unavailable clamp check has a distinct residual sigma explanation", {
  unavailable <- drm_residual_sigma_na_reason_text("clamp_check_unavailable")
  limited <- drm_residual_sigma_na_reason_text("clamp_limited")

  expect_type(unavailable, "character")
  expect_length(unavailable, 1L)
  expect_match(unavailable, "TMB report")
  expect_match(unavailable, "could not be checked")
  expect_match(unavailable, "Refit the model")
  expect_false(identical(unavailable, limited))
})

test_that("residual sigma fails closed when the TMB report is unavailable", {
  dat <- data.frame(
    y = c(-0.2, 0.1, -0.1, 0.2, -0.6, 0.4, -0.4, 0.6,
          -1.2, 0.8, -0.8, 1.2, -2.4, 1.6, -1.6, 2.4),
    g = factor(rep(1:4, each = 4))
  )
  fit <- drmTMB(
    bf(y ~ 1, sigma ~ 1 + (1 | g)), data = dat, family = gaussian()
  )
  expect_true(has_sigma_random_effects(fit))

  # Establish that this fixture has an enabled clamp and otherwise admits
  # a finite scalar residual sigma before injecting report failures.
  probe <- list(log_sigma = c(-.Machine$double.xmax, .Machine$double.xmax))
  expect_false(is.null(drm_logsigma_clamp_active(
    probe, fit$model$tmb_data, fields = "log_sigma"
  )))
  expect_true(is.finite(drm_constant_residual_sigma(fit)))

  original_report <- fit$obj$report
  on.exit({ fit$obj$report <- original_report }, add = TRUE)
  for (replacement in list(
    function(...) stop("injected TMB report failure"),
    function(...) NULL
  )) {
    fit$obj$report <- replacement
    result <- drm_constant_residual_sigma(fit)
    expect_identical(result, structure(NA_real_, reason = "clamp_check_unavailable"))
  }
})

test_that("a fit without its TMB object keeps its clamp check", {
  set.seed(20260920)
  g <- factor(rep(1:12, each = 10L))
  u_mu <- stats::rnorm(12L, sd = 0.6)
  u_sigma <- stats::rnorm(12L, sd = 1.4)
  dat <- data.frame(
    y = 1 + u_mu[g] + stats::rnorm(120L, sd = exp(0.5 * tanh(u_sigma[g]))),
    g = g
  )
  fit_with <- function(...) {
    suppressWarnings(drmTMB(
      bf(y ~ 1 + (1 | g), sigma ~ 1 + (1 | g)), data = dat,
      family = gaussian(), control = drm_control(...)
    ))
  }

  # The clamp is not active: the value is the same with and without the object.
  kept <- fit_with()
  slim <- fit_with(keep_tmb_object = FALSE)
  expect_null(slim$obj)
  expect_false(slim$sigma_clamp_active)
  expect_true(is.finite(repeatability(kept)$estimate))
  expect_equal(repeatability(slim), repeatability(kept))
  expect_equal(icc(slim), icc(kept))
  expect_equal(summary(slim)$derived, summary(kept)$derived)

  # The clamp is active: both refuse, for the same reason.
  band <- list(logsigma_clamp = c(-0.2, 0.2), logsigma_clamp_margin = 0.1)
  kept <- do.call(fit_with, band)
  slim <- do.call(fit_with, c(band, keep_tmb_object = FALSE))
  expect_identical(
    attr(drm_constant_residual_sigma(kept), "reason"), "clamp_limited"
  )
  expect_true(slim$sigma_clamp_active)
  expect_identical(
    attr(drm_constant_residual_sigma(slim), "reason"), "clamp_limited"
  )

  # A fit saved by an older version has neither the object nor the record.
  slim$sigma_clamp_active <- NULL
  expect_identical(
    attr(drm_constant_residual_sigma(slim), "reason"), "clamp_check_unavailable"
  )
})
