# Julia-engine lognormal fitted_distribution() must use native meanlog on
# training rows (refs #2178). DRM.jl stores dpars$mu as the median
# exp(meanlog); the native dpar and the lognormal {d,p,q} closures treat
# mu as meanlog. These fixtures are post-marshalling R payloads, so they
# do not need Julia.
#
# Adapted from the tests proposed for #2178: the bridge now rebuilds meanlog
# from the coefficients, and accepts location offsets for fixed-effect
# lognormal models (#2177).

drm_julia_lognormal_fitted_distribution_fit <- function(
  data,
  formula,
  mu_coef,
  sigma_coef,
  stored_mu,
  stored_sigma
) {
  coef_names <- c(
    paste0("mu_", names(mu_coef)),
    paste0("sigma_", names(sigma_coef))
  )
  coefficients <- c(unname(mu_coef), unname(sigma_coef))
  vcov <- diag(rep(0.01, length(coefficients)))
  dimnames(vcov) <- list(coef_names, coef_names)
  result <- list(
    coef_names = coef_names,
    coefficients = coefficients,
    vcov = vcov,
    loglik = -12.5,
    aic = 33,
    bic = 35,
    df = length(coefficients),
    nobs = nrow(data),
    converged = TRUE,
    fitted = stored_mu,
    residuals = data$y - stored_mu,
    sigma = stored_sigma,
    dpars = list(mu = stored_mu, sigma = stored_sigma),
    corpairs = list()
  )
  drmTMB:::new_drmTMB_julia(
    result = result,
    call = quote(drmTMB(formula, family = lognormal(), data = data, engine = "julia")),
    formula = formula,
    family = lognormal(),
    data = data,
    family_type = "lognormal"
  )
}

test_that("Julia lognormal fitted_distribution() matches newdata = d on training rows", {
  x <- seq(-1, 1, length.out = 8)
  meanlog <- 0.2 + 0.4 * x
  sdlog <- rep(exp(-0.3), length(x))
  dat <- data.frame(y = exp(meanlog), x = x)
  fit <- drm_julia_lognormal_fitted_distribution_fit(
    data = dat,
    formula = bf(y ~ x, sigma ~ 1),
    mu_coef = c("(Intercept)" = 0.2, x = 0.4),
    sigma_coef = c("(Intercept)" = -0.3),
    stored_mu = exp(meanlog),
    stored_sigma = sdlog
  )

  # The stored payload is the median; native mu is meanlog.
  expect_equal(unname(fit$bridge$dpars$mu), exp(meanlog))
  expect_equal(unname(predict(fit, dpar = "mu", type = "response")), meanlog)

  training <- fitted_distribution(fit)
  same_rows <- fitted_distribution(fit, newdata = dat)

  expect_equal(training$params$mu, meanlog)
  expect_equal(same_rows$params$mu, meanlog)
  expect_equal(training$params$mu, same_rows$params$mu)
  expect_equal(training$params$sigma, same_rows$params$sigma)
  expect_equal(training$q(0.5), exp(meanlog))
  expect_equal(same_rows$q(0.5), exp(meanlog))
  expect_equal(training$q(0.5), same_rows$q(0.5))
  expect_equal(training$p(exp(meanlog)), rep(0.5, length(meanlog)))
  expect_equal(same_rows$p(exp(meanlog)), rep(0.5, length(meanlog)))
})

test_that("Julia lognormal fitted_distribution() keeps meanlog when sigma varies", {
  x <- seq(-1, 1, length.out = 8)
  meanlog <- 0.15 + 0.35 * x
  sdlog <- exp(-0.4 + 0.2 * x)
  dat <- data.frame(y = exp(meanlog), x = x)
  fit <- drm_julia_lognormal_fitted_distribution_fit(
    data = dat,
    formula = bf(y ~ x, sigma ~ x),
    mu_coef = c("(Intercept)" = 0.15, x = 0.35),
    sigma_coef = c("(Intercept)" = -0.4, x = 0.2),
    stored_mu = exp(meanlog),
    stored_sigma = sdlog
  )

  training <- fitted_distribution(fit)
  same_rows <- fitted_distribution(fit, newdata = dat)

  expect_equal(training$params$mu, same_rows$params$mu)
  expect_equal(training$params$sigma, sdlog)
  expect_equal(training$params$sigma, same_rows$params$sigma)
  expect_equal(training$q(0.5), same_rows$q(0.5))
  expect_equal(training$q(0.5), exp(meanlog))
})

