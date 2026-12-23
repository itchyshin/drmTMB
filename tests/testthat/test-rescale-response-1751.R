# #1751 / #936 (first slice): the simple Gaussian / Student-t location-scale
# path fits on y / sd(y) internally, so the absolute log-sigma clamp and the
# optimizer tolerances no longer depend on the units of y.
#
# Symbolic back-transform checked here (y = c * y0, original-unit fit F_c vs
# the unit-scale fit F_1):
#   coef mu       : F_c = c * F_1          sigma intercept: F_c = F_1 + log(c)
#   sigma slopes  : equal                  RE SD (log)    : F_c = F_1 + log(c)
#   logLik        : F_c = F_1 - n * log(c) (original-scale density)
#   vcov (mu)     : F_c = c^2 * F_1        simulate mean  : F_c = c * F_1

rescale_test_data <- function() {
  set.seed(2)
  n <- 200
  g <- factor(rep(seq_len(20), each = 10))
  x <- stats::rnorm(n)
  data.frame(
    y0 = 1 + 0.5 * x + stats::rnorm(20)[g] * 0.7 +
      exp(0.2 + 0.3 * x) * stats::rt(n, 4),
    x = x,
    g = g
  )
}

rescale_test_fit <- function(family, k, data = rescale_test_data()) {
  data$y <- data$y0 * k
  suppressWarnings(drmTMB(
    bf(y ~ x + (1 | g), sigma ~ x),
    family = family,
    data = data
  ))
}

test_that("Gaussian and Student-t fits are unit-free after back-transform", {
  n <- nrow(rescale_test_data())
  for (family in list(gaussian(), student())) {
    ref <- rescale_test_fit(family, 1)
    expect_null(ref$model$rescale_y)
    for (k in c(1e3, 1e-6, 1e6)) {
      fit <- rescale_test_fit(family, k)
      expect_false(is.null(fit$model$rescale_y))
      expect_equal(fit$opt$convergence, ref$opt$convergence)
      expect_equal(
        as.numeric(logLik(fit)) + n * log(k), as.numeric(logLik(ref)),
        tolerance = 1e-6
      )
      cf <- fit$coefficients
      cr <- ref$coefficients
      expect_equal(unname(cf$mu / k), unname(cr$mu), tolerance = 1e-5)
      expect_equal(unname(cf$sigma[-1L]), unname(cr$sigma[-1L]), tolerance = 1e-5)
      expect_equal(
        unname(cf$sigma[1L] - log(k)), unname(cr$sigma[1L]), tolerance = 1e-5
      )
      expect_equal(
        unname(sqrt(diag(vcov(fit)))[1:2] / k),
        unname(sqrt(diag(vcov(ref)))[1:2]),
        tolerance = 1e-4
      )
      expect_equal(predict(fit) / k, predict(ref), tolerance = 1e-5)
      expect_equal(
        rowMeans(as.matrix(simulate(fit, nsim = 4, seed = 1))) / k,
        rowMeans(as.matrix(simulate(ref, nsim = 4, seed = 1))),
        tolerance = 1e-5
      )
      expect_equal(
        residuals(fit, type = "quantile"), residuals(ref, type = "quantile"),
        tolerance = 1e-4
      )
      # The gradient the fit stores is the one the optimizer drove to zero, so
      # it is unit-free and the clamp is reported inactive.
      expect_lt(max(abs(fit$gradient)), 1e-6)
    }
  }
})

test_that("the #1751 clamp bias is gone at y scaled by 1e-6 and 1e6", {
  data <- rescale_test_data()
  n <- nrow(data)
  ref <- as.numeric(logLik(rescale_test_fit(gaussian(), 1)))
  for (k in c(1e-6, 1e6)) {
    # Switching the internal rescaling off reproduces the old clamped fit ...
    biased <- local({
      testthat::local_mocked_bindings(drm_rescale_window = c(0, Inf))
      rescale_test_fit(gaussian(), k)
    })
    expect_null(biased$model$rescale_y)
    expect_gt(abs(as.numeric(logLik(biased)) + n * log(k) - ref), 1e-3)
    # ... and the rescaled fit recovers the unit-scale value.
    fixed <- rescale_test_fit(gaussian(), k)
    expect_equal(as.numeric(logLik(fixed)) + n * log(k), ref, tolerance = 1e-6)
  }
})

