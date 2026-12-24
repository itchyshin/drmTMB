# Nested O3 estimator (R/aghq-coxreid.R, doc 224 S2): AGHQ inner marginalization over a
# scalar random effect + Cox-Reid outer adjustment, for non-Gaussian families. These tests
# validate the two levers deterministically against external / internal references BEFORE
# any Monte-Carlo (the arc's discipline). Slow (nested optimization) -> skip on CRAN.

skip_on_cran()

binom_ri_data <- function(seed = 11L, nid = 28L, ne = 6L) {
  set.seed(seed)
  g <- rep(seq_len(nid), each = ne); N <- nid * ne
  x <- stats::rnorm(N); u <- stats::rnorm(nid, 0, 0.8)
  y <- stats::rbinom(N, 1L, stats::plogis(-0.3 + 0.7 * x + u[g]))
  list(y = y, x = x, g = g, X = cbind(1, x), z = rep(1, N))
}

test_that("self-contained Golub-Welsch GH nodes match statmod", {
  skip_if_not_installed("statmod")
  for (nq in c(1L, 5L, 25L)) {
    a <- drm_o3_gh(nq); b <- statmod::gauss.quad(nq, "hermite")
    expect_equal(sort(a$x), sort(b$nodes), tolerance = 1e-10)
    expect_equal(sum(a$w), sqrt(pi), tolerance = 1e-10)   # int e^{-x^2} dx
  }
})

test_that("AGHQ marginal ML matches glmer(nAGQ=k) for a binomial random intercept", {
  skip_if_not_installed("lme4")
  d <- binom_ri_data()
  fit <- drm_o3_fit(d$y, d$X, d$z, d$g, "binomial", nodes = 25L, estimator = "aghq")
  gm <- lme4::glmer(y ~ x + (1 | g), family = binomial,
                    data = data.frame(y = d$y, x = d$x, g = factor(d$g)), nAGQ = 25L)
  gsd <- as.numeric(attr(lme4::VarCorr(gm)$g, "stddev"))
  expect_equal(fit$sd, gsd, tolerance = 1e-3)   # observed ~3.6e-5
})

test_that("nq=1 AGHQ collapses to the Laplace approximation", {
  d <- binom_ri_data()
  f1  <- drm_o3_fit(d$y, d$X, d$z, d$g, "binomial", nodes = 1L,  estimator = "aghq")
  f25 <- drm_o3_fit(d$y, d$X, d$z, d$g, "binomial", nodes = 25L, estimator = "aghq")
  # AGHQ lifts the downward Laplace integral bias -> nq=25 SD strictly above nq=1.
  expect_gt(f25$sd, f1$sd)
})

test_that("binomial ladder is monotone (Laplace < AGHQ < AGHQ+CoxReid) and the profile CI is finite", {
  d <- binom_ri_data()
  f_lap <- drm_o3_fit(d$y, d$X, d$z, d$g, "binomial", nodes = 1L,  estimator = "aghq")
  f_ag  <- drm_o3_fit(d$y, d$X, d$z, d$g, "binomial", nodes = 25L, estimator = "aghq")
  f_cr  <- drm_o3_fit(d$y, d$X, d$z, d$g, "binomial", nodes = 25L, estimator = "aghq_cr")
  expect_lt(f_lap$sd, f_ag$sd)
  expect_lt(f_ag$sd, f_cr$sd)                       # Cox-Reid is the bigger lever
  ci <- drm_o3_profile_ci(f_cr)
  expect_true(ci$finite)
  expect_lt(ci$lower, ci$estimate)
  expect_lt(ci$estimate, ci$upper)
})

test_that("cumulative_logit O3 runs and its bias ladder is monotone up", {
  set.seed(21L); K <- 4L; nid <- 28L; ne <- 8L; N <- nid * ne
  g <- rep(seq_len(nid), each = ne); x <- stats::rnorm(N)
  cut_t <- c(-1, 0, 1.2); u <- stats::rnorm(nid, 0, 0.8); mu <- 0.7 * x + u[g]
  y <- integer(N)
  for (i in seq_len(N)) {
    pk <- diff(c(0, stats::plogis(c(cut_t - mu[i], Inf))))
    y[i] <- sample.int(K, 1L, prob = pk)
  }
  X <- cbind(x); z <- rep(1, N)                     # NO intercept (identified by cutpoints)
  f_lap <- drm_o3_fit(y, X, z, g, "cumulative_logit", nodes = 1L,  estimator = "aghq")
  f_ag  <- drm_o3_fit(y, X, z, g, "cumulative_logit", nodes = 15L, estimator = "aghq")
  f_cr  <- drm_o3_fit(y, X, z, g, "cumulative_logit", nodes = 15L, estimator = "aghq_cr")
  expect_lt(f_lap$sd, f_ag$sd)
  expect_lt(f_ag$sd, f_cr$sd + 1e-4)
  ci <- drm_o3_profile_ci(f_cr)
  expect_true(is.finite(ci$estimate))
})

