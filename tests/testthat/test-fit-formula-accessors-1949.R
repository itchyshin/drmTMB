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