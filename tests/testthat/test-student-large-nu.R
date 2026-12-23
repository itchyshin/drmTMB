# #1462: the univariate Student log-density used lgamma((nu+1)/2) - lgamma(nu/2)
# and log(1 + z^2/nu). Both cancel as nu -> Inf, so the compiled logLik can
# sit above the Gaussian maximum. The stable form must match stats::dt() and
# keep the gradient and Hessian finite at that edge. No Julia.

student_large_nu_data <- function(seed = 20286929, n = 80) {
  set.seed(seed)
  x <- stats::rnorm(n)
  data.frame(
    y = 1 + 0.5 * x + exp(-0.4) * stats::rnorm(n),
    x = x
  )
}

student_large_nu_par <- function(fit, beta_mu, log_sigma, eta_nu) {
  par <- fit$obj$par
  par[names(par) == "beta_mu"] <- beta_mu
  par[names(par) == "beta_sigma"] <- log_sigma
  par[names(par) == "beta_nu"] <- eta_nu
  par
}

test_that("student density at huge nu matches dt() and stays finite in the Hessian (#1462)", {
  skip_on_cran()
  dat <- student_large_nu_data()
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1, nu ~ 1),
    family = student(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  beta_mu <- unname(stats::coef(stats::lm(y ~ x, dat)))
  mu <- as.numeric(cbind(1, dat$x) %*% beta_mu)
  sigma <- sqrt(mean((dat$y - mu)^2))
  ll_gauss <- sum(stats::dnorm(dat$y, mu, sigma, log = TRUE))
  z <- (dat$y - mu) / sigma

  # Below the Stirling switch (nu = 1e4) the lgamma branch must still match dt().
  # Above it, including the eta_nu ~ 57 region from #1462, the series must too.
  for (eta_nu in c(log(8), 10, log(1e4 - 2), 20, 40, 55)) {
    nu <- 2 + exp(eta_nu)
    par <- student_large_nu_par(fit, beta_mu, log(sigma), eta_nu)
    ll <- -fit$obj$fn(par)
    ref <- sum(stats::dt(z, df = nu, log = TRUE) - log(sigma))
    expect_equal(ll, ref, tolerance = 1e-6, info = paste("eta_nu", eta_nu))
    # A finite-nu Student density can sit slightly above the Gaussian density
    # at the same sigma, because the peak is sharper. The #1462 failure was an
    # excess of order 1e11 once nu was huge. Past nu = 1e6 that excess has to
    # stay tiny as the density approaches the Gaussian limit.
    if (nu >= 1e6) {
      expect_lt(ll - ll_gauss, 1e-4, label = paste("excess", eta_nu))
    }
    grad <- as.numeric(fit$obj$gr(par))
    hess <- fit$obj$he(par)
    expect_true(all(is.finite(grad)), info = paste("gradient", eta_nu))
    expect_true(all(is.finite(hess)), info = paste("Hessian", eta_nu))
  }
})

test_that("a Student fit of Gaussian data does not report a logLik above the Gaussian maximum (#1462)", {
  skip_on_cran()
  dat <- student_large_nu_data()
  gauss <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  stud <- suppressWarnings(drmTMB(
    bf(y ~ x, sigma ~ 1, nu ~ 1),
    family = student(),
    data = dat,
    control = drm_control(se = FALSE)
  ))
  # An extra shape parameter can improve the likelihood by a fraction of a
  # nat on Gaussian data. The broken objective improved it by about 1e11.
  stud_ll <- as.numeric(stats::logLik(stud))
  gauss_ll <- as.numeric(stats::logLik(gauss))
  expect_true(is.finite(stud_ll))
  expect_lt(stud_ll - gauss_ll, 2)
})

# Student nu -> infinity is the Gaussian limit: a boundary, not a degenerate
# fit. No function under test is mocked here.
test_that("a Student fit at the Gaussian limit is boundary, not degenerate", {
  skip_on_cran()
  dat <- student_large_nu_data(seed = 4, n = 200)
  fit <- suppressWarnings(
    drmTMB(bf(y ~ x, sigma ~ 1, nu ~ 1), family = student(), data = dat)
  )
  expect_gt(min(predict(fit, dpar = "nu")), 1e3)
  expect_identical(convergence_status(fit), "boundary")
  expect_false(is_converged(fit))
  expect_identical(
    convergence_info(fit)$boundary_params,
    data.frame(name = "nu", kind = "gaussian_limit")
  )

  # A fit away from the limit keeps its status and has no nu row.
  inside <- drmTMB(
    bf(y ~ x, sigma ~ 1, nu ~ 1),
    family = student(),
    data = student_large_nu_data(seed = 1, n = 200)
  )
  expect_lt(max(predict(inside, dpar = "nu")), 1e3)
  expect_identical(convergence_status(inside), "converged")
  expect_identical(nrow(convergence_info(inside)$boundary_params), 0L)
})

test_that("an aliased design at the Gaussian limit stays degenerate", {
  skip_on_cran()
  dat <- student_large_nu_data(seed = 4, n = 200)
  dat$x2 <- dat$x
  fit <- suppressWarnings(
    drmTMB(bf(y ~ x + x2, sigma ~ 1, nu ~ 1), family = student(), data = dat)
  )
  expect_true(drmTMB:::drm_fixed_effect_rank_deficient(fit))
  expect_true(drmTMB:::drm_student_nu_all_above(predict(fit, dpar = "nu")))
  expect_identical(convergence_status(fit), "degenerate")
  expect_false(drmTMB:::drm_student_gaussian_limit(fit))
})

test_that("nu above the cut in some rows only is not the Gaussian limit", {
  skip_on_cran()
  expect_identical(drmTMB:::drm_student_nu_infinity, 1e3)
  all_above <- drmTMB:::drm_student_nu_all_above
  expect_true(all_above(c(1001, 5e8, Inf)))
  expect_false(all_above(c(rep(5, 1000), 1001)))
  expect_false(all_above(c(1000, 1001)))
  expect_false(all_above(c(NA_real_, NA_real_)))
  expect_false(all_above(numeric()))

  # nu ~ x with heavy tails at low x and Gaussian tails at high x: the rows
  # below the cut identify the nu coefficients, so the fit stays converged.
  set.seed(4)
  n <- 600
  x <- stats::runif(n, -1, 1.5)
  dat <- data.frame(y = stats::rt(n, df = 2 + exp(1 + 5 * x)), x = x)
  fit <- suppressWarnings(
    drmTMB(bf(y ~ 1, sigma ~ 1, nu ~ x), family = student(), data = dat)
  )
  nu <- predict(fit, dpar = "nu")
  expect_gt(sum(nu > 1e3), 0L)
  expect_gt(sum(nu <= 1e3), 0L)
  expect_identical(convergence_status(fit), "converged")
  expect_identical(nrow(convergence_info(fit)$boundary_params), 0L)
})