test_that("drm_o3_mode fallback finds a mode beyond 8 random-effect SDs", {
  # #2068: 32 successes in 32 trials with offset -20 and SD 1. A start of 800
  # makes Newton fail; the fallback used to stop at its search bound, 8.
  args <- list(beta = -20, theta = NULL, sd = 1, family = "binomial",
               Xm = matrix(1, 1L, 1L), zm = 1, ym = 32, trials = 32)
  mode_ref <- stats::uniroot(
    function(u) 32 * stats::plogis(20 - u) - u, c(10, 30), tol = 1e-12
  )$root
  expect_equal(mode_ref, 19.549, tolerance = 1e-4)
  m <- do.call(drm_o3_mode, c(args, list(u0 = 800)))
  expect_equal(m$uhat, mode_ref, tolerance = 1e-5)
  p <- stats::plogis(mode_ref - 20)
  expect_equal(m$tau, 1 / sqrt(1 + 32 * p * (1 - p)), tolerance = 1e-4)

  # With loading -1 the mode is at -19.549.
  args$zm <- -1
  mirror <- do.call(drm_o3_mode, c(args, list(u0 = -800)))
  expect_equal(mirror$uhat, -mode_ref, tolerance = 1e-5)
})

test_that("drm_o3_mode fallback keeps its answer for a mode inside 8 SDs", {
  # A start of 800 fails here too, but the mode is an ordinary one.
  args <- list(beta = 0.3, theta = NULL, sd = 0.8, family = "binomial",
               Xm = matrix(1, 3L, 1L), zm = rep(1, 3L), ym = c(1, 0, 1),
               trials = rep(1, 3L))
  mode_ref <- stats::uniroot(
    function(u) 2 - 3 * stats::plogis(0.3 + u) - u / 0.8^2, c(-3, 3), tol = 1e-12
  )$root
  expect_equal(do.call(drm_o3_mode, c(args, list(u0 = 800)))$uhat, mode_ref,
               tolerance = 1e-6)
  expect_equal(do.call(drm_o3_mode, c(args, list(u0 = 0)))$uhat, mode_ref,
               tolerance = 1e-6)
})

test_that("a zero-loading row does not change the quadrature mode or curvature", {
  # #2068: the second row does not depend on u, so the curvature is
  # 1 + 2 * 0.25 = 1.5 however many trials that row has.
  mode_with <- function(trials2) {
    drm_o3_mode(beta = 0, theta = NULL, sd = 1, family = "binomial",
                Xm = matrix(1, 2L, 1L), zm = c(1, 0), ym = c(1, 0),
                trials = c(2, trials2), u0 = 0)
  }
  for (trials2 in c(1, 1e4, 1e8, 2^40)) {
    m <- mode_with(trials2)
    expect_equal(m$uhat, 0, tolerance = 1e-8)
    expect_equal(m$tau, 1 / sqrt(1.5), tolerance = 1e-6)
  }
  # A cluster in which no row loads on u keeps the prior.
  none <- drm_o3_mode(beta = 0, theta = NULL, sd = 0.7, family = "binomial",
                      Xm = matrix(1, 2L, 1L), zm = c(0, 0), ym = c(1, 0),
                      trials = c(1, 1), u0 = 0)
  expect_equal(none$uhat, 0)
  expect_equal(none$tau, 0.7, tolerance = 1e-12)
})

test_that("drm_o3_mode flags a cycling Newton iteration and falls back to the true mode", {
  # One Bernoulli success with a fixed linear predictor of -10, unit loading and
  # random-effect SD 5. Undamped Newton from u = 0 alternates between ~0 and ~25
  # and never converges; the true mode solves 1 / (1 + exp(u - 10)) = u / 25.
  Xm <- matrix(1, 1L, 1L)
  m <- drm_o3_mode(beta = -10, theta = NULL, sd = 5, family = "binomial",
                   Xm = Xm, zm = 1, ym = 1, trials = 1, u0 = 0)
  score <- function(u) 1 / (1 + exp(u - 10)) - u / 25
  mode_ref <- stats::uniroot(score, c(5, 15), tol = 1e-12)$root
  expect_equal(mode_ref, 10.35, tolerance = 1e-3)
  expect_false(m$ok)   # Newton did not converge, so the fallback supplied the mode
  expect_equal(m$uhat, mode_ref, tolerance = 1e-4)
  expect_true(is.finite(m$tau) && m$tau > 0)
  # The previous behaviour kept the last cycling iterate, far from the mode.
  expect_lt(abs(m$uhat - mode_ref), 1e-3)
})

test_that("drm_o3_mode on a converging objective is unchanged by the non-convergence guard", {
  d <- binom_ri_data()
  idx <- which(d$g == 3L)
  args <- list(beta = c(-0.3, 0.7), theta = NULL, sd = 0.8, family = "binomial",
               Xm = d$X[idx, , drop = FALSE], zm = d$z[idx], ym = d$y[idx],
               trials = rep(1, length(idx)))
  m0 <- do.call(drm_o3_mode, c(args, list(u0 = 0)))
  m1 <- do.call(drm_o3_mode, c(args, list(u0 = 1.5)))
  # Same mode from different warm starts, and it is a stationary point of the
  # penalised conditional log-likelihood.
  expect_true(m0$ok)
  expect_true(m1$ok)
  expect_equal(m0$uhat, m1$uhat, tolerance = 1e-6)
  g <- function(u) -(drm_o3_cluster_ll(u, args$beta, NULL, "binomial", args$Xm,
                                       args$zm, args$ym, args$trials) +
                     stats::dnorm(u, 0, args$sd, log = TRUE))
  expect_equal(stats::optimize(g, c(-8 * 0.8, 8 * 0.8), tol = 1e-10)$minimum,
               m0$uhat, tolerance = 1e-5)
  expect_gt(m0$tau, 0)
})
