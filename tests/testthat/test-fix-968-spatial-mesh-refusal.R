test_that("spatial(mesh = ) hard-fails with relmat(K = ) guidance (#968)", {
  dat <- data.frame(y = rnorm(6), site = factor(1:6))
  mesh <- data.frame(x = 1:6)
  expect_error(
    drmTMB(
      bf(y ~ 1 + spatial(1 | site, mesh = mesh), sigma ~ 1),
      family = gaussian(),
      data = dat
    ),
    "relmat"
  )
})