test_that("other paths and in-window scales are left exactly as before", {
  data <- rescale_test_data()
  data$y <- data$y0 * 1e3
  # A random effect on sigma is not the simple path, so no rescale record.
  fit <- suppressWarnings(drmTMB(
    bf(y ~ x, sigma ~ 1 + (1 | g)), data = data
  ))
  expect_null(fit$model$rescale_y)
  # No clamp, or REML: ordinary path.
  expect_null(rescale_test_fit(gaussian(), 1)$model$rescale_y)
  fit_noclamp <- suppressWarnings(drmTMB(
    bf(y ~ x + (1 | g), sigma ~ x), data = data,
    control = drm_control(logsigma_clamp = NULL)
  ))
  expect_null(fit_noclamp$model$rescale_y)
})

test_that("a location offset is divided by the scale internally", {
  data <- rescale_test_data()
  n <- nrow(data)
  fit_k <- function(k) {
    d <- transform(data, y = y0 * k, off = 0.3 * x * k)
    suppressWarnings(drmTMB(
      bf(y ~ x + offset(off) + (1 | g), sigma ~ x), data = d
    ))
  }
  ref <- fit_k(1)
  fit <- fit_k(1e6)
  expect_false(is.null(fit$model$rescale_y))
  expect_equal(
    as.numeric(logLik(fit)) + n * log(1e6), as.numeric(logLik(ref)),
    tolerance = 1e-6
  )
  expect_equal(unname(fit$coefficients$mu / 1e6), unname(ref$coefficients$mu),
               tolerance = 1e-5)
})

test_that("the retained likelihood uses the fitted clamp outside its band", {
  y <- 1000 * (2 + rep(c(-1, 1), 4))
  s <- stats::sd(y)
  control <- drm_control(logsigma_clamp = c(-0.1, 0.1), logsigma_clamp_margin = 0.1)
  ref <- drmTMB(bf(z ~ 1, sigma ~ 1), data = data.frame(z = y / s), control = control)
  fit <- drmTMB(bf(z ~ 1, sigma ~ 1), data = data.frame(z = y), control = control)
  expect_null(ref$model$rescale_y)
  expect_equal(fit$model$rescale_y$scale, s)

  expect_equal(fit$opt$objective - length(y) * log(s), ref$opt$objective, tolerance = 1e-8)

  # The sample mean maximizes the likelihood at every fixed log-SD.
  profile_nll <- function(fit, mu, eta) {
    p <- fit$opt$par
    p[names(p) == "beta_mu"] <- mu
    p[names(p) == "beta_sigma"] <- eta
    fit$obj$fn(p)
  }
  rise_ref <- profile_nll(ref, mean(y) / s, 1) -
    profile_nll(ref, mean(y) / s, log(1000 / s))
  rise_fit <- profile_nll(fit, mean(y), 1 + log(s)) -
    profile_nll(fit, mean(y), log(1000))

  n <- length(y)
  delta <- 1 - log(1000 / s)
  unclamped_rise <- n * (delta + (exp(-2 * delta) - 1) / 2)
  cutoff <- stats::qchisq(0.95, df = 1) / 2
  expect_gt(unclamped_rise, cutoff)
  expect_lt(rise_ref, cutoff)
  expect_equal(rise_fit, rise_ref, tolerance = 1e-8)
})

test_that("fixed covariance stays finite when the response is scaled by 1e9", {
  y <- 2 + rep(c(-1, 1), 50)
  k <- 1e9
  ref <- drmTMB(bf(z ~ 1, sigma ~ 1), data = data.frame(z = y))
  fit <- drmTMB(bf(z ~ 1, sigma ~ 1), data = data.frame(z = k * y))
  expect_null(ref$model$rescale_y)
  expect_equal(fit$model$rescale_y$scale, stats::sd(k * y))
  expect_equal(as.integer(c(ref$opt$convergence, fit$opt$convergence)), c(0L, 0L))

  mle_sd <- sqrt(mean((y - mean(y))^2))
  for (scale in c(1, k)) {
    p <- if (scale == 1) ref$opt$par else fit$opt$par
    expect_equal(unname(p[names(p) == "beta_mu"]) / scale, mean(y), tolerance = 1e-7)
    expect_equal(unname(p[names(p) == "beta_sigma"]) - log(scale), log(mle_sd), tolerance = 1e-7)
  }

  v <- vcov(fit)
  expect_true(all(is.finite(v)))
  expect_true(all(is.finite(fit$sdr$cov.fixed)))
  expect_equal(v[1L, 1L] / k^2, vcov(ref)[1L, 1L], tolerance = 1e-6)
  expect_equal(v[1L, 1L] / k^2, mle_sd^2 / length(y), tolerance = 1e-6)
})

