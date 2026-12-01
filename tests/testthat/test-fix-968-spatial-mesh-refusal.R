test_that("spatial(mesh = ) hard-fails off the fitted mesh routes with relmat guidance (#968)", {
  # A one-column data.frame is not a drmTMBmesh. The univariate Gaussian
  # mu intercept with sigma ~ 1 is a fitted mesh route, so that call stops in
  # .drm_validate_mesh() before the refusal text. Poisson does not fit mesh.
  dat <- data.frame(y = c(0L, 1L, 2L, 1L, 0L, 3L), site = factor(seq_len(6)))
  mesh <- data.frame(x = seq_len(6))
  err <- tryCatch(
    drmTMB(
      bf(y ~ 1 + spatial(1 | site, mesh = mesh)),
      family = poisson(),
      data = dat
    ),
    error = function(e) conditionMessage(e)
  )
  expect_match(err, "relmat")
  expect_match(err, "univariate Gaussian `mu` slice")
  expect_match(err, "coords = coords")
})
