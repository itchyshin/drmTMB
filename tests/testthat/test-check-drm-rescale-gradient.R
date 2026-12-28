# check_drm()'s fixed_gradient row must not depend on the units of y (#2231).

rescale_gradient_fit <- function(family, seed, scale) {
  set.seed(seed)
  g <- factor(sprintf("g%02d", rep(1:20, each = 15)))
  x <- stats::rnorm(300)
  if (identical(family, "gaussian")) {
    u <- stats::rnorm(20, 0, 0.6)[as.integer(g)]
    y <- stats::rnorm(300, 1.5 + 0.8 * x + u, exp(-0.4 + 0.35 * x))
  } else {
    u <- stats::rnorm(20, 0, 0.5)[as.integer(g)]
    xi <- 1 + 0.7 * x + u
    om <- exp(-0.4 + 0.25 * x)
    delta <- 2 / sqrt(5)
    y <- xi + om *
      (delta * abs(stats::rnorm(300)) + sqrt(1 - delta^2) * stats::rnorm(300))
  }
  dat <- data.frame(y = y * scale, x = x, g = g)
  if (identical(family, "gaussian")) {
    drmTMB(bf(y ~ 1 + x + (1 | g), sigma ~ 1 + x), family = gaussian(), data = dat)
  } else {
    drmTMB(
      bf(y ~ 1 + x + (1 | g), sigma ~ 1 + x, nu ~ 1),
      family = skew_normal(), data = dat
    )
  }
}

fixed_gradient_row <- function(fit) {
  chk <- check_drm(fit)
  chk[chk$check == "fixed_gradient", ]
}

# Move the first location coefficient one standard error off the optimum.
move_off_optimum <- function(fit) {
  i <- which(names(fit$opt$par) == "beta_mu")[[1L]]
  fit$opt$par[[i]] <- fit$opt$par[[i]] + sqrt(fit$sdr$cov.fixed[i, i])
  fit
}

test_that("fixed_gradient passes on a rescaled small-scale Gaussian fit (#2231)", {
  skip_on_cran()
  fit <- rescale_gradient_fit("gaussian", 20261501, 1e-6)
  expect_identical(convergence_status(fit), "converged")
  expect_identical(fixed_gradient_row(fit)$status, "ok")
  expect_true(attr(check_drm(fit), "ok"))
})

test_that("fixed_gradient passes on converged small-scale skew-normal fits (#2231)", {
  skip_on_cran()
  for (seed in c(20261571, 20261572, 20261573)) {
    fit <- rescale_gradient_fit("skew_normal", seed, 1e-4)
    expect_identical(convergence_status(fit), "converged")
    expect_identical(fixed_gradient_row(fit)$status, "ok")
  }
  expect_true(attr(check_drm(fit), "ok"))
})

test_that("fixed_gradient still warns off the optimum at any response scale (#2231)", {
  skip_on_cran()
  cases <- list(
    list("gaussian", 20261501, 1e-6),
    list("gaussian", 20261501, 1),
    list("gaussian", 20261501, 1e6),
    list("skew_normal", 20261573, 1e-4)
  )
  for (case in cases) {
    fit <- move_off_optimum(do.call(rescale_gradient_fit, case))
    expect_identical(fixed_gradient_row(fit)$status, "warning")
  }
})

test_that("a large response scale does not hide an unconverged gradient (#2231)", {
  skip_on_cran()
  fit <- suppressWarnings(rescale_gradient_fit("skew_normal", 20261571, 1e4))
  expect_identical(convergence_status(fit), "not_converged")
  expect_identical(fixed_gradient_row(fit)$status, "warning")
})

test_that("fixed_gradient handles each location of a bivariate fit (#2231)", {
  skip_on_cran()
  set.seed(20261228)
  x <- stats::rnorm(200)
  dat <- data.frame(
    y1 = (1 + 0.5 * x + stats::rnorm(200)) * 1e-6,
    y2 = 2 - 0.3 * x + stats::rnorm(200),
    x = x
  )
  fit <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
    family = biv_gaussian(), data = dat
  )
  expect_identical(convergence_status(fit), "converged")
  expect_identical(fixed_gradient_row(fit)$status, "ok")
  for (block in c("beta_mu1", "beta_mu2")) {
    off <- fit
    i <- which(names(off$opt$par) == block)[[1L]]
    off$opt$par[[i]] <- off$opt$par[[i]] + sqrt(off$sdr$cov.fixed[i, i])
    expect_identical(fixed_gradient_row(off)$status, "warning")
  }
})