test_that("convergence status does not depend on the response scale", {
  ref <- rescale_test_fit(gaussian(), 1)
  se_ref <- sqrt(diag(vcov(ref)))[1:2]
  expect_identical(convergence_status(ref), "converged")
  for (k in c(1e-6, 1e7, 1e9)) {
    fit <- rescale_test_fit(gaussian(), k)
    info <- convergence_info(fit)
    expect_identical(info$convergence_status, "converged")
    expect_true(info$pd_hessian)
    expect_true(isTRUE(fit$pd_hessian))
    # Newton step in SE units, from the standardised gradient and covariance.
    expect_lt(info$max_gradient, 1e-3)
    expect_equal(
      unname(sqrt(diag(vcov(fit)))[1:2] / k), unname(se_ref),
      tolerance = 1e-4
    )
    expect_lt(fit$relative_gradient, 1e-4)
  }
})

test_that("optimizer attempts of a rescaled fit are on the original scale", {
  fit <- rescale_test_fit(gaussian(), 1e6)
  attempts <- fit$optimizer_attempts
  selected <- which(attempts$selected)
  expect_length(selected, 1L)
  expect_equal(attempts$objective[selected], fit$opt$objective)
  expect_identical(attempts$convergence[selected], fit$opt$convergence)
  expect_equal(fit$optimizer_used$objective, fit$opt$objective)
  expect_equal(-fit$opt$objective, as.numeric(logLik(fit)), tolerance = 1e-8)
})

test_that("the rebuild seeds the inner solve and rescales every attempt", {
  s <- 1e4
  plan <- list(scale = s, sigma_shift = c(1, 0))
  state <- c(beta_mu = 0.5, beta_sigma = -0.2, beta_sigma = 0.1,
             log_sd_mu = -1, u_mu = 0.7, u_mu = -1.3)
  seen <- NULL
  env <- new.env()
  env$last.par <- env$last.par.best <- replace(state, seq_along(state), 0)
  obj <- list(
    env = env,
    fn = function(par) {
      seen <<- env$last.par.best
      25
    }
  )
  pre <- list(
    opt = list(par = state[1:4], objective = 5, convergence = 0L, message = "ok"),
    plan = plan,
    state = state,
    objective_internal = 5,
    optimizer = list(
      selected = list(objective = 5),
      attempts = data.frame(
        objective = c(9, NA, 5.5),
        convergence = c(1L, 1L, 1L),
        message = c("a", "b", "c"),
        selected = c(FALSE, FALSE, TRUE)
      )
    )
  )
  out <- drmTMB:::drm_rescale_finish(pre, obj)
  # Unit-normal latent values are copied; the scale goes to beta_mu and the SD.
  expect_equal(
    unname(seen),
    c(0.5 * s, -0.2 + log(s), 0.1, -1 + log(s), 0.7, -1.3)
  )
  expect_equal(out$opt$objective, 25)
  expect_equal(out$optimizer$attempts$objective, c(29, NA, 25))
  expect_identical(out$optimizer$attempts$convergence, c(1L, 1L, 0L))
  expect_identical(out$optimizer$attempts$message, c("a", "b", "ok"))
})

