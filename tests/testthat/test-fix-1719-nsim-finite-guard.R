nsim_invalid <- c(Inf, NaN, NA)

minimal_gaussian_fit <- function() {
  dat <- data.frame(y = c(0.2, 0.5, 1.1, 1.4), x = c(-1, 0, 1, 2))
  drmTMB(bf(y ~ x, sigma ~ 1), data = dat, family = gaussian())
}

minimal_pair_association <- function() {
  structure(list(
    status = "interior",
    eta_internal = 0.2,
    components = list(
      pair_class = "bernoulli_bernoulli",
      binary_1_p = c(0.2, 0.7),
      binary_2_p = c(0.4, 0.8)
    ),
    response_names = c("y1", "y2")
  ), class = "drm_pair_association")
}

expect_nsim_guard <- function(expr) {
  expect_error(expr, "one positive whole number", class = "rlang_error")
}

test_that("count guard #1719: drm_quantile_residuals rejects non-finite nsim", {
  fit <- minimal_gaussian_fit()
  for (bad in nsim_invalid) {
    expect_nsim_guard(drmTMB:::drm_quantile_residuals(fit, nsim = bad))
  }
})

test_that("count guard #1719: simulate.drm_pair_association rejects non-finite nsim", {
  fit <- minimal_pair_association()
  for (bad in nsim_invalid) {
    expect_nsim_guard(simulate(fit, nsim = bad))
  }
})

test_that("count guard #1719: shared helper accepts whole counts only", {
  for (bad in c(nsim_invalid, 0, 1.5, 1e10)) {
    expect_nsim_guard(drmTMB:::drm_abort_unless_positive_finite_whole(bad))
  }
  expect_identical(drmTMB:::drm_abort_unless_positive_finite_whole(2), 2L)
})

test_that("count guard #1719: Julia routes keep nsim = TRUE and \"2\"", {
  expect_identical(drmTMB:::drm_julia_nsim(TRUE), 1L)
  expect_identical(drmTMB:::drm_julia_nsim("2"), 2L)
  for (bad in list(Inf, NaN, NA, FALSE, "a", "Inf")) {
    expect_nsim_guard(drmTMB:::drm_julia_nsim(bad))
  }
})

# Each call site is reached with a stub fit, so no Julia is needed.
julia_nsim_sites <- list(
  binomial = function(nsim) {
    testthat::local_mocked_bindings(
      drm_julia_gamma_animal_sd_simulation_spec = function(object) NULL,
      drm_julia_nbinom2_animal_sd_slope_simulation_spec = function(object) NULL,
      drm_julia_binomial_sd_simulation_spec = function(object) {
        list(components = list(1))
      },
      .package = "drmTMB"
    )
    stub <- structure(
      list(model = list(model_type = "binomial")),
      class = "drmTMB_julia"
    )
    drmTMB:::simulate.drmTMB_julia(stub, nsim = nsim)
  },
  gamma = function(nsim) {
    drmTMB:::drm_julia_simulate_gamma_animal_sd(
      list(), list(), nsim = nsim, seed = NULL, marginal = TRUE
    )
  },
  nbinom2 = function(nsim) {
    drmTMB:::drm_julia_simulate_nbinom2_animal_sd_slope(
      list(), list(), nsim = nsim, seed = NULL, marginal = TRUE
    )
  }
)

test_that("count guard #1719: each Julia simulate route rejects bad nsim", {
  for (site in julia_nsim_sites) {
    for (bad in list(Inf, NaN, 1e10)) {
      expect_nsim_guard(site(bad))
    }
  }
})

test_that("count guard #1719: each Julia simulate route uses drm_julia_nsim()", {
  testthat::local_mocked_bindings(
    drm_julia_nsim = function(nsim) stop("reached drm_julia_nsim"),
    .package = "drmTMB"
  )
  for (site in julia_nsim_sites) {
    expect_error(site(TRUE), "reached drm_julia_nsim")
  }
})
