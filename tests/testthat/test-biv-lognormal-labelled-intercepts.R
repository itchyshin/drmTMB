test_that("labelled bivariate lognormal intercepts match Gaussian fits on logs", {
  set.seed(20261203)
  n_group <- 80L
  grp <- factor(rep(seq_len(n_group), each = 8L))
  n <- length(grp)
  x <- rnorm(n)
  u1 <- rnorm(n_group)
  u2 <- 0.5 * u1 + sqrt(1 - 0.5^2) * rnorm(n_group)
  e1 <- rnorm(n)
  e2 <- -0.3 * e1 + sqrt(1 - 0.3^2) * rnorm(n)
  dat <- data.frame(
    x = x, grp = grp,
    l1 = exp(0.4 + 0.6 * x + 0.8 * u1[grp] + 0.5 * e1),
    l2 = exp(-0.2 - 0.4 * x + 0.6 * u2[grp] + 0.7 * e2)
  )
  formula <- bf(
    mu1 = l1 ~ x + (1 | p | grp),
    mu2 = l2 ~ x + (1 | p | grp),
    sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1
  )
  log_dat <- transform(dat, l1 = log(l1), l2 = log(l2))
  gaussian_fit <- drmTMB(formula, family = biv_gaussian(), data = log_dat)
  lognormal_fit <- drmTMB(formula, family = biv_lognormal(), data = dat)

  expect_identical(convergence_status(gaussian_fit), "converged")
  expect_identical(convergence_status(lognormal_fit), "converged")
  jacobian <- -sum(log_dat$l1 + log_dat$l2)
  expect_lt(abs(as.numeric(logLik(lognormal_fit) - logLik(gaussian_fit)) - jacobian), 1e-8)
  expect_equal(fixef(lognormal_fit), fixef(gaussian_fit), tolerance = 1e-8)
  expect_equal(lognormal_fit$sdpars, gaussian_fit$sdpars, tolerance = 1e-8)
  expect_equal(lognormal_fit$corpars, gaussian_fit$corpars, tolerance = 1e-8)
  expect_equal(rho12(lognormal_fit), rho12(gaussian_fit), tolerance = 1e-8)
  expect_equal(ranef(lognormal_fit), ranef(gaussian_fit), tolerance = 1e-8)

  expect_named(lognormal_fit$sdpars$mu, c("mu1:(1 | p | grp)", "mu2:(1 | p | grp)"))
  expect_named(lognormal_fit$corpars$mu, "cor(mu1:(Intercept),mu2:(Intercept) | p | grp)")
  expect_lt(max(abs(unname(lognormal_fit$sdpars$mu) - c(0.8, 0.6))), 0.2)
  expect_lt(abs(lognormal_fit$corpars$mu[[1L]] - 0.5), 0.25)
  expect_lt(max(abs(rho12(lognormal_fit) - (-0.3))), 0.15)
  expect_equal(
    fitted(lognormal_fit),
    exp(fitted(gaussian_fit) + cbind(
      predict(gaussian_fit, dpar = "sigma1")^2,
      predict(gaussian_fit, dpar = "sigma2")^2
    ) / 2),
    tolerance = 1e-8
  )
})

test_that("bivariate lognormal random effects are limited to matched location intercepts", {
  dat <- data.frame(l1 = 1:8, l2 = 8:1, x = 1:8, grp = rep(1:4, each = 2))
  unsupported <- list(
    bf(mu1 = l1 ~ (1 | p | grp), mu2 = l2 ~ (1 | q | grp)),
    bf(mu1 = l1 ~ (0 + x | p | grp), mu2 = l2 ~ (0 + x | p | grp)),
    bf(mu1 = l1 ~ 1, mu2 = l2 ~ 1, sigma1 = ~ (1 | p | grp), sigma2 = ~ (1 | p | grp))
  )
  for (formula in unsupported) {
    expect_error(drmTMB(formula, family = biv_lognormal(), data = dat), "fixed-effect")
  }
  formula <- bf(mu1 = l1 ~ (1 | p | grp), mu2 = l2 ~ (1 | p | grp))
  expect_error(
    drmTMB(
      bf(mu1 = l1 ~ (1 | p | grp), mu2 = l2 ~ (1 | p | grp), sigma1 = ~ 0 + x),
      family = biv_lognormal(), data = dat
    ),
    "intercept-only"
  )
  expect_error(
    drmTMB(formula, family = biv_lognormal(), data = dat, engine = "julia"),
    "random-effect"
  )
})

test_that("bivariate lognormal random intercepts refuse partial pairs and REML, and simulate new effects", {
  set.seed(20261223)
  grp <- factor(rep(seq_len(30L), each = 6L))
  n <- length(grp)
  dat <- data.frame(
    grp = grp,
    l1 = exp(rnorm(30L)[grp] + 0.3 * rnorm(n)),
    l2 = exp(rnorm(30L)[grp] + 0.3 * rnorm(n))
  )
  formula <- bf(mu1 = l1 ~ 1 + (1 | p | grp), mu2 = l2 ~ 1 + (1 | p | grp))
  partial <- dat
  partial$l1[[1L]] <- NA
  expect_error(
    drmTMB(formula, family = biv_lognormal(), data = partial,
      missing = miss_control(response = "include")),
    "complete response pairs"
  )
  expect_error(
    drmTMB(formula, family = biv_lognormal(), data = dat, REML = TRUE),
    "REML"
  )

  fit <- drmTMB(formula, family = biv_lognormal(), data = dat)
  expect_identical(nrow(dat), n)
  expect_true(all(lengths(ranef(fit)) > 0L))
  sim <- simulate(fit, nsim = 20, seed = 1)
  expect_identical(nrow(sim), n)
  expect_true(all(unlist(sim) > 0))
  # The default draws new group effects; re.form = NULL keeps the fitted ones.
  spread <- function(sim) {
    means <- sapply(sim[grep("_y1$", names(sim))], function(y) tapply(log(y), dat$grp, mean))
    mean(apply(means, 1L, stats::sd))
  }
  cond <- simulate(fit, nsim = 20, seed = 1, re.form = NULL)
  expect_gt(spread(sim), 3 * spread(cond))
})
