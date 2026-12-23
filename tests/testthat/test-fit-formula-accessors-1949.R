test_that("as.formula() on drm_formula supports model.frame() (#1964 option B)", {
  set.seed(20261127)
  dat <- data.frame(
    y = stats::rnorm(60),
    x = stats::rnorm(60),
    z = stats::rnorm(60)
  )
  form <- bf(y ~ x, sigma ~ z)
  fml <- stats::as.formula(form)
  expect_s3_class(fml, "formula")
  expect_false(inherits(fml, "drm_formula"))
  mf_dat <- stats::model.frame(fml, data = dat)
  expect_equal(nrow(mf_dat), nrow(dat))
  expect_s3_class(stats::as.formula(form), "formula")
})

test_that("formula() on drm_formula keeps the environment of the bf() call", {
  build <- function() {
    y <- c(1.5, 2.5, 4)
    x <- c(10, 20, 30)
    bf(y ~ x, sigma ~ 1)
  }
  form <- build()
  expect_identical(environment(formula(form)), form$env)
  expect_identical(environment(stats::as.formula(form)), form$env)
  mf <- stats::model.frame(stats::as.formula(form))
  expect_equal(mf$y, c(1.5, 2.5, 4))
  expect_equal(mf$x, c(10, 20, 30))
})

test_that("formula() on a bivariate drm_formula returns the mu1 formula", {
  form <- bf(mu1 = y1 ~ x1, mu2 = y2 ~ x2, sigma1 = ~1, sigma2 = ~1)
  expect_equal(formula(form), y1 ~ x1, ignore_formula_env = TRUE)
})
