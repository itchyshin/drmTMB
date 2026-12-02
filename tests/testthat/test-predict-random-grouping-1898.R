test_that("predict(newdata) rejects missing random-effect grouping levels", {
  set.seed(11261126)
  x1 <- stats::rnorm(50)
  d1 <- data.frame(
    y = stats::rpois(50, exp(0.5 + 0.3 * x1)),
    x = x1,
    g = factor(sample(1:5, 50, TRUE))
  )
  fit_re <- drmTMB(bf(y ~ x + (1 | g)), data = d1, family = poisson())
  nd_bad <- data.frame(x = 0, g = factor("NEW", levels = levels(d1$g)))
  expect_true(is.na(nd_bad$g))
  expect_error(
    predict(fit_re, newdata = nd_bad, type = "response"),
    "random-effect grouping column"
  )

  fit_fe <- drmTMB(bf(y ~ x + g), data = d1, family = poisson())
  expect_error(
    predict(fit_fe, newdata = nd_bad, type = "response"),
    "required predictor"
  )
})

test_that("predict(newdata) rejects unknown character random-effect grouping values", {
  set.seed(11261299)
  d <- data.frame(
    y = stats::rnorm(40),
    x = stats::rnorm(40),
    g = rep(c("a", "b", "c", "d"), 10),
    stringsAsFactors = FALSE
  )
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = d, family = gaussian())
  nd_bad <- data.frame(x = 0, g = "NEW")
  expect_error(
    predict(fit, newdata = nd_bad, dpar = "mu"),
    "random-effect grouping column"
  )
})

test_that("predict(newdata) rejects bad grouping for sigma random intercepts", {
  set.seed(11261300)
  d <- data.frame(
    y = stats::rnorm(60),
    x = stats::rnorm(60),
    z = stats::rnorm(60),
    id = factor(rep(1:6, each = 10))
  )
  fit <- drmTMB(
    bf(y ~ x + (1 | id), sigma ~ z + (1 | id)),
    data = d,
    family = gaussian()
  )
  nd_mu_ok <- data.frame(x = 0, z = 0, id = factor("1", levels = levels(d$id)))
  expect_no_error(predict(fit, newdata = nd_mu_ok, dpar = "mu"))
  nd_sigma_bad <- data.frame(x = 0, z = 0, id = factor("9", levels = levels(d$id)))
  expect_true(is.na(nd_sigma_bad$id))
  expect_error(
    predict(fit, newdata = nd_sigma_bad, dpar = "sigma"),
    "random-effect grouping column"
  )
})