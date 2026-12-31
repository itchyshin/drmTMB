# Scale-invariance tests for check_drm()'s fixed_gradient diagnostic.
# Refs #2231.

test_that("check_drm() fixed_gradient is scale-invariant on small- and large-scale Gaussian fits", {
  skip_on_cran()
  set.seed(20261501)
  g <- factor(sprintf("g%02d", rep(1:20, each = 15)))
  x <- stats::rnorm(300)
  u <- stats::rnorm(20, 0, 0.6)[as.integer(g)]
  y1 <- stats::rnorm(300, 1.5 + 0.8 * x + u, exp(-0.4 + 0.35 * x))

  fit_k <- function(sc) {
    df <- data.frame(y = y1 * sc, x = x, g = g)
    drmTMB(bf(y ~ 1 + x + (1 | g), sigma ~ 1 + x), family = gaussian(), data = df)
  }

  ref <- fit_k(1)
  expect_null(ref$model$rescale_y)
  expect_identical(convergence_status(ref), "converged")
  chk_ref <- check_drm(ref)
  expect_true(isTRUE(attr(chk_ref, "ok")))
  expect_identical(chk_ref$status[chk_ref$check == "fixed_gradient"], "ok")

  for (sc in c(1e-6, 1e6)) {
    fit <- fit_k(sc)
    expect_false(is.null(fit$model$rescale_y))
    expect_identical(convergence_status(fit), "converged")
    expect_equal(
      as.numeric(stats::logLik(fit)) + length(y1) * log(sc),
      as.numeric(stats::logLik(ref)),
      tolerance = 1e-6
    )
    chk <- check_drm(fit)
    fg <- chk[chk$check == "fixed_gradient", , drop = FALSE]
    expect_identical(nrow(fg), 1L)
    expect_identical(fg$status, "ok")
    expect_true(isTRUE(attr(chk, "ok")))
  }
})

test_that("check_drm() fixed_gradient is scale-invariant on small- and large-scale SkewNormal fits", {
  skip_on_cran()
  set.seed(20261573)
  g <- factor(sprintf("g%02d", rep(1:20, each = 15)))
  x <- stats::rnorm(300)
  u <- stats::rnorm(20, 0, 0.5)[as.integer(g)]
  xi <- 1.0 + 0.7 * x + u
  om <- exp(-0.4 + 0.25 * x)
  delta <- 2.0 / sqrt(5.0)
  y2 <- xi + om * (delta * abs(stats::rnorm(300)) + sqrt(1 - delta^2) * stats::rnorm(300))

  fit_k <- function(sc) {
    df <- data.frame(y = y2 * sc, x = x, g = g)
    drmTMB(
      bf(y ~ 1 + x + (1 | g), sigma ~ 1 + x, nu ~ 1),
      family = skew_normal(),
      data = df
    )
  }

  ref <- fit_k(1)
  expect_null(ref$model$rescale_y)
  expect_identical(convergence_status(ref), "converged")
  chk_ref <- check_drm(ref)
  expect_true(isTRUE(attr(chk_ref, "ok")))
  expect_identical(chk_ref$status[chk_ref$check == "fixed_gradient"], "ok")

  for (sc in c(1e-4, 1e4)) {
    fit <- fit_k(sc)
    expect_false(is.null(fit$model$rescale_y))
    expect_identical(convergence_status(fit), "converged")
    expect_equal(
      as.numeric(stats::logLik(fit)) + length(y2) * log(sc),
      as.numeric(stats::logLik(ref)),
      tolerance = 1e-5
    )
    expect_equal(
      unname(fit$coefficients$mu / sc),
      unname(ref$coefficients$mu),
      tolerance = 1e-4
    )
    expect_equal(
      unname(fit$coefficients$sigma - c(log(sc), 0)),
      unname(ref$coefficients$sigma),
      tolerance = 1e-4
    )
    expect_equal(
      unname(fit$coefficients$nu),
      unname(ref$coefficients$nu),
      tolerance = 1e-3
    )
    chk <- check_drm(fit)
    fg <- chk[chk$check == "fixed_gradient", , drop = FALSE]
    expect_identical(nrow(fg), 1L)
    expect_identical(fg$status, "ok")
    expect_true(isTRUE(attr(chk, "ok")))
  }
})

