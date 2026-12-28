# tests/testthat/test-check-drm-biv-re-sd.R
#
# Bivariate mean random-effect SDs are stored under sdpars$mu with names
# such as mu1:... and mu2:.... The random_effect_sd_boundary row must
# divide each identity-link location SD by the SD of its own response
# (drmTMB #2211).

biv_re_sd_data <- function() {
  set.seed(2211)
  n_group <- 24L
  n_each <- 9L
  taxon <- factor(rep(seq_len(n_group), each = n_each))
  x <- stats::rnorm(length(taxon))
  z1 <- stats::rnorm(n_group, sd = 1.4)
  z2 <- 0.55 * z1 + stats::rnorm(n_group, sd = 0.7)
  data.frame(
    taxon = taxon,
    x = x,
    height = 12 + 0.8 * x + z1[taxon] + stats::rnorm(length(taxon), sd = 0.9),
    mass = 0.4 + 0.05 * x + 0.08 * z2[taxon] + stats::rnorm(length(taxon), sd = 0.05)
  )
}

biv_re_sd_fit <- function(dat) {
  drmTMB::drmTMB(
    drmTMB::bf(
      mu1 = height ~ x + (1 | joint | taxon),
      mu2 = mass ~ x + (1 | joint | taxon)
    ),
    family = drmTMB::biv_gaussian(),
    data = dat
  )
}

biv_re_sd_row <- function(fit, sd_boundary = 1) {
  chk <- drmTMB::check_drm(fit, sd_boundary = sd_boundary)
  chk[chk$check == "random_effect_sd_boundary", , drop = FALSE]
}

biv_re_sd_min_ratio <- function(fit) {
  sd_mu <- fit$sdpars$mu
  mu1 <- startsWith(names(sd_mu), "mu1:")
  mu2 <- startsWith(names(sd_mu), "mu2:")
  min(
    sd_mu[mu1] / stats::sd(fit$model$y1),
    sd_mu[mu2] / stats::sd(fit$model$y2)
  )
}

test_that("bivariate mean RE SDs use each response SD in check_drm()", {
  skip_on_cran()

  dat <- biv_re_sd_data()
  fit <- biv_re_sd_fit(dat)
  expect_true(any(startsWith(names(fit$sdpars$mu), "mu1:")))
  expect_true(any(startsWith(names(fit$sdpars$mu), "mu2:")))
  expect_false(isTRUE(all.equal(stats::sd(dat$height), stats::sd(dat$mass))))

  # Set stored SDs from the two response SDs so the smaller ratio is on mu2
  # and both ratios sit below sd_boundary = 1. This isolates the check from
  # optimizer noise.
  sd_y1 <- stats::sd(fit$model$y1)
  sd_y2 <- stats::sd(fit$model$y2)
  fit$sdpars$mu[startsWith(names(fit$sdpars$mu), "mu1:")] <- 0.95 * sd_y1
  fit$sdpars$mu[startsWith(names(fit$sdpars$mu), "mu2:")] <- 0.83 * sd_y2

  expected_min <- biv_re_sd_min_ratio(fit)
  expect_equal(expected_min, 0.83, tolerance = 1e-12)

  row <- biv_re_sd_row(fit)
  expect_identical(row$status, "warning")
  expect_equal(
    as.numeric(sub("^min=([^;]+);.*$", "\\1", row$value)),
    expected_min,
    tolerance = 5e-4
  )

  # Convert the second response and its fitted SD to a unit 10,000 times
  # smaller, without refitting. The reported minimum ratio must stay 0.83.
  scaled <- fit
  mu2 <- startsWith(names(scaled$sdpars$mu), "mu2:")
  scaled$model$y2 <- scaled$model$y2 * 10000
  scaled$sdpars$mu[mu2] <- scaled$sdpars$mu[mu2] * 10000
  scaled_row <- biv_re_sd_row(scaled)
  expect_identical(scaled_row$status, row$status)
  expect_equal(
    as.numeric(sub("^min=([^;]+);.*$", "\\1", scaled_row$value)),
    expected_min,
    tolerance = 5e-4
  )
  expect_equal(biv_re_sd_min_ratio(scaled), expected_min, tolerance = 1e-12)
})

test_that("the outer sdpars key mu is not the bivariate location reference scale", {
  skip_on_cran()

  dat <- biv_re_sd_data()
  fit <- biv_re_sd_fit(dat)
  expect_identical(drmTMB:::drm_re_sd_reference_scale(fit, "mu"), 1)
  expect_equal(
    drmTMB:::drm_re_sd_reference_scale(fit, "mu1"),
    stats::sd(fit$model$y1)
  )
  expect_equal(
    drmTMB:::drm_re_sd_reference_scale(fit, "mu2"),
    stats::sd(fit$model$y2)
  )
  expect_identical(
    drmTMB:::drm_re_sd_axis_dpar("mu1:(1 | joint | taxon)", "mu"),
    "mu1"
  )
  expect_identical(
    drmTMB:::drm_re_sd_axis_dpar("mu2:(1 | joint | taxon)", "mu"),
    "mu2"
  )
  expect_identical(drmTMB:::drm_re_sd_axis_dpar("(1 | taxon)", "mu"), "mu")
})
