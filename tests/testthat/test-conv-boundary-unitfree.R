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
    expect_identical(info$convergence_status == "boundary", below_cut)

    row <- drmTMB:::check_random_effect_sd_boundary(fit, cut)
    scaled_row <- drmTMB:::check_random_effect_sd_boundary(scaled_fit, cut)
    expect_identical(row$status, if (below_cut) "warning" else "ok")
    expect_identical(scaled_row$status, row$status)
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
  expect_identical(drmTMB::convergence_status(boundary_fit), "boundary")

  failed <- boundary_fit
  failed[["opt"]][["convergence"]] <- 1L
  expect_identical(drmTMB::convergence_status(failed), "not_converged")

  off_stationary <- boundary_fit
  p <- length(off_stationary[["gradient"]])
  off_stationary[["convergence_covariance"]] <- diag(p)
  off_stationary[["gradient"]] <- c(1e-2, rep(0, p - 1L))
  info <- drmTMB::convergence_info(off_stationary)
  expect_identical(info$max_gradient, 1e-2)
  expect_identical(info$convergence_status, "not_converged")

  boundary_fit[["pd_hessian"]] <- FALSE
  expect_identical(drmTMB::convergence_status(boundary_fit), "boundary")
  fit[["pd_hessian"]] <- FALSE
  expect_identical(drmTMB::convergence_status(fit), "degenerate")
})

test_that("bivariate SD reference scales use each response axis (Refs #2211)", {
  set.seed(2211)
  y1 <- stats::rnorm(40, sd = 3.5)
  y2 <- stats::rnorm(40, sd = 0.7)
  expect_gt(stats::sd(y1) / stats::sd(y2), 2)

  biv_mock <- list(
    model = list(model_type = "biv_gaussian", y1 = y1, y2 = y2),
    family = drmTMB::biv_gaussian(),
    sdpars = list(
      mu = c(
        "mu1:(1 | joint | taxon)" = 0.95 * stats::sd(y1),
        "mu2:(1 | joint | taxon)" = 0.80 * stats::sd(y2)
      )
    )
  )
  scales <- drmTMB:::drm_re_sd_reference_scales(
    biv_mock,
    "mu",
    biv_mock$sdpars$mu
  )
  expect_equal(scales, c(stats::sd(y1), stats::sd(y2)))

  # Flat biv_gaussian structured blocks can hold mu1/mu2 and sigma1/sigma2 under
  # sdpars$mu; only mu1 and mu2 divide by their own response SD.
  q4_values <- c(
    "mu1:phylo(1 | species)" = 1.2,
    "mu2:phylo(1 | species)" = 0.4,
    "sigma1:phylo(1 | species)" = 0.2,
    "sigma2:phylo(1 | species)" = 0.3
  )
  expect_equal(
    drmTMB:::drm_re_sd_reference_scales(biv_mock, "mu", q4_values),
    c(stats::sd(y1), stats::sd(y2), 1, 1)
  )

  # biv_lognormal keeps scale 1 for both location axes.
  biv_ln_mock <- list(
    model = list(model_type = "biv_lognormal", y1 = exp(y1), y2 = exp(y2)),
    family = drmTMB::biv_lognormal()
  )
  expect_identical(
    drmTMB:::drm_re_sd_reference_scales(biv_ln_mock, "mu", biv_mock$sdpars$mu),
    c(1, 1)
  )

  # Univariate terms whose own name contains ":" still fall back to outer "mu".
  uni_mock <- list(
    model = list(model_type = "gaussian", y = y1),
    family = stats::gaussian()
  )
  uni_values <- c(
    "phylo_interaction(1 | plant:pollinator)" = 0.5,
    "(1 | a:b)" = 0.4
  )
  expect_equal(
    drmTMB:::drm_re_sd_reference_scales(uni_mock, "mu", uni_values),
    c(stats::sd(y1), stats::sd(y1))
  )
  expect_equal(
    drmTMB:::drm_re_sd_reference_scales(uni_mock, "mu", unname(uni_values)),
    c(stats::sd(y1), stats::sd(y1))
  )

  # Check the exact unit-conversion invariance on a mock with distinct SDs.
  row <- drmTMB:::check_random_effect_sd_boundary(biv_mock, sd_boundary = 1)
  expect_identical(row$status, "warning")
  expect_identical(
    row$value,
    paste0(
      "min=",
      drmTMB:::format_check_number(0.8),
      "; boundary=",
      drmTMB:::format_check_number(1),
      "; term=mu.mu2:(1 | joint | taxon)"
    )
  )

  scaled <- biv_mock
  j <- startsWith(names(scaled$sdpars$mu), "mu2:")
  scaled$model$y2 <- scaled$model$y2 * 10000
  scaled$sdpars$mu[j] <- scaled$sdpars$mu[j] * 10000
  scaled_row <- drmTMB:::check_random_effect_sd_boundary(scaled, sd_boundary = 1)
  expect_identical(scaled_row$status, row$status)
  expect_identical(scaled_row$value, row$value)
  expect_identical(scaled_row$message, row$message)
})

