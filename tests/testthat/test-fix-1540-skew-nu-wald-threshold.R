# #1540 (decision of 25 Oct 2026): one near-Gaussian rule for the skew-normal
# slant, shared by check_drm(), the Wald confint() warning and the
# engine = "julia" check. It fires when every fitted |nu| is below 0.5, or
# when a 95% Wald test that the nu coefficients are zero does not reject.

test_that("the shared nu rule matches the DRModels.jl #1064 cut (#1540)", {
  reason <- drmTMB:::drm_skew_normal_nu_wald_reason
  expect_identical(reason(c(0.1, -0.2, 0.05)), "all_below")
  expect_identical(reason(numeric()), NA_character_)
  expect_identical(reason(c(0.1, NA)), NA_character_)
  # z = 8: the Wald test rejects.
  expect_identical(reason(c(0.8, 0.8), 0.8, matrix(0.01)), NA_character_)
  # z about 1.1: it does not.
  expect_identical(reason(c(0.8, 0.8), 0.8, matrix(0.5)), "wald_not_rejected")
  # No covariance, or a non-finite one: the Wald half is not evaluated.
  expect_identical(reason(c(0.8, 0.8)), NA_character_)
  expect_identical(reason(c(0.8, 0.8), 0.8, matrix(NA_real_)), NA_character_)
  # A singular nu-block covariance counts as unreliable.
  expect_identical(
    reason(c(0.8, 2), c(1, 1), matrix(1, 2L, 2L)),
    "singular_covariance"
  )
  # The cut is strict at 0.5.
  expect_identical(reason(0.5), NA_character_)
  expect_identical(reason(0.4999), "all_below")
})

test_that("check_drm warns when all fitted nu magnitudes are below 0.5 (#1540)", {
  skip_on_cran()
  set.seed(1)
  dat <- data.frame(x = rnorm(300))
  dat$y <- 1 + 0.5 * dat$x + rnorm(300)
  fit <- drmTMB(
    drm_formula(y ~ x, nu ~ 1),
    family = skew_normal(),
    data = dat,
    control = drm_control(se = FALSE, parallel = "none")
  )
  expect_lt(max(abs(predict(fit, dpar = "nu"))), 0.5)
  chk <- check_drm(fit)
  nu_row <- chk[chk$check == "skew_normal_nu", , drop = FALSE]
  expect_equal(nrow(nu_row), 1L)
  expect_equal(nu_row$status, "warning")
  expect_match(nu_row$message, "below 0.5", fixed = TRUE)
  expect_match(nu_row$value, "wald_abs_thr=0.5", fixed = TRUE)
})

test_that("Wald confint warns when all fitted slants are below 0.5 (#1540)", {
  skip_on_cran()
  set.seed(1)
  dat <- data.frame(x = rnorm(300))
  dat$y <- 1 + 0.5 * dat$x + rnorm(300)
  fit <- drmTMB(
    drm_formula(y ~ x, nu ~ 1),
    family = skew_normal(),
    data = dat,
    control = drm_control(se = TRUE, parallel = "none")
  )
  expect_lt(abs(unname(coef(fit, "nu"))), 0.5)
  w <- capture_warnings(
    suppressMessages(confint(fit, method = "wald", parm = "nu"))
  )
  expect_true(any(grepl("below 0.5", w, fixed = TRUE)))
})

test_that("a slant above 0.5 still warns when the Wald test does not reject (#1540)", {
  skip_on_cran()
  # Symmetric errors: the estimate is about 0.75 with a standard error of
  # about 0.67, so a bar on |nu| alone would miss it.
  set.seed(6)
  dat <- data.frame(x = rnorm(300))
  dat$y <- 1 + 0.5 * dat$x + rnorm(300)
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1, nu ~ 1),
    family = skew_normal(),
    data = dat,
    control = drm_control(parallel = "none")
  )
  nu_hat <- unname(coef(fit, "nu"))
  expect_gte(abs(nu_hat), 0.5)
  chk <- check_drm(fit)
  nu_row <- chk[chk$check == "skew_normal_nu", , drop = FALSE]
  expect_equal(nu_row$status, "warning")
  expect_match(nu_row$message, "Wald test", fixed = TRUE)
  expect_warning(
    confint(fit, method = "wald", parm = "nu"),
    "Wald test"
  )
})

