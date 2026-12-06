# tests/testthat/test-conv-boundary-unitfree.R

conv_boundary_gaussian_data <- function() {
  set.seed(1753)
  g <- factor(rep(seq_len(8L), each = 5L))
  group_mean <- rep(seq(-1.4, 1.4, length.out = 8L), each = 5L)
  data.frame(y = group_mean + stats::rnorm(length(g), sd = 0.35), g = g)
}

conv_boundary_gaussian_fit <- function(dat) {
  drmTMB::drmTMB(drmTMB::bf(y ~ 1 + (1 | g), sigma ~ 1), data = dat)
}

test_that("independent Gaussian refits agree on both sides of the SD cut", {
  skip_on_cran()

  dat <- conv_boundary_gaussian_data()
  fit <- conv_boundary_gaussian_fit(dat)
  multiplier <- 1000
  scaled_dat <- transform(dat, y = multiplier * y)
  scaled_fit <- conv_boundary_gaussian_fit(scaled_dat)
  expect_length(fit$sdpars$mu, 1L)
  expect_length(scaled_fit$sdpars$mu, 1L)

  cut <- drmTMB:::drm_twin_re_sd_boundary
  response_sd <- stats::sd(dat$y)
  for (fraction in c(0.95, 1.05)) {
    # Set the stored SDs in response units, independently of the helper under
    # test. This tests the diagnostics, not optimizer precision near zero.
    fit$sdpars$mu[] <- fraction * cut * response_sd
    scaled_fit$sdpars$mu[] <- multiplier * fit$sdpars$mu

    ratio <- fit$sdpars$mu[[1L]] /
      drmTMB:::drm_re_sd_reference_scale(fit, "mu")
    scaled_ratio <- scaled_fit$sdpars$mu[[1L]] /
      drmTMB:::drm_re_sd_reference_scale(scaled_fit, "mu")
    expect_equal(ratio / (fraction * cut), 1, tolerance = 1e-6)
    expect_equal(scaled_ratio / ratio, 1, tolerance = 1e-6)

    info <- drmTMB::convergence_info(fit)
    scaled_info <- drmTMB::convergence_info(scaled_fit)
    expect_identical(scaled_info$convergence_status, info$convergence_status)
    expect_identical(scaled_info$boundary_params, info$boundary_params)

    below_cut <- fraction < 1
    expect_identical(sum(info$boundary_params$kind == "re_sd"), as.integer(below_cut))
    if (below_cut) {
      expect_identical(info$convergence_status, "boundary")
    }

    row <- drmTMB:::check_random_effect_sd_boundary(fit, cut)
    scaled_row <- drmTMB:::check_random_effect_sd_boundary(scaled_fit, cut)
    expect_identical(row$status, if (below_cut) "warning" else "ok")
    expect_identical(scaled_row$status, row$status)
    expect_identical(scaled_row$value, row$value)
  }
})

test_that("the Poisson log-link SD cut does not divide by the count SD", {
  skip_on_cran()

  set.seed(1754)
  g <- factor(rep(seq_len(8L), each = 6L))
  rate <- rep(seq(2, 18, length.out = 8L), each = 6L)
  dat <- data.frame(y = stats::rpois(length(g), lambda = rate), g = g)
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ 1 + (1 | g)),
    data = dat,
    family = stats::poisson(link = "log")
  )
  expect_length(fit$sdpars$mu, 1L)
  expect_identical(drmTMB:::drm_re_sd_reference_scale(fit, "mu"), 1)

  # This SD would warn if it were incorrectly divided by the count SD.
  cut <- drmTMB:::drm_twin_re_sd_boundary
  expect_gt(stats::sd(dat$y), 1.05)
  fit$sdpars$mu[] <- 1.05 * cut
  expect_identical(drmTMB:::check_random_effect_sd_boundary(fit, cut)$status, "ok")
  expect_false("re_sd" %in% drmTMB:::drm_native_boundary_params(fit)$kind)
})

test_that("optimizer and gradient failures take precedence over an SD boundary", {
  skip_on_cran()

  dat <- conv_boundary_gaussian_data()
  fit <- conv_boundary_gaussian_fit(dat)
  regular <- drmTMB::convergence_info(fit)
  expect_identical(regular$convergence_status, "converged")
  expect_length(fit$sdpars$mu, 1L)

  boundary_fit <- fit
  cut <- drmTMB:::drm_twin_re_sd_boundary
  boundary_fit$sdpars$mu[] <- 0.95 * cut * stats::sd(dat$y)
  expect_false(drmTMB:::drm_convergence_at_boundary(fit))
  expect_true(drmTMB:::drm_convergence_at_boundary(boundary_fit))

  # (rec) The excerpts do not identify the stored inputs to the native Newton
  # step or the SE/design screens. Test failure precedence at the supplied
  # parts classifier without guessing or overwriting those fit slots.
  classify <- function(object, optimizer_ok = TRUE, relative_gradient = 0,
                       pd_hessian = regular$pd_hessian) {
    drmTMB:::drm_convergence_status_from_parts(
      optimizer_ok = optimizer_ok,
      relative_gradient = relative_gradient,
      at_boundary = drmTMB:::drm_convergence_at_boundary(object),
      pd_hessian = pd_hessian
    )
  }

  expect_identical(
    classify(boundary_fit, optimizer_ok = FALSE, pd_hessian = FALSE),
    "not_converged"
  )
  expect_identical(
    classify(boundary_fit, relative_gradient = 1e-2),
    "not_converged"
  )
  expect_identical(classify(boundary_fit), "boundary")
  expect_identical(classify(fit, pd_hessian = FALSE), "degenerate")
  expect_identical(classify(fit), "converged")
})
