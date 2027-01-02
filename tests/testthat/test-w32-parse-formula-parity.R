test_that("named bivariate scale and correlation placeholders must match", {
  expect_error(bf(mu1 = a ~ x, mu2 = b ~ z, sigma1 = sigma2 ~ z), "sigma1")
  expect_error(bf(mu1 = a ~ x, mu2 = b ~ z, sigma2 = tau ~ x), "sigma2")
  wrong <- log(rho12) ~ x
  expect_error(bf(mu1 = a ~ x, mu2 = b ~ z, rho12 = wrong), "rho12")

  form <- bf(
    mu1 = a ~ x, mu2 = b ~ z, sigma1 = sigma1 ~ z,
    sigma2 = ~ x, rho12 = rho12 ~ 1
  )
  expect_identical(vapply(form$entries, `[[`, "", "dpar"),
                   c("mu1", "mu2", "sigma1", "sigma2", "rho12"))
  expect_identical(form$entries[[3L]]$rhs, quote(z))
  expect_true(is.na(form$entries[[4L]]$response))
  expect_identical(form$entries[[5L]]$rhs, 1)
})

test_that("malformed tilde calls cannot silently discard predictors", {
  expect_error(bf(`~`(y, x, z)), "formula")
  expect_error(bf(sigma = `~`()), "formula")
  bad <- structure(quote(`~`(y, x, z)), class = "formula")
  expect_error(bf(bad), "formula")
  fake <- structure(quote(y + x), class = "formula")
  expect_error(bf(fake), "formula")

  location <- y ~ x + offset(z) + (1 | id)
  scale <- ~ w
  form <- bf(location, sigma = scale)
  expect_identical(form$entries[[1L]]$rhs, location[[3L]])
  expect_identical(form$entries[[2L]]$rhs, quote(w))
})
