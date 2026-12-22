# Wave 3 (C2): drm_control(multi_start = K) fits each optimizer preset from K
# starting points (the principled start + K-1 reproducibly perturbed starts) and
# keeps the converged result with the lowest objective. Opt-in: multi_start = 1 (default) is the
# single-start fit, unchanged.

test_that("drm_control accepts and validates multi_start", {
  expect_equal(drm_control(multi_start = 3L)$multi_start, 3L)
  expect_equal(drm_control()$multi_start, 1L)
  expect_error(drm_control(multi_start = 0L), "multi_start")
  expect_error(drm_control(multi_start = 2.5), "multi_start")
  expect_error(drm_control(multi_start = c(1L, 2L)), "multi_start")
})

test_that("drm_perturbed_starts returns the unperturbed start first and is reproducible", {
  par <- c(a = 1, b = -2, c = 0.5)
  expect_equal(drm_perturbed_starts(par, 1L), list(par))
  s1 <- drm_perturbed_starts(par, 4L)
  expect_length(s1, 4L)
  expect_equal(s1[[1L]], par)
  expect_false(isTRUE(all.equal(s1[[2L]], par)))
  s2 <- drm_perturbed_starts(par, 4L)
  expect_equal(s1, s2)
})

test_that("drm_perturbed_starts restores the caller's RNG stream", {
  set.seed(99)
  before <- get(".Random.seed", envir = globalenv())
  invisible(drm_perturbed_starts(c(a = 1, b = 2), 5L))
  expect_equal(get(".Random.seed", envir = globalenv()), before)
})

test_that("drm_optimize_multistart keeps the lowest-objective start", {
  obj <- list(par = c(a = 0, b = 0), fn = function(p) 0, gr = function(p) 0)
  objs <- c(5, 2, 8)
  calls <- 0L
  fake_opt <- function(start, objective, gradient, control) {
    calls <<- calls + 1L
    list(par = start, objective = objs[calls], convergence = 0L, message = "ok")
  }
  res <- drm_optimize_multistart(obj, fake_opt, list(), n_start = 3L)
  expect_equal(res$objective, 2)
  expect_equal(calls, 3L)
})

test_that("multi_start = 1 makes a single optimizer call (default unchanged)", {
  obj <- list(par = c(a = 0), fn = function(p) 0, gr = function(p) 0)
  calls <- 0L
  fake_opt <- function(start, objective, gradient, control) {
    calls <<- calls + 1L
    list(par = start, objective = 1, convergence = 0L, message = "ok")
  }
  drm_optimize_multistart(obj, fake_opt, list(), n_start = 1L)
  expect_equal(calls, 1L)
})

test_that("a real multi-start fit agrees with the single-start fit at an identified optimum", {
  set.seed(1)
  n <- 200
  x <- stats::rnorm(n)
  dat <- data.frame(y = 1 + 0.5 * x + stats::rnorm(n, 0, 0.6), x = x)
  fit1 <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  fit3 <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(multi_start = 3L)
  )
  expect_equal(
    as.numeric(logLik(fit3)),
    as.numeric(logLik(fit1)),
    tolerance = 1e-6
  )
})

