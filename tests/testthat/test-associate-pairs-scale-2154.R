# Regression tests for issue #2154:
# Association estimates and sandwich standard errors from associate_pairs()
# must remain invariant to positive rescaling of the Gaussian response.

test_that("Gaussian x binary associate_pairs() SEs are invariant across Gaussian response scales (#2154)", {
  set.seed(20260725)
  n <- 96L
  x <- seq(-1, 1, length.out = n)
  eta_true <- 0.35
  gaussian_sigma <- 0.75
  z_g <- stats::rnorm(n)
  z_b <- eta_true * z_g + sqrt(1 - eta_true^2) * stats::rnorm(n)
  binary_p <- stats::plogis(-0.2 + 0.35 * x)
  base_dat <- data.frame(
    x = x,
    gaussian_y = 0.3 + 0.5 * x + gaussian_sigma * z_g,
    binary_y = as.integer(z_b > stats::qnorm(binary_p, lower.tail = FALSE))
  )

  fit_scaled <- function(scale_factor) {
    dat <- base_dat
    dat$gaussian_y <- base_dat$gaussian_y * scale_factor
    gaussian_fit <- drmTMB(
      bf(mu = gaussian_y ~ x, sigma = ~1), gaussian(), dat
    )
    binary_fit <- drmTMB(bf(mu = binary_y ~ x), binomial(), dat)
    association_fit <- associate_pairs(
      gaussian_fit, binary_fit, kernel = latent_normal(), association = ~1
    )
    sandwich <- drmTMB:::drm_pair_gaussian_bernoulli_eta_sandwich(
      gaussian_fit, binary_fit, association_fit
    )
    list(
      association_fit = association_fit,
      sandwich = sandwich
    )
  }

  scales <- c(1e-5, 1e-4, 1e-3, 1, 1e3, 1e5)
  fits <- lapply(scales, fit_scaled)
  names(fits) <- format(scales, scientific = TRUE)
  ref <- fits[[which(scales == 1)]]

  expect_identical(ref$association_fit$status, "interior")
  expect_identical(ref$association_fit$alpha_inference$status, "available")
  expect_identical(ref$sandwich$status, "ok")

  for (idx in seq_along(scales)) {
    s <- scales[[idx]]
    cur <- fits[[idx]]
    assoc <- cur$association_fit
    sw <- cur$sandwich

    expect_identical(assoc$status, "interior")
    expect_identical(assoc$alpha_inference$status, "available")
    expect_false(identical(assoc$alpha_inference$reason, "association_step_unstable"))
    expect_false(identical(assoc$alpha_inference$reason, "bread_or_meat_unstable"))
    expect_identical(sw$status, "ok")

    expect_true(all(is.finite(assoc$alpha_inference$se)))
    expect_true(all(assoc$alpha_inference$se > 0))
    expect_true(all(is.finite(sw$alpha_se)))
    expect_true(all(sw$alpha_se > 0))
    expect_true(all(is.finite(sw$eta_se)))
    expect_true(all(sw$eta_se > 0))

    v <- suppressWarnings(vcov(assoc))
    ci <- suppressWarnings(confint(assoc, type = "eta"))
    expect_true(all(is.finite(v)))
    expect_true(all(is.finite(ci)))

    expect_equal(assoc$eta, ref$association_fit$eta, tolerance = 1e-5)
    expect_equal(
      unname(assoc$association_coefficients),
      unname(ref$association_fit$association_coefficients),
      tolerance = 1e-5
    )
    expect_equal(
      unname(assoc$alpha_inference$se),
      unname(ref$association_fit$alpha_inference$se),
      tolerance = 1e-4
    )
    expect_equal(
      unname(sw$alpha_se),
      unname(ref$sandwich$alpha_se),
      tolerance = 1e-4
    )
    expect_equal(
      sw$eta_se[[1L]],
      ref$sandwich$eta_se[[1L]],
      tolerance = 1e-4
    )
    expect_equal(
      unname(diag(sw$covariance)[1:2]) / (s^2),
      unname(diag(ref$sandwich$covariance)[1:2]),
      tolerance = 1e-4
    )
  }
})

test_that("Gaussian x nbinom2 associate_pairs() SEs are invariant across Gaussian response scales (#2154)", {
  set.seed(20260725)
  n <- 132L
  x <- seq(-1, 1, length.out = n)
  eta_true <- 0.32
  z_g <- stats::rnorm(n)
  z_n <- eta_true * z_g + sqrt(1 - eta_true^2) * stats::rnorm(n)
  gaussian_sigma <- exp(-0.1 + 0.1 * x)
  nbinom2_mu <- exp(0.35 + 0.25 * x)
  nbinom2_sigma <- exp(-0.45 + 0.08 * x)
  base_dat <- data.frame(
    x = x,
    gaussian_y = 0.2 + 0.45 * x + gaussian_sigma * z_g,
    nbinom2_y = drmTMB:::drm_pair_nbinom2_quantile_from_normal(
      z_n, nbinom2_mu, nbinom2_sigma
    )
  )

  fit_scaled <- function(scale_factor) {
    dat <- base_dat
    dat$gaussian_y <- base_dat$gaussian_y * scale_factor
    gaussian_fit <- drmTMB(
      bf(mu = gaussian_y ~ x, sigma = ~x), gaussian(), dat
    )
    nbinom2_fit <- drmTMB(
      bf(mu = nbinom2_y ~ x, sigma = ~x), nbinom2(), dat
    )
    association_fit <- associate_pairs(
      gaussian_fit, nbinom2_fit, kernel = latent_normal(), association = ~1
    )
    sandwich <- drmTMB:::drm_pair_gaussian_nbinom2_eta_sandwich(
      gaussian_fit, nbinom2_fit, association_fit
    )
    list(
      association_fit = association_fit,
      sandwich = sandwich
    )
  }

  scales <- c(1e-5, 1e-3, 1, 1e5)
  fits <- lapply(scales, fit_scaled)
  ref <- fits[[which(scales == 1)]]

  expect_identical(ref$association_fit$status, "interior")
  expect_identical(ref$association_fit$alpha_inference$status, "available")
  expect_identical(ref$sandwich$status, "ok")

  for (idx in seq_along(scales)) {
    cur <- fits[[idx]]
    assoc <- cur$association_fit
    sw <- cur$sandwich

    expect_identical(assoc$status, "interior")
    expect_identical(assoc$alpha_inference$status, "available")
    expect_identical(sw$status, "ok")
    expect_true(all(is.finite(assoc$alpha_inference$se)))
    expect_true(all(assoc$alpha_inference$se > 0))
    expect_equal(assoc$eta, ref$association_fit$eta, tolerance = 1e-5)
    expect_equal(
      unname(assoc$alpha_inference$se),
      unname(ref$association_fit$alpha_inference$se),
      tolerance = 1e-4
    )
    expect_equal(
      sw$eta_se[[1L]],
      ref$sandwich$eta_se[[1L]],
      tolerance = 1e-4
    )
  }
})
