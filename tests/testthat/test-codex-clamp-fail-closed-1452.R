test_that("an unavailable clamp check has a distinct residual sigma explanation", {
  unavailable <- drm_residual_sigma_na_reason_text("clamp_check_unavailable")
  limited <- drm_residual_sigma_na_reason_text("clamp_limited")

  expect_type(unavailable, "character")
  expect_length(unavailable, 1L)
  expect_match(unavailable, "TMB report")
  expect_match(unavailable, "could not be checked")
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
