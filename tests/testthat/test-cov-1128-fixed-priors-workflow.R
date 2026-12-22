# Coverage: rank and phylo-LSS helpers in R/fixed-priors-workflow.R.

test_that("drm_validate_fixed_prior_designs requires full-rank prior designs", {
  validate <- drmTMB:::drm_validate_fixed_prior_designs
  good <- list(X = list(mu = cbind(`(Intercept)` = 1, x = 1:4)))
  expect_invisible(validate(good))
  aliased <- list(X = list(mu = cbind(`(Intercept)` = 1:4, x = 1:4)))
  expect_error(validate(aliased), "full column rank|aliased")
})

test_that("drm_fixed_priors_active distinguishes inactive and active priors", {
  active <- drmTMB:::drm_fixed_priors_active
  expect_false(active(NULL))
  expect_false(active(drm_priors(drm_prior_ridge("mu", "x", lambda = 0))))
  expect_true(active(drm_priors(drm_prior_normal("mu", "x", sd = 2))))
  expect_true(active(drm_priors(drm_prior_sd_gamma(group = "g", shape = 2, rate = 1))))
})
