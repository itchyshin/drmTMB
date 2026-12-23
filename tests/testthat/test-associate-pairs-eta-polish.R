# drm_pair_fit_eta() keeps one of three nlminb starts. At an interior optimum
# the three objectives tie at rounding error while the stopping points differ
# by about 1e-8, so the start `which.min()` kept depended on floating-point
# noise: on Apple Silicon associate_pairs(a, b) and associate_pairs(b, a)
# kept different starts and differed by 2e-8 in eta. The kept start is now
# polished onto the stationary point (drm_pair_polish_optimum()).

test_that("drm_pair_polish_optimum moves a near-optimal start onto the stationary point", {
  objective <- function(a) 403 + 0.5 * 95 * (a - 0.62)^2
  for (offset in c(-3e-8, 1e-8, 3e-8)) {
    expect_equal(
      drmTMB:::drm_pair_polish_optimum(objective, 0.62 + offset),
      0.62, tolerance = 1e-10
    )
  }
  hessian <- matrix(c(80, 25, 25, 40), 2L)
  target <- c(0.3, -0.2)
  objective_2 <- function(a) {
    403 + 0.5 * drop(crossprod(a - target, hessian %*% (a - target)))
  }
  expect_equal(
    drmTMB:::drm_pair_polish_optimum(objective_2, target + c(2e-8, -3e-8)),
    target, tolerance = 1e-10
  )
})

test_that("drm_pair_polish_optimum leaves a start alone when the step is not a small correction", {
  far <- function(a) 0.5 * 95 * (a - 0.62)^2
  expect_identical(drmTMB:::drm_pair_polish_optimum(far, 0.5), 0.5)
  maximum <- function(a) -0.5 * 95 * (a - 0.62)^2
  expect_identical(drmTMB:::drm_pair_polish_optimum(maximum, 0.62 + 1e-8), 0.62 + 1e-8)
  failed <- function(a) .Machine$double.xmax
  expect_identical(drmTMB:::drm_pair_polish_optimum(failed, 0.1), 0.1)
  expect_identical(drmTMB:::drm_pair_polish_optimum(far, 8 - 5e-5), 8 - 5e-5)
})

test_that("drm_pair_polish_optimum takes no step that raises the objective", {
  # The central-difference score at h = 1e-4 is not zero at the minimum of an
  # objective that is far from quadratic over h. Here the minimum is at 0 and
  # the Newton step from it is -1.6e-5, which raises the objective from 1 to
  # 1.012; the start has to stay where it is.
  steep <- function(a) exp(10000 * a) - 10000 * a
  expect_identical(drmTMB:::drm_pair_polish_optimum(steep, 0), 0)
  expect_lte(steep(drmTMB:::drm_pair_polish_optimum(steep, 1e-6)), steep(1e-6))
  # With the check switched off the same step is taken, so it is the check that
  # holds the start.
  moved <- drmTMB:::drm_pair_polish_optimum(steep, 0, rise_tol = Inf)
  expect_lt(moved, -1e-5)
  expect_gt(steep(moved), steep(0) + 0.01)
  # An objective that cannot be evaluated at the new point is not a decrease.
  # The hole is narrower than h, so the differences are finite and only the
  # new point falls in it.
  hole <- function(a) if (abs(a - 0.62) < 5e-9) NaN else 0.5 * 95 * (a - 0.62)^2
  expect_identical(drmTMB:::drm_pair_polish_optimum(hole, 0.62 + 1e-8), 0.62 + 1e-8)
  # A tie at rounding error is not a rise: the quadratic starts above still move.
  tied <- function(a) 403 + 0.5 * 95 * (a - 0.62)^2
  expect_identical(tied(0.62 + 1e-8), tied(0.62))
  expect_equal(drmTMB:::drm_pair_polish_optimum(tied, 0.62 + 1e-8), 0.62, tolerance = 1e-10)
})

test_that("the Bernoulli x Bernoulli estimate does not depend on which start is kept", {
  set.seed(20260724)
  n <- 320
  x <- stats::rnorm(n)
  z_1 <- stats::rnorm(n)
  z_2 <- 0.45 * z_1 + sqrt(1 - 0.45^2) * stats::rnorm(n)
  data <- data.frame(
    x = x,
    trait_binary_1 = as.integer(
      z_1 > stats::qnorm(stats::plogis(-0.25 + 0.55 * x), lower.tail = FALSE)
    ),
    trait_binary_2 = as.integer(
      z_2 > stats::qnorm(stats::plogis(0.15 - 0.45 * x), lower.tail = FALSE)
    )
  )
  binary_1 <- drmTMB(bf(mu = trait_binary_1 ~ x), family = binomial(), data = data)
  binary_2 <- drmTMB(bf(mu = trait_binary_2 ~ x), family = binomial(), data = data)
  forward <- associate_pairs(
    binary_1, binary_2, kernel = latent_normal(), association = ~1
  )
  reverse <- associate_pairs(
    binary_2, binary_1, kernel = latent_normal(), association = ~1
  )
  expect_identical(forward$status, "interior")

  # The raw starts are what made the old estimate order dependent: they tie in
  # the objective but stop at different alpha. How far apart they stop depends
  # on the platform, and they may coincide, so their spread is not asserted.
  # Starts displaced by hand around the estimate cover the case everywhere.
  starts <- c(
    as.vector(forward$diagnostics$multistart_alpha),
    forward$alpha + c(-1e-6, -3e-8, 3e-8, 1e-6)
  )

  # Polishing any of them gives the reported estimate.
  components <- forward$components
  loglik <- drmTMB:::drm_pair_loglikelihood_function(components)
  objective <- function(alpha) -loglik(alpha, components)
  polished <- vapply(
    starts, function(start) drmTMB:::drm_pair_polish_optimum(objective, start),
    numeric(1L)
  )
  expect_lt(max(polished) - min(polished), 1e-10)
  expect_equal(forward$alpha, polished[[1L]], tolerance = 1e-10)

  expect_equal(forward$eta, reverse$eta, tolerance = 1e-10)
  expect_lt(abs(forward$diagnostics$score), 1e-7)
})
