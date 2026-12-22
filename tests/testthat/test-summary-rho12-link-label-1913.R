test_that("summary() labels rho12 fixed effects as Fisher-z link (#1913)", {
  skip_on_cran()
  set.seed(20261127)
  n <- 100
  dat <- data.frame(x = rnorm(n))
  z1 <- rnorm(n)
  z2 <- 0.35 * z1 + sqrt(1 - 0.35^2) * rnorm(n)
  dat$y1 <- 0.2 + 0.4 * dat$x + z1
  dat$y2 <- -0.1 + 0.25 * dat$x + z2
  fit <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1),
    family = biv_gaussian(),
    data = dat,
    control = drm_control(se = FALSE, parallel = "none")
  )
  out <- paste(cli::cli_fmt(print(summary(fit))), collapse = " ")
  expect_match(out, "Fisher-z", fixed = TRUE)
  expect_match(out, "atanh", fixed = TRUE)

  # A fit without rho12 coefficients does not print the note.
  fit_uni <- drmTMB(
    bf(y1 ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  out_uni <- paste(cli::cli_fmt(print(summary(fit_uni))), collapse = " ")
  expect_no_match(out_uni, "Fisher-z", fixed = TRUE)
})
