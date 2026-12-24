# Standard errors must not depend on the units or the origin of a predictor.
# The outer Hessian used to be taken with an absolute finite-difference step
# of 1e-3 per coefficient, which is far too long for the coefficient of a
# predictor in large units. The estimates and the log-likelihood were right,
# the status read "converged", and the standard errors were wrong.

se_of <- function(fit, name) {
  sqrt(diag(stats::vcov(fit)))[[name]]
}

test_that("step factors follow the design columns and leave ordinary columns alone", {
  x_mu <- cbind(1, c(-2, 3, 9.5), c(100, -365, 20), c(0.01, -0.05, 0.02), 0)
  obj <- list(
    par = c(beta_mu = 0, beta_mu = 0, beta_mu = 0, beta_mu = 0, beta_mu = 0,
            beta_sigma = 0, log_sd_mu = 0),
    env = list(
      data = list(X_mu = x_mu, X_sigma = matrix(1, 3, 1), X_nu = matrix(5e4, 1, 1)),
      map = list()
    )
  )
  expect_equal(
    drm_hessian_step_scale(obj),
    c(1, 1, 1 / 365, 1 / 0.05, 1, 1, 1)
  )

  # Fixed and tied coefficients: one factor per free parameter.
  obj$par <- c(beta_mu = 0, beta_mu = 0, beta_sigma = 0)
  obj$env$map <- list(beta_mu = factor(c(1, NA, 2, 2, NA)))
  expect_equal(drm_hessian_step_scale(obj), c(1, 1 / 365, 1))

  # A sparse design, with the dense slot holding a 1 x 1 placeholder.
  obj$par <- c(beta_mu = 0, beta_mu = 0, beta_mu = 0, beta_mu = 0, beta_mu = 0)
  obj$env$map <- list()
  obj$env$data <- list(
    X_mu = matrix(0, 1, 1),
    X_mu_sparse = Matrix::Matrix(x_mu, sparse = TRUE)
  )
  expect_equal(drm_hessian_step_scale(obj), c(1, 1, 1 / 365, 1 / 0.05, 1))
  obj$env$data <- list(X_mu = x_mu, X_sigma = matrix(1, 3, 1))

  # A block that does not match its design keeps the default step.
  obj$par <- c(beta_mu = 0, beta_mu = 0, beta_mu = 0, beta_sigma = 0)
  obj$env$map <- list()
  expect_equal(drm_hessian_step_scale(obj), rep(1, 4))
})

test_that("sd() coefficients take the step of their own design, also after an offset", {
  x_sd <- cbind(1, c(100, 300))
  x_phylo <- cbind(1, c(2000, 2500), c(0.5, 1))
  obj <- list(
    par = stats::setNames(rep(0, 5), rep("beta_sd_mu", 5)),
    env = list(
      data = list(
        X_sd_mu = x_sd, has_sd_mu_model = 1L,
        X_sd_phylo = x_phylo, has_sd_phylo_model = 1L, sd_phylo_beta_offset = 2L,
        X_sd_phylo2 = matrix(0, 1, 1), has_sd_phylo2_model = 0L,
        sd_phylo2_beta_offset = 0L
      ),
      map = list()
    )
  )
  expect_equal(drm_hessian_step_scale(obj), c(1, 1 / 300, 1, 1 / 2500, 1))

  # A phylogenetic sd() design alone: X_sd_mu is a placeholder.
  obj$par <- stats::setNames(rep(0, 3), rep("beta_sd_mu", 3))
  obj$env$data$X_sd_mu <- matrix(0, 1, 1)
  obj$env$data$has_sd_mu_model <- 0L
  obj$env$data$sd_phylo_beta_offset <- 0L
  expect_equal(drm_hessian_step_scale(obj), c(1, 1 / 2500, 1))

  # A design that does not fit in the vector is left alone.
  obj$par <- stats::setNames(rep(0, 2), rep("beta_sd_mu", 2))
  expect_equal(drm_hessian_step_scale(obj), c(1, 1))
})

test_that("a count model with a centred time stamp has the SE of the standardised fit", {
  set.seed(4101)
  n <- 300
  stamp <- 1.7e9 + round(stats::runif(n, 0, 86400))
  z <- as.numeric(scale(stamp))
  dat <- data.frame(
    y = stats::rpois(n, exp(1 + 0.4 * z)),
    x = stamp - mean(stamp),
    z = z
  )
  fit_x <- drmTMB(bf(y ~ x), family = stats::poisson(), data = dat)
  fit_z <- drmTMB(bf(y ~ z), family = stats::poisson(), data = dat)

  expect_equal(as.numeric(logLik(fit_x)), as.numeric(logLik(fit_z)), tolerance = 1e-8)
  expect_identical(convergence_status(fit_x), "converged")
  expect_equal(
    se_of(fit_x, "mu:x") * stats::sd(dat$x),
    se_of(fit_z, "mu:z"),
    tolerance = 1e-4
  )
  expect_equal(se_of(fit_x, "mu:(Intercept)"), se_of(fit_z, "mu:(Intercept)"), tolerance = 1e-4)

  # Against the exact (automatic-differentiation) Hessian of the same fit.
  exact <- sqrt(diag(solve(fit_x$obj$he(fit_x$opt$par))))
  expect_equal(unname(sqrt(diag(fit_x$sdr$cov.fixed))), unname(exact), tolerance = 1e-4)
})