test_that("correlated bivariate Gaussian random_effect_sd_boundary is unit-free per response (Refs #2211)", {
  skip_on_cran()

  set.seed(221102)
  n_groups <- 16L
  n_per_group <- 8L
  taxon <- factor(rep(seq_len(n_groups), each = n_per_group))
  n <- length(taxon)
  x <- stats::rnorm(n)
  u1 <- as.numeric(scale(stats::rnorm(n_groups))) * 2.0
  z2 <- as.numeric(scale(stats::rnorm(n_groups)))
  u2 <- (0.5 * (u1 / 2.0) + sqrt(1 - 0.5^2) * z2) * 0.6
  dat <- data.frame(
    taxon = taxon,
    x = x,
    height = 2 + 0.4 * x + u1[taxon] + stats::rnorm(n, sd = 0.7),
    mass = -1 + 0.2 * x + u2[taxon] + stats::rnorm(n, sd = 0.4)
  )
  expect_gt(stats::sd(dat$height) / stats::sd(dat$mass), 1.5)

  fit <- drmTMB::drmTMB(
    drmTMB::bf(
      mu1 = height ~ x + (1 | joint | taxon),
      mu2 = mass ~ x + (1 | joint | taxon)
    ),
    family = drmTMB::biv_gaussian(),
    data = dat
  )

  expect_identical(names(fit$sdpars), "mu")
  j1 <- startsWith(names(fit$sdpars$mu), "mu1:")
  j2 <- startsWith(names(fit$sdpars$mu), "mu2:")
  expect_identical(sum(j1), 1L)
  expect_identical(sum(j2), 1L)

  sd_row <- function(obj, sd_boundary = 1) {
    d <- drmTMB::check_drm(obj, sd_boundary = sd_boundary)
    d[d$check == "random_effect_sd_boundary", , drop = FALSE]
  }

  ratio1 <- unname(fit$sdpars$mu[j1]) / stats::sd(fit$model$y1)
  ratio2 <- unname(fit$sdpars$mu[j2]) / stats::sd(fit$model$y2)
  expected_min <- min(ratio1, ratio2)
  expected_term <- paste0(
    "mu.",
    names(fit$sdpars$mu)[if (ratio1 <= ratio2) which(j1) else which(j2)]
  )

  base_row <- sd_row(fit, sd_boundary = 1)
  expect_identical(base_row$status, if (expected_min < 1) "warning" else "ok")
  expect_identical(
    base_row$value,
    paste0(
      "min=",
      drmTMB:::format_check_number(expected_min),
      "; boundary=",
      drmTMB:::format_check_number(1),
      "; term=",
      expected_term
    )
  )

  # Convert response 2 to units 10,000x smaller without refitting.
  scaled2 <- fit
  scaled2$model$y2 <- scaled2$model$y2 * 10000
  scaled2$sdpars$mu[j2] <- scaled2$sdpars$mu[j2] * 10000
  scaled2_row <- sd_row(scaled2, sd_boundary = 1)
  expect_identical(scaled2_row$status, base_row$status)
  expect_identical(scaled2_row$value, base_row$value)
  expect_identical(scaled2_row$message, base_row$message)

  # Convert response 1 to units 10,000x larger without refitting.
  scaled1 <- fit
  scaled1$model$y1 <- scaled1$model$y1 * 1e-4
  scaled1$sdpars$mu[j1] <- scaled1$sdpars$mu[j1] * 1e-4
  scaled1_row <- sd_row(scaled1, sd_boundary = 1)
  expect_identical(scaled1_row$status, base_row$status)
  expect_identical(scaled1_row$value, base_row$value)
  expect_identical(scaled1_row$message, base_row$message)

  # Native boundary_params and convergence_status also scale each axis by its
  # own response SD across both sides of the cut.
  cut <- drmTMB:::drm_twin_re_sd_boundary
  for (fraction in c(0.95, 1.05)) {
    probe <- fit
    probe$sdpars$mu[j1] <- 2 * cut * stats::sd(probe$model$y1)
    probe$sdpars$mu[j2] <- fraction * cut * stats::sd(probe$model$y2)

    probe_scaled <- probe
    probe_scaled$model$y2 <- probe_scaled$model$y2 * 10000
    probe_scaled$sdpars$mu[j2] <- probe_scaled$sdpars$mu[j2] * 10000

    below_cut <- fraction < 1
    bp <- drmTMB:::drm_native_boundary_params(probe)
    bp_scaled <- drmTMB:::drm_native_boundary_params(probe_scaled)
    expect_identical(bp_scaled, bp)
    expect_identical(sum(bp$kind == "re_sd"), as.integer(below_cut))
    if (below_cut) {
      expect_identical(bp$name[bp$kind == "re_sd"], names(probe$sdpars$mu)[j2])
    }

    chk_probe <- drmTMB:::check_random_effect_sd_boundary(probe, cut)
    chk_probe_scaled <- drmTMB:::check_random_effect_sd_boundary(probe_scaled, cut)
    expect_identical(chk_probe$status, if (below_cut) "warning" else "ok")
    expect_identical(chk_probe_scaled$status, chk_probe$status)
    expect_identical(chk_probe_scaled$value, chk_probe$value)
  }
})