test_that("a clearly skewed fit gets no near-Gaussian warning (#1540)", {
  skip_on_cran()
  set.seed(20260608L)
  n <- 500L
  dat <- data.frame(x = stats::rnorm(n))
  native <- skew_normal_public_to_native(
    mu = 0.2 + 0.45 * dat$x,
    sigma = rep(0.7, n),
    nu = 4
  )
  dat$y <- native$xi +
    native$omega *
      (native$delta * abs(stats::rnorm(n)) +
        sqrt(1 - native$delta^2) * stats::rnorm(n))
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1, nu ~ 1),
    family = skew_normal(),
    data = dat,
    control = drm_control(parallel = "none")
  )
  expect_gte(abs(unname(coef(fit, "nu"))), 0.5)
  chk <- check_drm(fit)
  nu_row <- chk[chk$check == "skew_normal_nu", , drop = FALSE]
  expect_equal(nu_row$status, "ok")
  w <- capture_warnings(confint(fit, method = "wald", parm = "nu"))
  expect_false(any(grepl("slant", w, fixed = TRUE)))
})

test_that("check_drm and Wald confint on an engine = 'julia' skew-normal fit uses the same rule (#1540)", {
  julia_skew_fit <- function(nu, nu_var) {
    coef_names <- c("mu_(Intercept)", "mu_x", "sigma_(Intercept)", "nu_(Intercept)")
    result <- list(
      coef_names = coef_names,
      coefficients = c(0.5, 1.2, -0.3, nu),
      vcov = diag(c(0.01, 0.02, 0.03, nu_var)),
      loglik = -20,
      aic = 48,
      bic = 52,
      df = 4L,
      nobs = 50L,
      converged = TRUE,
      fitted = rep(1, 50),
      residuals = rep(0, 50),
      sigma = rep(0.8, 50),
      corpairs = list()
    )
    drmTMB:::new_drmTMB_julia(
      result = result,
      call = quote(drmTMB(bf(y ~ x, sigma ~ 1, nu ~ 1), data = dat, engine = "julia")),
      formula = bf(y ~ x, sigma ~ 1, nu ~ 1),
      family = skew_normal(),
      data = data.frame(y = seq_len(50) / 10, x = rep(c(0, 1), 25)),
      family_type = "skew_normal"
    )
  }
  nu_row <- function(fit) {
    chk <- check_drm(fit)
    chk[chk$check == "skew_normal_nu", , drop = FALSE]
  }
  near <- nu_row(julia_skew_fit(nu = 0.2, nu_var = 0.01))
  expect_equal(nrow(near), 1L)
  expect_equal(near$status, "warning")
  expect_match(near$message, "below 0.5", fixed = TRUE)
  weak <- nu_row(julia_skew_fit(nu = 0.8, nu_var = 0.5))
  expect_equal(weak$status, "warning")
  expect_match(weak$message, "Wald test", fixed = TRUE)
  clear <- nu_row(julia_skew_fit(nu = 3, nu_var = 0.04))
  expect_equal(clear$status, "ok")

  # confint() on the same mock fits: same rule, and only for nu targets.
  expect_warning(
    confint(julia_skew_fit(nu = 0.2, nu_var = 0.01), method = "wald"),
    "below 0.5"
  )
  expect_warning(
    confint(julia_skew_fit(nu = 0.8, nu_var = 0.5), method = "wald"),
    "Wald test"
  )
  expect_no_warning(
    confint(julia_skew_fit(nu = 3, nu_var = 0.04), method = "wald")
  )
  expect_no_warning(
    confint(
      julia_skew_fit(nu = 0.2, nu_var = 0.01),
      parm = "fixef:mu:x",
      method = "wald"
    )
  )
})