test_that("a sigma formula without an intercept is rescaled when it spans one", {
  data <- rescale_test_data()
  data$f <- factor(rep(c("a", "b", "c"), length.out = nrow(data)))
  data$y0 <- data$y0 * c(a = 0.5, b = 1, c = 3)[as.character(data$f)]
  n <- nrow(data)
  fit_k <- function(k, sigma, family) {
    d <- transform(data, y = y0 * k, off = 0.3 * x * k)
    suppressWarnings(drmTMB(
      bf(y ~ x + offset(off) + (1 | g), sigma), family = family, data = d
    ))
  }
  contrast <- rbind(c(1, 0, 0), c(1, 1, 0), c(1, 0, 1))
  for (family in list(gaussian(), student())) {
    ref <- fit_k(1, sigma ~ 0 + f, family)
    expect_null(ref$model$rescale_y)
    for (k in c(1e-6, 1e6)) {
      levels_fit <- fit_k(k, sigma ~ 0 + f, family)
      base_fit <- fit_k(k, sigma ~ f, family)
      expect_equal(levels_fit$model$rescale_y, base_fit$model$rescale_y)
      expect_identical(convergence_status(levels_fit), "converged")
      # Same model, two codings of `sigma`.
      expect_equal(
        as.numeric(logLik(levels_fit)), as.numeric(logLik(base_fit)),
        tolerance = 1e-8
      )
      expect_equal(
        unname(levels_fit$coefficients$sigma),
        as.vector(contrast %*% base_fit$coefficients$sigma),
        tolerance = 1e-5
      )
      expect_equal(
        unname(as.matrix(vcov(levels_fit, dpar = "sigma"))),
        unname(contrast %*% vcov(base_fit, dpar = "sigma") %*% t(contrast)),
        tolerance = 1e-4
      )
      # Same fit as in the original units.
      expect_equal(
        as.numeric(logLik(levels_fit)) + n * log(k), as.numeric(logLik(ref)),
        tolerance = 1e-6
      )
      expect_equal(
        levels_fit$coefficients$sigma - log(k), ref$coefficients$sigma,
        tolerance = 1e-5
      )
      expect_equal(
        levels_fit$coefficients$mu / k, ref$coefficients$mu, tolerance = 1e-5
      )
      expect_equal(
        unname(sqrt(diag(vcov(levels_fit)))[1:2] / k),
        unname(sqrt(diag(vcov(ref)))[1:2]),
        tolerance = 1e-4
      )
    }
  }
})

test_that("a sigma design that cannot represent a constant is not rescaled", {
  shift <- drmTMB:::drm_rescale_sigma_shift
  x <- c(-1, 0.5, 2, 1)
  f <- factor(c("a", "b", "a", "b"))
  expect_identical(shift(stats::model.matrix(~ x)), c(1, 0))
  expect_equal(shift(stats::model.matrix(~ 0 + f + x)), c(1, 1, 0))
  expect_null(shift(stats::model.matrix(~ 0 + x)))

  data <- rescale_test_data()
  data$y <- data$y0 * 1e3
  fit <- suppressWarnings(drmTMB(bf(y ~ x, sigma ~ 0 + x), data = data))
  expect_null(fit$model$rescale_y)
})

test_that("random slopes are unit-free at y scaled by 1e-6 and 1e6 (#1751)", {
  set.seed(3)
  n <- 240
  g <- factor(rep(seq_len(24), each = 10))
  x <- stats::rnorm(n)
  data <- data.frame(
    y0 = 1 + 0.5 * x + stats::rnorm(24, sd = 0.7)[g] +
      stats::rnorm(24, sd = 0.4)[g] * x + exp(0.2 + 0.3 * x) * stats::rnorm(n),
    x = x,
    g = g
  )
  forms <- list(
    bf(y ~ x + (1 + x | g), sigma ~ x),
    bf(y ~ x + (1 | g) + (0 + x | g), sigma ~ x),
    bf(y ~ x + (0 + x | g), sigma ~ x)
  )
  for (form in forms) {
    fit_k <- function(k) {
      data$y <- data$y0 * k
      suppressWarnings(drmTMB(form, data = data))
    }
    ref <- fit_k(1)
    expect_null(ref$model$rescale_y)
    for (k in c(1e-6, 1e6)) {
      fit <- fit_k(k)
      expect_false(is.null(fit$model$rescale_y))
      expect_identical(convergence_status(fit), convergence_status(ref))
      expect_equal(
        as.numeric(logLik(fit)) + n * log(k), as.numeric(logLik(ref)),
        tolerance = 1e-6
      )
      expect_equal(
        unname(fit$coefficients$mu / k), unname(ref$coefficients$mu),
        tolerance = 1e-5
      )
      expect_equal(
        unname(fit$coefficients$sigma - c(log(k), 0)),
        unname(ref$coefficients$sigma), tolerance = 1e-5
      )
      expect_equal(
        unname(unlist(fit$sdpars$mu) / k), unname(unlist(ref$sdpars$mu)),
        tolerance = 1e-5
      )
      expect_equal(fit$corpars, ref$corpars, tolerance = 1e-5)
      expect_equal(predict(fit) / k, predict(ref), tolerance = 1e-5)
    }
  }
})
