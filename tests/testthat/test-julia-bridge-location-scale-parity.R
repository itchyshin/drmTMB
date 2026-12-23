test_that("the public Julia bridge preserves a Gaussian location-scale fit", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")

  n <- 36L
  x <- seq(-1, 1, length.out = n)
  f <- factor(rep(c("a", "b", "c"), length.out = n), levels = c("a", "b", "c"))
  z <- rep(c(-0.8, -0.4, 0, 0.4, 0.8, 1.2), length.out = n)
  i <- seq_len(n)
  y <- 0.4 + 0.65 * x + c(0, 0.5, -0.35)[f] +
    exp(-0.35 + 0.45 * z) * (sin(1.73 * i) + 0.2 * cos(0.93 * i))
  data <- data.frame(y, x, f, z)
  form <- bf(y ~ x + f, sigma ~ z)
  tmb <- drmTMB(form, family = gaussian(), data = data, engine = "tmb")
  julia <- drmTMB(form, family = gaussian(), data = data, engine = "julia")
  expect_s3_class(julia, "drmTMB_julia")
  expect_true(is_converged(tmb))
  expect_true(is_converged(julia))
  tmb_coef <- unlist(fixef(tmb))
  julia_coef <- unlist(fixef(julia))
  expect_length(tmb_coef, 6L)
  expect_length(julia_coef, 6L)
  expect_identical(names(julia_coef), names(tmb_coef))
  expect_lt(max(abs(julia_coef - tmb_coef)), 1e-4)
  expect_lt(abs(as.numeric(logLik(julia)) - as.numeric(logLik(tmb))), 1e-4)

  newdata <- data.frame(x = c(0.7, -0.4, 0.2),
                        f = factor(c("c", "b", "a"), levels = levels(f)),
                        z = c(0.8, -0.6, 0.3))
  tmb_params <- fitted_distribution(tmb, newdata = newdata)$params
  julia_params <- fitted_distribution(julia, newdata = newdata)$params
  expect_named(julia_params, c("mu", "sigma", "V_known"))
  expect_identical(names(julia_params), names(tmb_params))
  expect_equal(nrow(julia_params), nrow(newdata))
  expect_true(all(julia_params$sigma > 0))
  expect_equal(julia_params$V_known, rep(0, nrow(newdata)))
  expect_equal(julia_params$V_known, tmb_params$V_known)
  expect_lt(max(abs(julia_params$mu - tmb_params$mu)), 1e-4)
  expect_lt(max(abs(julia_params$sigma - tmb_params$sigma)), 1e-4)

  # Totoro used DRModels.jl ffe6b6f33d7076e07797a1c5d5d850d9572fd11d with Julia 1.12.6.
  expect_lt(abs(as.numeric(logLik(julia)) - (-30.3632202526714)), 1e-4)
  expect_lt(max(abs(julia_params$mu - c(0.43959918, 0.65793972, 0.54554928))), 1e-4)
  expect_lt(max(abs(julia_params$sigma - c(0.73385040, 0.39444721, 0.58791584))), 1e-4)
})
