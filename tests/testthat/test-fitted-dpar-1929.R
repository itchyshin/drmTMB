# refs #1929: fitted() ignored `dpar` and returned location values for any dpar.
test_that("fitted() refuses dpar instead of ignoring it (#1929)", {
  dat <- data.frame(
    x = c(-1, 0, 1, 0.5, -0.5, 1.5, -1.2, 0.8, 0.2, -0.3),
    y = c(0.4, -0.2, 1.1, 0, -0.5, 1.3, -0.8, 0.6, 0.1, -0.4)
  )
  fit <- suppressWarnings(
    drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  )
  expect_error(fitted(fit, dpar = "sigma"), class = "drmTMB_fitted_dpar_unsupported")
  expect_error(fitted(fit, dpar = "mu"), class = "drmTMB_fitted_dpar_unsupported")
  expect_error(fitted(fit, dpar = "sigma"), "predict")
  # the plain call is unchanged
  f0 <- fitted(fit)
  expect_length(f0, nrow(dat))
  expect_equal(f0, as.vector(predict(fit, type = "response")), ignore_attr = TRUE)
})

test_that("fitted() checks for dpar without evaluating the other dot arguments", {
  dat <- data.frame(
    x = c(-1, 0, 1, 0.5, -0.5, 1.5, -1.2, 0.8, 0.2, -0.3),
    y = c(0.4, -0.2, 1.1, 0, -0.5, 1.3, -0.8, 0.6, 0.1, -0.4)
  )
  fit <- suppressWarnings(
    drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  )
  # an argument fitted() ignored before the dpar check must still be ignored
  expect_equal(fitted(fit, type = stop("unused dot arg evaluated")), fitted(fit))
  # with dpar, the dpar refusal is raised before any other dot argument is evaluated
  expect_error(
    fitted(fit, dpar = "sigma", type = stop("unused dot arg evaluated")),
    class = "drmTMB_fitted_dpar_unsupported"
  )
})

test_that("fitted() on Julia-bridge fits refuses dpar too", {
  for (class in c("drmTMB_julia", "drmTMB_julia_xfam")) {
    fake <- structure(list(fitted = c(1, 2)), class = c(class, "drmTMB"))
    expect_error(
      fitted(fake, dpar = "sigma"),
      class = "drmTMB_fitted_dpar_unsupported"
    )
  }
})
