test_that("Gaussian mi() matches the prepared joint likelihood with both masks", {
  n <- 48L
  i <- seq_len(n)
  z <- seq(-1.5, 1.5, length.out = n)
  w <- cos(i / 5)
  x <- 0.25 + 0.8 * z - 0.15 * w + 0.18 * sin(i)
  y <- 0.7 + 1.4 * x - 0.35 * z + 0.24 * cos(i / 3)
  dat <- data.frame(y, x, z, w)
  missing_x <- c(6L, 17L, 31L, 42L)
  dat$x[missing_x] <- NA_real_
  dat$y[c(3L, 17L, 40L)] <- NA_real_

  fit <- drmTMB(
    bf(y ~ z + mi(x), sigma ~ 1), data = dat,
    impute = list(x = x ~ z + w),
    missing = miss_control(response = "include", predictor = "model"),
    control = drm_control(se = FALSE)
  )
  expect_true(converged(fit))
  expect_equal(nobs(fit), 45L)
  expect_identical(fit[["missing_data"]][["original_row"]], i)
  expect_identical(fit[["missing_data"]][["observed_y"]], !is.na(dat$y))

  # Totoro, Julia 1.12.6, DRModels.jl ffe6b6f33d7076e07797a1c5d5d850d9572fd11d.
  # prepared_joint_model(y, x, [1 z], [1], [1 z w]; predictor=:gaussian).
  # Script: tools/drmjl-parity/make-reference-prepared-joint.jl.
  expect_equal(as.numeric(logLik(fit)), 42.911335149003655, tolerance = 1e-8)
  expect_equal(coef(fit, "mu"), c(
    "(Intercept)" = 0.6816155140212258, z = -0.35185402063452625,
    "mi(x)" = 1.3798994336765813
  ), tolerance = 1e-7)
  expect_equal(coef(fit, "sigma"), c("(Intercept)" = -1.7581345895592542),
    tolerance = 1e-7
  )
  expect_equal(coef(fit, "mi_x"), c(
    "(Intercept)" = 0.2600616252240692, z = 0.7946737151502832,
    w = -0.15532728947650223
  ), tolerance = 1e-7)
  expect_equal(log(coef(fit, "sigma_mi_x")), c(x = -2.0712265125160276),
    tolerance = 1e-7
  )

  missing_values <- imputed(fit, se = FALSE)
  expect_identical(missing_values$original_row, missing_x)
  # Conditional means and modes agree for the Gaussian predictor. At row 17
  # both variables are missing, so its estimate comes from the predictor alone.
  expect_equal(missing_values$estimate, c(
    -0.8037253037309325, 0.02980286175925298, 0.3527022848595688,
    1.168935178348192
  ), tolerance = 1e-7)
  expect_equal(missing_values$estimate[2L],
    sum(coef(fit, "mi_x") * c(1, z[17L], w[17L])), tolerance = 1e-8
  )
})