test_that("a non-converged start with a lower objective never displaces a converged best (#1800)", {
  obj <- list(par = c(a = 0), fn = function(p) 0, gr = function(p) 0)
  objs <- c(5, 2, 8)
  conv <- c(0L, 1L, 0L)
  calls <- 0L
  fake_opt <- function(start, objective, gradient, control) {
    calls <<- calls + 1L
    list(par = start, objective = objs[calls], convergence = conv[calls], message = "x")
  }
  res <- drm_optimize_multistart(obj, fake_opt, list(), n_start = 3L)
  expect_equal(res$objective, 5)
  expect_equal(res$convergence, 0L)

  # converged candidate replaces a non-converged best even at higher objective
  calls <- 0L
  objs <- c(2, 5, 8)
  conv <- c(1L, 0L, 1L)
  res <- drm_optimize_multistart(obj, fake_opt, list(), n_start = 3L)
  expect_equal(res$objective, 5) # start 2 is the only converged one
  expect_equal(res$convergence, 0L)

  # code 0 with a non-finite objective is not a converged start
  for (first in 1:2) {
    calls <- 0L
    objs <- if (first == 1L) c(Inf, 5, 8) else c(5, Inf, 8)
    conv <- if (first == 1L) c(0L, 1L, 1L) else c(1L, 0L, 1L)
    res <- drm_optimize_multistart(obj, fake_opt, list(), n_start = 3L)
    expect_equal(res$objective, 5)
  }

  # all non-converged: lowest objective is kept as before
  calls <- 0L
  objs <- c(5, 2, 8)
  conv <- c(1L, 1L, 1L)
  res <- drm_optimize_multistart(obj, fake_opt, list(), n_start = 3L)
  expect_equal(res$objective, 2)
})

# Largest gradient of the joint negative log-likelihood over the random effects.
# It is zero when the random effects belong to the fixed effects beside them.
random_effect_score <- function(obj, par) {
  random <- !obj$env$lfixed()
  max(abs(as.numeric(obj$env$f(par, order = 1))[random]))
}

test_that("the chosen start brings its own random effects (#1800)", {
  set.seed(1804)
  g <- factor(rep(1:8, each = 5))
  dat <- data.frame(g = g, x = stats::rnorm(40))
  u <- seq(-1.5, 1.5, length.out = 8)
  dat$y <- stats::rpois(40, exp(0.3 + 0.5 * dat$x + u[g]))
  fit <- drmTMB(
    bf(y ~ x + (1 | g)), family = poisson(), data = dat,
    control = drm_control(se = FALSE)
  )
  obj <- fit$obj
  best <- fit$opt$par
  shifted <- best
  shifted[[1L]] <- shifted[[1L]] + 0.5
  # Start 1 reaches the lower objective but does not converge.
  calls <- 0L
  fake_opt <- function(start, objective, gradient, control) {
    calls <<- calls + 1L
    par <- if (calls == 1L) best else shifted
    list(par = par, objective = as.numeric(objective(par)),
         convergence = if (calls == 1L) 1L else 0L, message = "x")
  }
  obj$env$value.best <- Inf
  res <- drm_optimize_multistart(obj, fake_opt, list(), n_start = 2L)
  expect_equal(res$par, shifted)
  # TMB itself still holds the discarded start.
  expect_equal(obj$env$last.par.best[obj$env$lfixed()], best)

  drm_restore_start_state(obj, res)
  state <- obj$env$last.par.best
  expect_equal(state[obj$env$lfixed()], shifted)
  expect_identical(obj$env$last.par, state)
  expect_equal(obj$env$value.best, res$objective)
  expect_lt(random_effect_score(obj, state), 1e-4)
})

test_that("a multi-start mixed model reports the chosen start's random effects (#1800)", {
  # In these data a non-converged start has a lower objective than the chosen
  # one; its random effects differ from the chosen start's by more than 1.
  set.seed(115)
  g <- factor(rep(1:8, each = 5))
  x <- stats::rnorm(40)
  u <- stats::rnorm(8)
  dat <- data.frame(g = g, x = x)
  dat$y <- stats::rpois(40, exp(0.3 + 0.5 * x + u[g])) * stats::rbinom(40, 1, 0.6)
  fit <- suppressWarnings(drmTMB(
    bf(y ~ x + (1 | g), zi ~ x), family = poisson(), data = dat,
    control = drm_control(multi_start = 5, se = FALSE)
  ))
  expect_equal(fit$opt$convergence, 0L)
  expect_null(attr(fit$opt, "drm_start_state"))
  expect_lt(random_effect_score(fit$obj, fit$tmb_state$last.par.best), 1e-4)
})
