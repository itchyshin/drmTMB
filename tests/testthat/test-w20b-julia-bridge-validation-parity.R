test_that("Julia factor refusals use readable count family names", {
  labels <- c(poisson = "Poisson", nbinom2 = "NB2",
              truncated_poisson = "Zero-truncated Poisson",
              truncated_nbinom2 = "Zero-truncated NB2")
  for (tag in names(labels)) {
    expect_error(
      drm_julia_reject_factor_response(ordered(1:3), "count", tag),
      paste(labels[[tag]], "response values must be numeric"),
      class = "drmTMB_factor_response"
    )
  }
})

test_that("Julia checks both Gaussian responses and all five fixed designs", {
  form <- bf(mu1 = a ~ x, mu2 = b ~ z, sigma1 = ~s, sigma2 = ~t, rho12 = ~r)
  dat <- data.frame(a = 1:8, b = 8:1, x = 1:8, z = 1:8, s = 1:8, t = 1:8, r = 1:8)
  for (column in names(dat)) {
    bad <- dat
    bad[[column]][2] <- -Inf
    native <- tryCatch(
      drmTMB(form, family = biv_gaussian(), data = bad, engine = "tmb"),
      error = identity
    )
    expect_match(conditionMessage(native), "require finite")
    bridge <- tryCatch(
      drmTMB(form, family = biv_gaussian(), data = bad, engine = "julia"),
      error = identity
    )
    expect_identical(conditionMessage(bridge), conditionMessage(native))
  }
})

test_that("Julia refuses ambiguous optimizer names and unknown bare controls", {
  expect_error(drm_julia_translate_control(list(1)), "named list")
  duplicate <- drm_control(optimizer = list(algorithm = "gls", algorithm = "em"))
  expect_error(drm_julia_translate_control(duplicate), "unique")
  expect_error(drm_julia_translate_control(list(g_tol = 1e-5, g_tol = -1)), "unique")
  expect_error(drm_julia_translate_control(list(algoritm = "auto")), "algoritm")
})

test_that("Gaussian shorthand checks individual traits and respects missing cells", {
  form <- bf(mvbind(a, b) ~ x)
  dat <- data.frame(a = c(NA, 2, 3), b = c(1, NaN, 4), x = 1:3)
  expect_silent(drm_julia_abort_if_nonfinite_gaussian(form, dat, environment()))
  dat$b[3] <- Inf
  expect_error(drm_julia_abort_if_nonfinite_gaussian(form, dat, environment()), "y2")
  dat$b <- factor(1:3)
  expect_error(
    drmTMB(form, family = biv_gaussian(), data = dat, engine = "julia"),
    "bivariate Gaussian response values", class = "drmTMB_factor_response"
  )
})

test_that("the structured bivariate Julia route checks observed responses", {
  K <- diag(2)
  dimnames(K) <- list(c("a", "b"), c("a", "b"))
  dat <- data.frame(id = factor(rep(c("a", "b"), 3)), a = 1:6, b = 6:1)
  dat$b[1] <- Inf
  form <- bf(
    mu1 = a ~ relmat(1 | p | id, K = K),
    mu2 = b ~ relmat(1 | p | id, K = K)
  )
  expect_error(
    drmTMB(form, family = biv_gaussian(), data = dat, engine = "julia"),
    "Non-finite values are in .*y2"
  )
})
