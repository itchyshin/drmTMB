test_that("random-effect correlation boundaries are finite, strict and two-sided (#2083)", {
  cut <- drm_twin_rho12_boundary
  values <- c(
    positive = 0.9999, negative = -0.9999,
    upper = 1, lower = -1,
    interior = 0.5, zero = 0,
    at_cut = cut, at_negative_cut = -cut,
    missing = NA_real_, infinite = Inf, negative_infinite = -Inf
  )
  out <- drm_boundary_params_from_values(
    re_sd_values = numeric(),
    rho12_values = numeric(),
    re_cor_values = values
  )
  expect_identical(out$name, c("positive", "negative", "upper", "lower"))
  expect_identical(out$kind, rep("re_cor", 4L))

  unnamed <- drm_boundary_params_from_values(
    numeric(), numeric(), re_cor_values = c(0, -1)
  )
  expect_identical(unnamed$name, "cor2")
  expect_identical(unnamed$kind, "re_cor")

  partial <- drm_boundary_params_from_values(
    numeric(), numeric(),
    re_cor_values = structure(c(1, -1, 1), names = c("known", "", NA_character_))
  )
  expect_identical(partial$name, c("known", "cor2", "cor3"))

  for (values in list(NULL, numeric(), c(-0.5, 0, 0.5), c(NA_real_, NaN, Inf))) {
    interior <- drm_boundary_params_from_values(
      numeric(), numeric(), re_cor_values = values
    )
    expect_identical(interior, drm_empty_boundary_params())
  }

  # Existing positional callers retain the third argument as the SD scale.
  legacy <- drm_boundary_params_from_values(c(sd = 0), c(rho12 = 1), 2)
  expect_identical(legacy$kind, c("re_sd", "rho12"))
})

test_that("Gaussian RE correlations propagate through native convergence checks (#2083)", {
  set.seed(2083)
  n_group <- 60L
  g <- factor(rep(seq_len(n_group), each = 12L))
  x <- rep(seq(-1.5, 1.5, length.out = 12L), n_group)
  intercept <- rnorm(n_group, sd = 0.8)
  slope <- 0.3 * intercept + rnorm(n_group, sd = 0.6)
  d <- data.frame(
    y = 1 + 0.5 * x + intercept[g] + slope[g] * x + rnorm(length(x), sd = 0.5),
    x = x,
    g = g
  )
  fit <- drmTMB(
    bf(y ~ x + (1 + x | g), sigma ~ 1),
    family = gaussian(),
    data = d
  )

  expect_length(fit$corpars$mu, 1L)
  expect_lt(abs(unname(fit$corpars$mu)), drm_twin_rho12_boundary)
  expect_identical(nrow(convergence_info(fit)$boundary_params), 0L)
  expect_identical(convergence_status(fit), "converged")
  expect_true(is_converged(fit))

  # Exercise both signs without relying on a singular optimizer trajectory.
  for (rho in c(-1, 1)) {
    singular <- fit
    singular$corpars$mu <- c(intercept_slope = rho)
    info <- convergence_info(singular)
    boundary <- info$boundary_params
    expect_identical(boundary$name[boundary$kind == "re_cor"], "intercept_slope")
    expect_identical(info$convergence_status, "boundary")
    expect_false(info$converged)
    expect_identical(convergence_status(singular), "boundary")
    expect_false(is_converged(singular))
    chk <- check_drm(singular)
    expect_false(attr(chk, "ok"))
    # 0.98 is close to the limit, not at it, so the label must not say "at".
    expect_match(
      chk$message[chk$check == "convergence_status"],
      "at or close to the limit",
      fixed = TRUE
    )
    # A correlation such as 0.983 can be a true interior maximum, so the label
    # must say how it is counted, not what it is.
    expect_match(
      chk$message[chk$check == "convergence_status"],
      "not counted as an interior optimum",
      fixed = TRUE
    )
  }

  # A temporal correlation must not be classified as a generic RE correlation.
  temporal <- fit
  temporal$corpars$temporal <- c(temporal_rho = 1)
  expect_false(any(drm_native_boundary_params(temporal)$kind == "re_cor"))

  # Other distributional parameters must still be checked independently.
  temporal$corpars$sigma <- c(sigma_cor = -1)
  boundary <- drm_native_boundary_params(temporal)
  expect_identical(boundary$name[boundary$kind == "re_cor"], "sigma_cor")

  # Empty and unnamed components must not hide a boundary or lose its label.
  unnamed <- fit
  unnamed$corpars <- list(NULL, numeric(), c(0, -1))
  boundary <- drm_native_boundary_params(unnamed)
  expect_identical(boundary$name[boundary$kind == "re_cor"], "re3:cor2")

  partial <- fit
  partial$corpars <- list(mu = structure(c(1, -1), names = c("known", "")))
  boundary <- drm_native_boundary_params(partial)
  expect_identical(boundary$name[boundary$kind == "re_cor"], c("known", "mu:cor2"))
})