test_that("check_fixed_gradient() handles rescaled, conditioned, fallback, and non-rescaled edge cases", {
  check_fg <- drmTMB:::check_fixed_gradient
  par_uni <- c(beta_mu = 1e-6, beta_mu = 5e-7, beta_sigma = -14)

  # Internally rescaled fit uses stored standardized gradient, not inflated raw obj$gr().
  rescaled_ok <- list(
    obj = list(gr = function(par) c(0.006153, -0.002, 1e-10)),
    opt = list(par = par_uni),
    gradient = c(beta_mu = 1e-10, beta_mu = -2e-10, beta_sigma = 3e-10),
    model = list(rescale_y = list(scale = 1e-6))
  )
  row_ok <- check_fg(rescaled_ok, 1e-3)
  expect_identical(row_ok$status, "ok")
  expect_match(row_ok$value, "component=beta_sigma", fixed = TRUE)

  # Genuinely large standardized gradient still warns and names the component.
  rescaled_warn <- rescaled_ok
  rescaled_warn$gradient <- c(beta_mu = 1e-9, beta_mu = 0.05, beta_sigma = 1e-9)
  row_warn <- check_fg(rescaled_warn, 1e-3)
  expect_identical(row_warn$status, "warning")
  expect_match(row_warn$value, "component=beta_mu[2]", fixed = TRUE)

  # Non-finite standardized gradient still errors.
  rescaled_err <- rescaled_ok
  rescaled_err$gradient <- c(beta_mu = NA_real_, beta_mu = 0, beta_sigma = 0)
  expect_identical(check_fg(rescaled_err, 1e-3)$status, "error")

  # Missing TMB object still yields the note even when rescale_y is recorded.
  rescaled_no_obj <- rescaled_ok
  rescaled_no_obj$obj <- NULL
  row_note <- check_fg(rescaled_no_obj, 1e-3)
  expect_identical(row_note$status, "note")
  expect_match(row_note$message, "not retained", fixed = TRUE)

  # Legacy/synthetic rescaled fit without stored gradient scales beta_mu via chain rule.
  rescaled_fallback <- rescaled_ok
  rescaled_fallback$gradient <- NULL
  expect_identical(check_fg(rescaled_fallback, 1e-3)$status, "ok")
  rescaled_fallback$obj <- list(gr = function(par) c(2e4, 0, 0))
  row_fb_warn <- check_fg(rescaled_fallback, 1e-3)
  expect_identical(row_fb_warn$status, "warning")
  expect_match(row_fb_warn$value, "component=beta_mu[1]", fixed = TRUE)

  # Conditioned mu design fit uses stored conditioned gradient.
  cond_fit <- list(
    obj = list(gr = function(par) c(0.5, 0.2, 1e-9)),
    opt = list(par = par_uni),
    gradient = c(beta_mu = 1e-9, beta_mu = 2e-9, beta_sigma = 1e-10),
    model = list(condition_mu_fe = list(center = c(0, 1000), scale = c(1, 100)))
  )
  expect_identical(check_fg(cond_fit, 1e-3)$status, "ok")

  # Non-rescaled identity-link fit outside drm_rescale_window scales beta_mu by sd(y).
  y_base <- c(-1.2, -0.5, 0.1, 0.6, 1.0)
  non_rescaled_small <- list(
    obj = list(gr = function(par) c(10, 5, 1e-9)),
    opt = list(par = par_uni),
    model = list(
      model_type = "gaussian",
      tmb_data = list(
        y = y_base * 1e-5,
        observed_y = rep(1L, length(y_base)),
        weights = rep(1, length(y_base))
      )
    )
  )
  expect_identical(check_fg(non_rescaled_small, 1e-3)$status, "ok")

  # Large-scale non-rescaled fit catches a real non-stationary beta_mu hidden by 1/s.
  non_rescaled_large <- non_rescaled_small
  non_rescaled_large$obj <- list(gr = function(par) c(1e-6, 0, 0))
  non_rescaled_large$model$tmb_data$y <- y_base * 1e5
  expect_identical(check_fg(non_rescaled_large, 1e-3)$status, "warning")

  # Bivariate non-rescaled fit scales only the out-of-window response block.
  biv_fit <- list(
    obj = list(gr = function(par) c(10, 1e-6, 1e-9, 1e-9)),
    opt = list(par = c(beta_mu1 = 1e-5, beta_mu2 = 1, beta_sigma1 = -11, beta_sigma2 = 0)),
    model = list(
      model_type = "biv_gaussian",
      tmb_data = list(
        y1 = y_base * 1e-5,
        y2 = y_base,
        observed_y1 = rep(1L, length(y_base)),
        observed_y2 = rep(1L, length(y_base)),
        weights = rep(1, length(y_base))
      )
    )
  )
  expect_identical(check_fg(biv_fit, 1e-3)$status, "ok")
  biv_bad_y2 <- biv_fit
  biv_bad_y2$obj <- list(gr = function(par) c(10, 0.02, 1e-9, 1e-9))
  row_biv <- check_fg(biv_bad_y2, 1e-3)
  expect_identical(row_biv$status, "warning")
  expect_match(row_biv$value, "component=beta_mu2", fixed = TRUE)

  # Ordinary-scale fit inside drm_rescale_window leaves raw obj$gr() untouched.
  ordinary <- non_rescaled_small
  ordinary$obj <- list(gr = function(par) c(0.02, 0, 0))
  ordinary$model$tmb_data$y <- y_base
  row_ord <- check_fg(ordinary, 1e-3)
  expect_identical(row_ord$status, "warning")
  expect_match(row_ord$value, "max=0.02", fixed = TRUE)
})

