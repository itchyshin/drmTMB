# Regression for drmTMB#1698: coef()/fixef() must not partial-match dpar names.

test_that("coef and fixef require exact dpar names like predict", {
  set.seed(1)
  dat <- data.frame(y = rnorm(20), x = rnorm(20))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  expect_error(coef(fit, dpar = "s"), class = "drmTMB_unknown_dpar")
  expect_error(fixef(fit, dpar = "s"), class = "drmTMB_unknown_dpar")
  expect_error(predict(fit, dpar = "s"), class = "drmTMB_unknown_dpar")
  expect_error(vcov(fit, dpar = "s"), class = "drmTMB_unknown_dpar")
  expect_error(coef(fit, dpar = "s"), 'Did you mean "sigma"?', fixed = TRUE)
  expect_error(coef(fit, dpar = 1), class = "drmTMB_unknown_dpar")
  expect_error(vcov(fit, dpar = c("mu", "sigma")), class = "drmTMB_unknown_dpar")
  expect_identical(coef(fit, dpar = "sigma"), coef(fit)$sigma)
  expect_identical(rownames(vcov(fit, dpar = "sigma")), "sigma:(Intercept)")
})

test_that("an ambiguous dpar on a bivariate fit suggests both names", {
  set.seed(2)
  dat <- data.frame(y1 = rnorm(30), y2 = rnorm(30))
  fit <- drmTMB(
    bf(mu1 = y1 ~ 1, mu2 = y2 ~ 1, sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1),
    family = biv_gaussian(),
    data = dat
  )
  expect_error(
    coef(fit, dpar = "mu"),
    'Did you mean "mu1" and "mu2"?',
    fixed = TRUE
  )
})
