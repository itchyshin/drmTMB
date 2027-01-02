w24b_nb2_association <- function(status = "interior") {
  structure(
    list(components = list(pair_class = "nbinom2_nbinom2"), status = status),
    class = "drm_pair_association"
  )
}

test_that("NB2 sandwich requires an ordinary NB2 pair association", {
  sandwich <- drmTMB:::drm_pair_nbinom2_nbinom2_sandwich
  fit <- w24b_nb2_association()
  expect_error(sandwich(list(), list(), unclass(fit)), "ordinary-NB2 x ordinary-NB2")
  fit$components$pair_class <- "gaussian_nbinom2"
  expect_error(sandwich(list(), list(), fit), "ordinary-NB2 x ordinary-NB2")
})

test_that("NB2 sandwich stops before margin validation for unresolved status", {
  for (status in list(
    NULL, character(), NA_character_, c("interior", "interior"),
    "failed", factor("interior")
  )) {
    out <- drmTMB:::drm_pair_nbinom2_nbinom2_sandwich(
      list(), list(), w24b_nb2_association(status)
    )
    expect_identical(out$status, "unavailable")
    expect_identical(out$reason, "association_unresolved")
  }
})

test_that("NB2 sandwich validates every derivative and assembly setting", {
  run <- function(control) {
    drmTMB:::drm_pair_nbinom2_nbinom2_sandwich(
      list(), list(), w24b_nb2_association(), control
    )
  }
  expect_error(run(1), "control.*list", class = "rlang_error")
  defaults <- drmTMB:::drm_pair_sandwich_control()
  for (field in names(defaults)) {
    for (bad in list(NULL, numeric(), -1, NA_real_, Inf, "1", TRUE, 1:2, matrix(1))) {
      control <- defaults
      control[[field]] <- bad
      expect_error(run(control), field, class = "rlang_error")
    }
  }
  for (field in c("step", "rcond_min")) {
    control <- defaults
    control[[field]] <- 0
    expect_error(run(control), field, class = "rlang_error")
  }

  # Zero tolerances pass control validation and reach the empty margin.
  control <- defaults
  control$derivative_relative_tolerance <- 0
  control$derivative_absolute_tolerance <- 0
  control$symmetry_tolerance <- 0
  expect_error(run(control), "left ordinary-NB2 margin", class = "rlang_error")
})

# Reuse the general NB2 sandwich test's seeded margins once for all design cases.
w24b_nb2_fixture <- function(n = 44L, eta = 0.3, seed = 20260725L) {
  set.seed(seed)
  x <- seq(-1, 1, length.out = n)
  z_l <- stats::rnorm(n)
  z_r <- eta * z_l + sqrt(1 - eta^2) * stats::rnorm(n)
  mu_l <- exp(0.25 + 0.35 * x)
  sigma_l <- exp(-0.15 + 0.12 * x)
  mu_r <- exp(0.4 - 0.25 * x)
  sigma_r <- exp(-0.25 - 0.1 * x)
  dat <- data.frame(
    x = x,
    y_l = drmTMB:::drm_pair_nbinom2_quantile_from_normal(z_l, mu_l, sigma_l),
    y_r = drmTMB:::drm_pair_nbinom2_quantile_from_normal(z_r, mu_r, sigma_r)
  )
  fit_l <- drmTMB(bf(mu = y_l ~ x, sigma = ~x), nbinom2(), dat)
  fit_r <- drmTMB(bf(mu = y_r ~ x, sigma = ~x), nbinom2(), dat)
  list(
    fit_l = fit_l,
    fit_r = fit_r,
    association_fit = associate_pairs(
      fit_l, fit_r, kernel = latent_normal(), association = ~1
    )
  )
}

test_that("NB2 sandwich distinguishes valid, empty and non-finite designs", {
  fixture <- w24b_nb2_fixture()
  sandwich <- drmTMB:::drm_pair_nbinom2_nbinom2_sandwich
  left <- fixture$fit_l
  right <- fixture$fit_r
  fit <- fixture$association_fit
  expect_identical(sandwich(left, right, fit)$status, "ok")

  empty <- fit
  empty$status <- "near_boundary"
  empty$association_design$matrix <- fit$association_design$matrix[0, , drop = FALSE]
  out <- sandwich(left, right, empty)
  expect_identical(out$status, "unavailable")
  expect_identical(out$reason, "empty_design")

  expect_bad_predictor <- function(out) {
    expect_identical(out$status, "unavailable")
    expect_identical(out$reason, "non_finite_linear_predictor")
  }
  for (value in c(NA_real_, NaN, Inf, -Inf)) {
    bad <- fit
    bad$association_coefficients[1L] <- value
    expect_bad_predictor(sandwich(left, right, bad))
  }

  # Finite intercepts of +/-1000 overflow or underflow on the response scale.
  for (parameter in c("mu", "sigma")) {
    for (value in c(NA_real_, Inf, -Inf, 1000, -1000)) {
      bad_left <- left
      bad_left$coefficients[[parameter]][1L] <- value
      expect_bad_predictor(sandwich(bad_left, right, fit))
      bad_right <- right
      bad_right$coefficients[[parameter]][1L] <- value
      expect_bad_predictor(sandwich(left, bad_right, fit))
    }
  }
})
