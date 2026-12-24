# vcov() on an engine = "julia" fit used to ignore `dpar` and return the whole
# matrix (#1724). These objects are built by hand, so no Julia is needed.

test_that("vcov(dpar = ) on a Julia-bridge fit returns one exact block (#1724)", {
  labels <- c("mu_(Intercept)", "mu_x", "sigma_(Intercept)")
  V <- matrix(seq_len(9), 3, 3, dimnames = list(labels, labels))
  fit <- structure(
    list(
      coefficients = list(
        mu = c("(Intercept)" = 1, x = 2),
        sigma = c("(Intercept)" = 0)
      ),
      vcov = V,
      formula = bf(y ~ x, sigma ~ 1)
    ),
    class = "drmTMB_julia"
  )
  expect_identical(vcov(fit), V)
  expect_identical(vcov(fit, dpar = "mu"), V[1:2, 1:2, drop = FALSE])
  expect_identical(vcov(fit, dpar = "sigma"), V[3, 3, drop = FALSE])
  expect_error(vcov(fit, dpar = "s"), class = "drmTMB_unknown_dpar")
  expect_error(vcov(fit, dpar = c("mu", "sigma")), class = "drmTMB_unknown_dpar")
})

test_that("vcov(dpar = ) on a joint Julia fit returns one exact block (#1724)", {
  labels <- c("mu:(Intercept)", "mu:mi(x)", "sigma:(Intercept)", "mu_x:(Intercept)")
  V <- matrix(seq_len(16), 4, 4, dimnames = list(labels, labels))
  fit <- structure(
    list(
      coefficients = list(
        mu = c("(Intercept)" = 1, "mi(x)" = 2),
        sigma = c("(Intercept)" = 0),
        mu_x = c("(Intercept)" = 3)
      ),
      vcov = V
    ),
    class = c("drmTMB_julia_joint", "drmTMB_julia")
  )
  expect_identical(vcov(fit), V)
  expect_identical(vcov(fit, dpar = "mu"), V[1:2, 1:2, drop = FALSE])
  expect_identical(vcov(fit, dpar = "mu_x"), V[4, 4, drop = FALSE])
  expect_error(vcov(fit, dpar = "s"), class = "drmTMB_unknown_dpar")
})
