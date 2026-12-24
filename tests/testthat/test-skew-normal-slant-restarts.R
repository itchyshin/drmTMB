# skew_normal() fits: the score in the slant `nu` is zero at
# nu = 0, so a fit could stop at the Gaussian fit with optimiser code 0 and
# status "converged" although a better optimum exists. Seed 27 is one of the
# 19 of 120 simulated data sets where that happened.

slant_restart_data <- function() {
  set.seed(27)
  n <- 200
  g <- factor(rep(1:20, each = 10))
  x <- rnorm(n)
  delta <- 1 / sqrt(2)
  e <- delta * abs(rnorm(n)) + sqrt(1 - delta^2) * rnorm(n)
  e <- (e - delta * sqrt(2 / pi)) / sqrt(1 - 2 * delta^2 / pi)
  data.frame(y = 0.5 + 0.3 * x + e + 0.7 * rnorm(20)[g], x = x, g = g)
}

# Skew-normal draws with slant 0, in the order of the simulation that found
# seed 7016.
rnorm_pair <- function(n) {
  0 * abs(rnorm(n)) + rnorm(n)
}

test_that("a skew-normal (1 | g) fit does not stop at slant 0", {
  skip_on_cran()
  dat <- slant_restart_data()
  fit <- drmTMB(bf(y ~ x + (1 | g)), family = skew_normal(), data = dat)
  attempts <- fit$slant_restart_attempts
  expect_identical(attempts$slant_start, c(NA, 2, -2))
  # The first attempt is the fit that used to be returned: the Gaussian fit.
  expect_equal(attempts$logLik[[1L]], -304.66476, tolerance = 1e-6)
  expect_identical(attempts$selected, c(FALSE, TRUE, FALSE))
  expect_equal(as.numeric(logLik(fit)), -303.51197, tolerance = 1e-6)
  expect_equal(as.numeric(logLik(fit)), attempts$logLik[[2L]])
  expect_equal(unname(coef(fit)$nu), 1.613, tolerance = 1e-3)
  expect_identical(as.character(convergence_status(fit)), "converged")
  expect_identical(fit$opt$convergence, 0L)

  # The answer no longer depends on the units of the response.
  scaled <- transform(dat, y = y * 100)
  fit_scaled <- drmTMB(bf(y ~ x + (1 | g)), family = skew_normal(), data = scaled)
  expect_equal(
    as.numeric(logLik(fit_scaled)) + nrow(dat) * log(100),
    as.numeric(logLik(fit)),
    tolerance = 1e-6
  )
  expect_equal(coef(fit_scaled)$nu, coef(fit)$nu, tolerance = 1e-3)
})

test_that("slant reruns cover nu ~ x and random slopes, and keep storage settings", {
  skip_on_cran()
  dat <- slant_restart_data()
  for (formula in list(
    bf(y ~ x + (1 | g), nu ~ x),
    bf(y ~ x + (1 | g) + (0 + x | g))
  )) {
    fit <- drmTMB(formula, family = skew_normal(), data = dat)
    attempts <- fit$slant_restart_attempts
    expect_identical(nrow(attempts), 3L)
    expect_identical(sum(attempts$selected), 1L)
    expect_equal(as.numeric(logLik(fit)), attempts$logLik[attempts$selected])
    expect_gte(as.numeric(logLik(fit)), attempts$logLik[[1L]])
    expect_true(
      attempts$convergence_status[attempts$selected] %in%
        c("converged", "boundary") || attempts$selected[[1L]]
    )
  }
  slim <- drmTMB(
    bf(y ~ x + (1 | g)),
    family = skew_normal(),
    data = dat,
    control = drm_control(
      keep_tmb_object = FALSE, keep_data = FALSE, keep_model_frame = FALSE,
      se = FALSE
    )
  )
  expect_null(slim$obj)
  expect_null(slim$data)
  expect_null(slim$model$model_frame)
  expect_false(slim$control$keep_tmb_object)
  expect_equal(as.numeric(logLik(slim)), -303.51197, tolerance = 1e-6)
  # Factor levels for predict(newdata = ) are stored before the frames go.
  dat$f <- factor(rep(c("a", "b"), 100))
  slim_factor <- drmTMB(
    bf(y ~ f + (1 | g)),
    family = skew_normal(),
    data = dat,
    control = drm_control(keep_data = FALSE, keep_model_frame = FALSE)
  )
  expect_identical(slim_factor$model$xlevels$mu$f, c("a", "b"))
  expect_length(
    suppressMessages(
      predict(slim_factor, newdata = data.frame(f = c("b", "a")), dpar = "mu")
    ),
    2L
  )
})