test_that("skew_normal() is equivariant under y -> 100 * y scaling", {
  skip_on_cran()
  set.seed(20261228)
  n <- 240L
  x <- stats::rnorm(n)
  xi <- 1.2 + 1.2 * x
  om <- 1.2
  alpha <- 2.5
  delta <- alpha / sqrt(1 + alpha^2)
  y <- xi + om * (delta * abs(stats::rnorm(n)) + sqrt(1 - delta^2) * stats::rnorm(n))
  c_scale <- 100

  fit1 <- drmTMB(
    bf(y ~ 1 + x, sigma ~ 1, nu ~ 1),
    family = skew_normal(),
    data = data.frame(y = y, x = x)
  )
  fit100 <- drmTMB(
    bf(y ~ 1 + x, sigma ~ 1, nu ~ 1),
    family = skew_normal(),
    data = data.frame(y = c_scale * y, x = x)
  )

  expect_identical(convergence_status(fit1), "converged")
  expect_identical(convergence_status(fit100), "converged")
  expect_false(is.null(fit100$model$rescale_y))

  # Location scales by c = 100
  expect_equal(
    unname(fit100$coefficients$mu),
    unname(fit1$coefficients$mu) * c_scale,
    tolerance = 1e-4
  )
  # Scale scales by c = 100 (log-scale intercept shifts by log(c))
  expect_equal(
    unname(exp(fit100$coefficients$sigma)),
    unname(exp(fit1$coefficients$sigma)) * c_scale,
    tolerance = 1e-4
  )
  # Skewness parameter is unchanged
  expect_equal(
    unname(fit100$coefficients$nu),
    unname(fit1$coefficients$nu),
    tolerance = 1e-4
  )
  # logLik shifts by -n * log(c)
  expect_equal(
    as.numeric(stats::logLik(fit100)),
    as.numeric(stats::logLik(fit1)) - n * log(c_scale),
    tolerance = 1e-5
  )
  chk100 <- check_drm(fit100)
  expect_true(isTRUE(attr(chk100, "ok")))
})

# Gaussian fits with a sigma random intercept and biv_student() fits are not
# rescaled, so a converged fit at a small response scale can stop with a raw
# gradient above the tolerance.
unrescaled_fit <- function(model, seed, sc) {
  set.seed(seed)
  x <- stats::rnorm(200)
  g <- factor(rep(1:20, 10))
  u <- stats::rnorm(20, 0, 0.6)[g]
  e <- stats::rnorm(200)
  dat <- data.frame(
    x = x,
    g = g,
    y = (1 + 0.5 * x + u + e) * sc,
    y2 = 2 - 0.3 * x + stats::rnorm(200),
    yt = (1 + 0.5 * x + stats::rt(200, 5)) * sc
  )
  if (model == "sigma_re") {
    drmTMB(bf(y ~ x, sigma ~ 1 + (1 | g)), family = gaussian(), data = dat)
  } else {
    drmTMB(
      bf(mu1 = yt ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
      family = biv_student(),
      data = dat
    )
  }
}

# Move one location slope `by` standard errors off the fitted value.
move_slope <- function(fit, block, by) {
  i <- which(names(fit$opt$par) == block)[[2L]]
  fit$opt$par[[i]] <- fit$opt$par[[i]] + by * sqrt(fit$sdr$cov.fixed[i, i])
  fit
}

expect_fixed_gradient_passes <- function(model, seed, sc) {
  fit <- unrescaled_fit(model, seed, sc)
  expect_null(fit$model$rescale_y)
  expect_identical(convergence_status(fit), "converged")
  chk <- check_drm(fit)
  expect_identical(chk$status[chk$check == "fixed_gradient"], "ok")
  expect_true(attr(chk, "ok"))
}

expect_newton_step_rule <- function(fit, block) {
  check_fg <- drmTMB:::check_fixed_gradient
  # Above the gradient tolerance, but well within a standard error.
  near <- check_fg(move_slope(fit, block, 4e-4), 1e-3)
  expect_identical(near$status, "ok")
  expect_match(near$message, "Newton step", fixed = TRUE)
  expect_identical(check_fg(move_slope(fit, block, 1), 1e-3)$status, "warning")
}

test_that("fixed_gradient passes on converged small-scale Gaussian sigma random-intercept fits", {
  skip_on_cran()
  expect_fixed_gradient_passes("sigma_re", 4, 1e-4)
  expect_fixed_gradient_passes("sigma_re", 6, 1e-4)
  expect_fixed_gradient_passes("sigma_re", 9, 1e-6)
  expect_newton_step_rule(unrescaled_fit("sigma_re", 3, 1e-6), "beta_mu")
})

test_that("fixed_gradient passes on converged small-scale biv_student() fits", {
  skip_on_cran()
  expect_fixed_gradient_passes("biv_student", 6, 1e-6)
  expect_fixed_gradient_passes("biv_student", 6, 1e-4)
  expect_fixed_gradient_passes("biv_student", 12, 1e-4)
  expect_newton_step_rule(unrescaled_fit("biv_student", 3, 1e-6), "beta_mu1")
})
