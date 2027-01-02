# Julia-engine lognormal fitted_distribution() must use native meanlog on
# training rows (refs #2178). DRM.jl stores dpars$mu as the median
# exp(meanlog); the native dpar and the lognormal {d,p,q} closures treat
# mu as meanlog. These fixtures are post-marshalling R payloads, so they
# do not need Julia.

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

test_that("Julia lognormal stored-row fitted_distribution() maps an offset median to meanlog", {
  x <- c(-1, 0, 1)
  z <- c(0.1, 0.1, 0.1)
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
  expect_equal(training$params$mu, meanlog)
  expect_equal(training$q(0.5), exp(meanlog))
  # Fresh-row reconstruction still refuses offset(); that is a separate
  # predict() boundary, not the stored-row meanlog mapping (refs #2178).
  expect_error(
    fitted_distribution(fit, newdata = dat),
    "offset"
  )
})

test_that("Julia lognormal stored mu mapping refuses a non-positive median payload", {
  x <- c(-1, 1)
  dat <- data.frame(y = c(1, 2), x = x)
  fit <- drm_julia_lognormal_fitted_distribution_fit(
    data = dat,
    formula = bf(y ~ x, sigma ~ 1),
    mu_coef = c("(Intercept)" = 0.2, x = 0.4),
    sigma_coef = c("(Intercept)" = -0.3),
    stored_mu = c(0, 1.5),
    stored_sigma = rep(exp(-0.3), 2L)
  )

  expect_error(
    fitted_distribution(fit),
    "positive and finite medians"
  )
})