test_that("a day number in the sigma formula has the SE of the standardised fit", {
  set.seed(4102)
  n <- 300
  g <- factor(rep(seq_len(20), length.out = n))
  day <- as.numeric(sample(1:365, n, replace = TRUE))
  z <- as.numeric(scale(day))
  dat <- data.frame(
    y = stats::rnorm(n, 0.5 + stats::rnorm(20, 0, 0.5)[g], exp(-0.5 + 0.3 * z)),
    day = day,
    z = z,
    g = g
  )
  for (reml in c(FALSE, TRUE)) {
    fit_x <- drmTMB(bf(y ~ 1 + (1 | g), sigma ~ day), data = dat, REML = reml)
    fit_z <- drmTMB(bf(y ~ 1 + (1 | g), sigma ~ z), data = dat, REML = reml)
    expect_identical(convergence_status(fit_x), "converged")
    expect_equal(
      as.numeric(logLik(fit_x)), as.numeric(logLik(fit_z)),
      tolerance = 1e-8
    )
    expect_equal(
      se_of(fit_x, "sigma:day") * stats::sd(dat$day),
      se_of(fit_z, "sigma:z"),
      tolerance = 1e-4
    )
  }
})

test_that("condition_mu_fe = TRUE also gets the sigma coefficient right", {
  set.seed(4105)
  n <- 300
  day <- as.numeric(sample(1:365, n, replace = TRUE))
  z <- as.numeric(scale(day))
  log_sigma <- -0.5 + 0.3 * z
  dat <- data.frame(
    y = stats::rgamma(n, shape = exp(-2 * log_sigma), scale = exp(0.5 + 2 * log_sigma)),
    day = day,
    z = z
  )
  fit_x <- drmTMB(
    bf(y ~ day, sigma ~ day),
    family = stats::Gamma(link = "log"), data = dat,
    control = drm_control(condition_mu_fe = TRUE)
  )
  fit_z <- drmTMB(bf(y ~ z, sigma ~ z), family = stats::Gamma(link = "log"), data = dat)
  expect_equal(
    se_of(fit_x, "sigma:day") * stats::sd(dat$day),
    se_of(fit_z, "sigma:z"),
    tolerance = 1e-4
  )
})

test_that("a predictor in very large units with a random effect has the right SE", {
  set.seed(4103)
  n <- 300
  g <- factor(rep(seq_len(20), length.out = n))
  year <- sample(c(2023, 2024), n, replace = TRUE)
  z <- as.numeric(scale(year))
  eta <- -0.5 + stats::rnorm(20, 0, 0.5)[g] + 0.4 * z
  succ <- stats::rbinom(n, 10, stats::plogis(eta))
  dat <- data.frame(
    succ = succ,
    fail = 10 - succ,
    x = (year - mean(year)) * 1e6,
    z = z,
    g = g
  )
  fit_x <- drmTMB(bf(cbind(succ, fail) ~ x + (1 | g)), family = stats::binomial(), data = dat)
  fit_z <- drmTMB(bf(cbind(succ, fail) ~ z + (1 | g)), family = stats::binomial(), data = dat)
  expect_equal(as.numeric(logLik(fit_x)), as.numeric(logLik(fit_z)), tolerance = 1e-7)
  expect_equal(
    se_of(fit_x, "mu:x") * stats::sd(dat$x),
    se_of(fit_z, "mu:z"),
    tolerance = 1e-4
  )
})

test_that("a fit whose design columns are of ordinary size is left exactly as it was", {
  set.seed(4104)
  n <- 200
  dat <- data.frame(x = stats::rnorm(n), w = stats::runif(n, 0, 10))
  dat$y <- stats::rgamma(
    n,
    shape = exp(0.6 - 0.1 * dat$w),
    rate = exp(0.6 - 0.1 * dat$w) / exp(1 + 0.5 * dat$x)
  )
  fit <- drmTMB(bf(y ~ x, sigma ~ w), family = stats::Gamma(link = "log"), data = dat)
  expect_true(all(drm_hessian_step_scale(fit$obj) == 1))
  reference <- solve(stats::optimHess(fit$opt$par, fit$obj$fn, fit$obj$gr))
  expect_equal(unname(fit$sdr$cov.fixed), unname(reference), tolerance = 1e-12)
})
