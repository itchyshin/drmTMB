test_that("check_drm warns when all fitted nu magnitudes are below 0.5 (#1540)", {
  skip_on_cran()
  set.seed(1)
  dat <- data.frame(x = rnorm(300))
  dat$y <- 1 + 0.5 * dat$x + rnorm(300)
  fit <- drmTMB(
  drm_formula(y ~ x, nu ~ x),
    family = skew_normal(),
    data = dat,
    control = drm_control(se = FALSE, parallel = "none")
  )
  chk <- check_drm(fit)
  nu_row <- chk[chk$check == "skew_normal_nu", , drop = FALSE]
  expect_equal(nrow(nu_row), 1L)
  expect_equal(nu_row$status, "warning")
  expect_match(nu_row$message, "0.5")
})

test_that("Wald confint warns on near-zero nu only when all slants < 0.5 (#1540)", {
  skip_on_cran()
  set.seed(1)
  dat <- data.frame(x = rnorm(300))
  dat$y <- 1 + 0.5 * dat$x + rnorm(300)
  fit <- drmTMB(
    drm_formula(y ~ x, nu ~ x),
    family = skew_normal(),
    data = dat,
    control = drm_control(se = TRUE, parallel = "none")
  )
  skip_if_not(drm_has_sdreport_covariance(fit))
  w <- capture_warnings(
    suppressMessages(confint(fit, method = "wald", parm = "nu"))
  )
  expect_true(length(w) >= 1L)
  expect_match(w[[1]], "0.5")
})