test_that("a fixed-effect fit with sigma ~ x does not stop at slant 0", {
  skip_on_cran()
  # Seed 7016 is one of 8 of 98 simulated data sets where the fit stopped at
  # nu = 0.0002 with log-likelihood -305.0588 and status "converged".
  set.seed(7016)
  n <- 200
  x <- rnorm(n)
  y <- 3 - 0.4 * x + exp(0.8 * x) * rnorm_pair(n)
  dat <- data.frame(y = y, x = x)
  fit <- drmTMB(bf(y ~ x, sigma ~ x), family = skew_normal(), data = dat)
  attempts <- fit$slant_restart_attempts
  expect_equal(attempts$logLik[[1L]], -305.0588, tolerance = 1e-6)
  expect_equal(as.numeric(logLik(fit)), -304.5305, tolerance = 1e-6)
  expect_equal(unname(coef(fit)$nu), -1.12, tolerance = 0.01)
  expect_identical(as.character(convergence_status(fit)), "converged")
  # The answer does not depend on the units of the response.
  dat$y <- dat$y * 1e3
  scaled <- drmTMB(bf(y ~ x, sigma ~ x), family = skew_normal(), data = dat)
  expect_equal(
    as.numeric(logLik(scaled)) + n * log(1e3), as.numeric(logLik(fit)),
    tolerance = 1e-6
  )
})

test_that("a start, multi_start or an empty nu formula skips the slant reruns", {
  skip_on_cran()
  dat <- slant_restart_data()
  started <- drmTMB(
    bf(y ~ x + (1 | g)),
    family = skew_normal(),
    data = dat,
    control = drm_control(start = list("fixef:mu:x" = 0.3))
  )
  expect_null(started$slant_restart_attempts)
  multi <- drmTMB(
    bf(y ~ x + (1 | g)),
    family = skew_normal(),
    data = dat,
    control = drm_control(multi_start = 2)
  )
  expect_null(multi$slant_restart_attempts)
  no_slant <- drmTMB(bf(y ~ x, nu ~ 0), family = skew_normal(), data = dat)
  expect_null(no_slant$slant_restart_attempts)
})

test_that("a rerun is kept only when it is better and acceptable", {
  first <- structure(
    list(logLik = -10, obj = list(env = list(parList = function(...) {
      list(beta_nu = 0.1)
    })), opt = list(par = 0), tmb_state = list()),
    class = "fake_fit"
  )
  candidate <- function(loglik, status) {
    structure(list(logLik = loglik, status = status), class = "fake_fit")
  }
  local_mocked_bindings(
    convergence_status = function(object, ...) {
      if (is.null(object$status)) "converged" else object$status
    },
    drm_apply_storage_control = function(fit, control) fit
  )
  spec <- list(start = list(beta_nu = 0.1), X = list(nu = matrix(1, 1, 1)))
  pick <- function(candidates) {
    queue <- c(list(first), candidates)
    fit <- drmTMB:::drm_skew_normal_slant_restarts(
      spec, list(), function(spec, control) {
        out <- queue[[1L]]
        queue <<- queue[-1L]
        out
      }
    )
    fit$slant_restart_attempts$selected
  }
  better <- candidate(-9, "converged")
  expect_identical(
    pick(list(better, candidate(-9.5, "converged"))), c(FALSE, TRUE, FALSE)
  )
  # A gain of 1e-5 or less does not count.
  expect_identical(
    pick(list(candidate(-10 + 1e-6, "converged"), better)), c(FALSE, FALSE, TRUE)
  )
  # A higher log-likelihood from a fit that is not acceptable is not kept.
  expect_identical(
    pick(list(candidate(-1, "not_converged"), candidate(-1, "degenerate"))),
    c(TRUE, FALSE, FALSE)
  )
  expect_identical(
    pick(list(candidate(-9, "boundary"), candidate(-9.5, "converged"))),
    c(FALSE, TRUE, FALSE)
  )
})
