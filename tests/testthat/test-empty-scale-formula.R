# A formula without columns, such as `sigma ~ 0`, has no coefficient. The start
# builders used to write a length-one start for it, so `df` counted a parameter
# that does not exist, AIC was 2 too high and the status was always
# "degenerate".

empty_formula_data <- function() {
  set.seed(1)
  n <- 80
  x <- rnorm(n)
  data.frame(
    x = x,
    c = 1 + 0.5 * x + rnorm(n),
    c2 = 0.3 * x + rnorm(n),
    p = exp(0.2 + 0.3 * x + rnorm(n, sd = 0.8)),
    cnt = rnbinom(n, mu = exp(1 + 0.3 * x), size = 1),
    k = rbinom(n, 10, plogis(0.3 * x)),
    g = factor(rep(1:8, 10))
  )
}

test_that("Gaussian sigma ~ 0 counts two parameters and is converged", {
  d <- empty_formula_data()
  fit <- drmTMB(bf(c ~ x, sigma ~ 0), family = gaussian(), data = d)
  expect_identical(names(fit$opt$par), c("beta_mu", "beta_mu"))
  expect_length(coef(fit)$sigma, 0L)
  expect_identical(attr(logLik(fit), "df"), 2L)
  expect_identical(as.character(convergence_status(fit)), "converged")
  # sigma is 1 for every row, so the fit is least squares with unit variance.
  ols <- stats::lm(c ~ x, data = d)
  loglik <- sum(stats::dnorm(d$c, stats::fitted(ols), 1, log = TRUE))
  expect_equal(as.numeric(logLik(fit)), loglik, tolerance = 1e-8)
  expect_equal(AIC(fit), -2 * loglik + 4, tolerance = 1e-8)
  expect_equal(unname(coef(fit)$mu), unname(stats::coef(ols)), tolerance = 1e-6)
  expect_equal(unname(sigma(fit)), rep(1, nrow(d)))
  # Wald standard errors are those of known unit variance.
  expect_equal(
    unname(sqrt(diag(vcov(fit)))),
    unname(sqrt(diag(solve(crossprod(stats::model.matrix(ols)))))),
    tolerance = 1e-6
  )
  expect_identical(rownames(vcov(fit)), c("mu:(Intercept)", "mu:x"))
  expect_identical(nrow(summary(fit)$coefficients), 2L)
  expect_identical(nrow(confint(fit)), 2L)
  checks <- check_drm(fit)
  expect_false(any(checks$status %in% c("warning", "error")))
})

test_that("an empty formula adds no parameter in the other families", {
  skip_on_cran()
  d <- empty_formula_data()
  fits <- list(
    student = list(
      bf(c ~ x, sigma ~ 1, nu ~ 0), student(), c(beta_mu = 2L, beta_sigma = 1L)
    ),
    skew_normal = list(
      bf(c ~ x, sigma ~ 0), skew_normal(), c(beta_mu = 2L, beta_nu = 1L)
    ),
    lognormal = list(bf(p ~ x, sigma ~ 0), lognormal(), c(beta_mu = 2L)),
    gamma = list(bf(p ~ x, sigma ~ 0), Gamma(link = "log"), c(beta_mu = 2L)),
    nbinom2 = list(bf(cnt ~ x, sigma ~ 0), nbinom2(), c(beta_mu = 2L)),
    beta_binomial = list(
      bf(cbind(k, 10 - k) ~ x, sigma ~ 0), beta_binomial(), c(beta_mu = 2L)
    ),
    biv_gaussian = list(
      bf(mu1 = c ~ x, mu2 = c2 ~ x, sigma1 = ~0, sigma2 = ~1, rho12 = ~0),
      biv_gaussian(),
      c(beta_mu1 = 2L, beta_mu2 = 2L, beta_sigma2 = 1L)
    ),
    mean_only = list(bf(c ~ 0, sigma ~ 1), gaussian(), c(beta_sigma = 1L))
  )
  for (name in names(fits)) {
    fit <- drmTMB(fits[[name]][[1L]], family = fits[[name]][[2L]], data = d)
    counts <- c(table(names(fit$opt$par))[names(fits[[name]][[3L]])])
    expect_identical(counts, fits[[name]][[3L]], info = name)
    expect_identical(
      attr(logLik(fit), "df"), sum(fits[[name]][[3L]]), info = name
    )
    expect_identical(
      as.character(convergence_status(fit)), "converged", info = name
    )
    expect_false(any(endsWith(rownames(vcov(fit)), ":")), info = name)
  }
})

test_that("sigma ~ 0 with a random intercept counts the mean and the SD", {
  skip_on_cran()
  d <- empty_formula_data()
  d$c <- d$c + rep(c(-1.5, -1, -0.5, 0, 0, 0.5, 1, 1.5), 10)
  ml <- drmTMB(bf(c ~ x + (1 | g), sigma ~ 0), family = gaussian(), data = d)
  expect_identical(attr(logLik(ml), "df"), 3L)
  expect_identical(as.character(convergence_status(ml)), "converged")
  reml <- drmTMB(
    bf(c ~ x + (1 | g), sigma ~ 0), family = gaussian(), data = d, REML = TRUE
  )
  expect_identical(names(reml$opt$par), "log_sd_mu")
  expect_identical(attr(logLik(reml), "df"), 3L)
})

test_that("a fit without any fixed coefficient can be converged", {
  skip_on_cran()
  d <- empty_formula_data()
  effect <- rep(c(-1.5, -1, -0.5, 0, 0, 0.5, 1, 1.5), 10)
  d$c <- effect + d$c
  d$cnt <- rpois(80, exp(effect))
  d$o <- factor(cut(d$c, 4, labels = FALSE), ordered = TRUE)
  fits <- list(
    gaussian = drmTMB(bf(c ~ 0 + (1 | g), sigma ~ 0), data = d),
    poisson = drmTMB(bf(cnt ~ 0 + (1 | g)), family = poisson(), data = d),
    ordinal = drmTMB(bf(o ~ 0), family = cumulative_logit(), data = d)
  )
  for (name in names(fits)) {
    fit <- fits[[name]]
    expect_identical(nrow(vcov(fit)), 0L, info = name)
    expect_identical(
      as.character(convergence_status(fit)), "converged", info = name
    )
    checks <- check_drm(fit)
    expect_identical(
      checks$status[checks$check == "standard_errors_finite"], "ok", info = name
    )
  }
  # A Hessian that is not positive definite is still degenerate.
  bad <- fits$gaussian
  bad$sdr$pdHess <- FALSE
  expect_identical(as.character(convergence_status(bad)), "degenerate")
})

test_that("a model with nothing to estimate is refused with a next step", {
  d <- empty_formula_data()
  expect_error(
    drmTMB(bf(c ~ 0, sigma ~ 0), family = gaussian(), data = d),
    regexp = "nothing to estimate",
    class = "drmTMB_nothing_to_estimate_error"
  )
  expect_error(
    drmTMB(bf(c ~ x, sigma ~ 0), family = gaussian(), data = d, REML = TRUE),
    regexp = "REML = FALSE",
    class = "drmTMB_nothing_to_estimate_error"
  )
})
