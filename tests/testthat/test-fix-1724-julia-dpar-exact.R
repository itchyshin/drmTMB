# #1724: Julia-bridge coef()/predict() must not partial-match `dpar`.

test_that("drm_match_dpar_exact rejects abbreviations with a classed error", {
  expect_identical(drmTMB:::drm_match_dpar_exact("sigma", c("mu", "sigma")), "sigma")
  expect_error(
    drmTMB:::drm_match_dpar_exact("s", c("mu", "sigma")),
    class = "drmTMB_unknown_dpar"
  )
})

test_that("coef() on Julia-bridge objects requires exact dpar names", {
  fit <- structure(
    list(coefficients = list(mu = c(a = 1), sigma = c(b = 2))),
    class = "drmTMB_julia"
  )
  expect_identical(coef(fit, dpar = "sigma"), c(b = 2))
  expect_error(coef(fit, dpar = "s"), class = "drmTMB_unknown_dpar")

  joint <- structure(
    list(coefficients = list(mu = c(a = 1), sigma = c(b = 2))),
    class = c("drmTMB_julia_joint", "drmTMB_julia")
  )
  expect_error(coef(joint, dpar = "s"), class = "drmTMB_unknown_dpar")

  xfam <- structure(
    list(coefficients = list(mu1 = 1, mu2 = 2), sigma_coef = list()),
    class = "drmTMB_julia_xfam"
  )
  expect_error(coef(xfam, dpar = "mu"), class = "drmTMB_unknown_dpar")
  expect_error(predict(xfam, dpar = "mu"), class = "drmTMB_unknown_dpar")
})