test_that("Julia lognormal fitted_distribution() keeps an offset on stored and fresh rows", {
  x <- c(-1, 0, 1)
  z <- c(0.1, -0.2, 0.3)
  meanlog <- 0.2 + 0.4 * x + z
  sdlog <- rep(exp(-0.3), length(x))
  dat <- data.frame(y = exp(meanlog), x = x, z = z)
  fit <- drm_julia_lognormal_fitted_distribution_fit(
    data = dat,
    formula = bf(y ~ x + offset(z), sigma ~ 1),
    mu_coef = c("(Intercept)" = 0.2, x = 0.4),
    sigma_coef = c("(Intercept)" = -0.3),
    stored_mu = exp(meanlog),
    stored_sigma = sdlog
  )

  training <- fitted_distribution(fit)
  same_rows <- fitted_distribution(fit, newdata = dat)

  expect_equal(training$params$mu, meanlog)
  expect_equal(same_rows$params$mu, meanlog)
  expect_equal(training$q(0.5), exp(meanlog))
  expect_equal(same_rows$q(0.5), exp(meanlog))
})

# A bare (1 | g) is refused for lognormal on the Julia engine; the admitted
# random-intercept route also has an sd(g) formula. Only the Julia call is
# mocked, so the public admission checks run.
test_that("Julia lognormal sd(g) fitted_distribution() uses meanlog with the group effect at zero", {
  g <- factor(rep(c("a", "b", "c", "d"), each = 2))
  x <- seq(-1, 1, length.out = 8)
  meanlog <- 0.2 + 0.4 * x
  sdlog <- rep(exp(-0.3), length(x))
  # Responses differ by group; the stored median holds the fixed part only.
  dat <- data.frame(y = exp(meanlog + rep(c(-0.5, -0.1, 0.2, 0.4), each = 2)),
                    x = x, g = g)
  testthat::local_mocked_bindings(
    drm_julia_call_bridge = function(formula, family, data, tree, options) {
      coef_names <- c("mu_(Intercept)", "mu_x", "sigma_(Intercept)",
                      "sd_(Intercept)")
      list(
        coef_names = coef_names,
        coefficients = c(0.2, 0.4, -0.3, -1),
        vcov = diag(0.01, 4), loglik = -12.5, nobs = nrow(data),
        converged = TRUE, fitted = exp(meanlog),
        residuals = data$y - exp(meanlog), sigma = sdlog,
        dpars = list(mu = exp(meanlog), sigma = sdlog)
      )
    }
  )
  fit <- function(form) {
    drmTMB(form, family = lognormal(), data = dat, engine = "julia")
  }
  expect_error(fit(bf(y ~ x + (1 | g), sigma ~ 1)), "fixed-effect")
  jul <- fit(bf(y ~ x + (1 | g), sigma ~ 1, sd(g) ~ 1))

  training <- fitted_distribution(jul)
  same_rows <- fitted_distribution(jul, newdata = dat)

  expect_equal(training$params$mu, meanlog)
  expect_equal(same_rows$params$mu, meanlog)
  expect_equal(training$params$sigma, sdlog)
  expect_equal(same_rows$params$sigma, sdlog)
  expect_equal(training$q(0.5), exp(meanlog))
  expect_equal(same_rows$q(0.5), exp(meanlog))
  expect_equal(training$p(exp(meanlog)), rep(0.5, length(meanlog)))
})
