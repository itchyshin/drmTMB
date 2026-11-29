# Coverage top-up: bootstrap shard guards and drm_priors() constructors.

test_that("drm_bootstrap_shard rejects malformed objects, indices, and seeds", {
  fit <- drmTMB(
    bf(y ~ 1, sigma ~ 1),
    data = data.frame(y = rnorm(6)),
    control = drm_control(keep_data = TRUE, se = FALSE)
  )
  expect_error(
    drm_bootstrap_shard(list(), parm = "fixef:mu:(Intercept)", indices = 1L, seed = 1L),
    "must be a"
  )
  no_data <- fit
  no_data$data <- NULL
  expect_error(
    drm_bootstrap_shard(no_data, parm = "fixef:mu:(Intercept)", indices = 1L, seed = 1L),
    "keep_data"
  )
  expect_error(
    drm_bootstrap_shard(fit, parm = "fixef:mu:(Intercept)", indices = c(1, 1), seed = 1L),
    "distinct positive"
  )
  expect_error(
    drm_bootstrap_shard(fit, parm = "fixef:mu:(Intercept)", indices = 0, seed = 1L),
    "distinct positive"
  )
  expect_error(
    drm_bootstrap_shard(fit, parm = "fixef:mu:(Intercept)", indices = 1L, seed = NA_real_),
    "single whole number"
  )
  expect_error(
    drm_bootstrap_ledger(fit),
    "drm_bootstrap_shard"
  )
})

test_that("drm_priors and drm_prior_sd_gamma reject malformed specifications", {
  expect_error(drm_priors(), "prior specifications")
  expect_error(
    drm_priors(list(1)),
    "prior specifications"
  )
  expect_error(
    drm_prior_sd_gamma(dpar = "sigma", group = "g", shape = 2, rate = 1),
    "dpar 'mu'"
  )
  expect_error(
    drm_prior_sd_gamma(group = "g", shape = 1, rate = 1),
    "shape > 1"
  )
  expect_error(
    drm_prior_sd_gamma(group = "g", shape = 2, rate = 0),
    "rate > 0"
  )
})