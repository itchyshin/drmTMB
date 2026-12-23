# drmTMB#1994: tweedie::ptweedie stalls at power ~= 1.5; check_drm() inherits
# the cost through quantile residuals / residual_outliers.

test_that("tweedie power snap: anchor CDF matches the slow inversion pocket (#1994)", {
  testthat::skip_if_not_installed("tweedie")
  y <- 2.6225241194837228
  mu <- 2.8201164209613805
  phi <- 0.25804748439521585
  power_fit <- 1.499981052881473
  p_fit <- tweedie::ptweedie(y, mu = mu, phi = phi, power = power_fit)
  p_anchor <- tweedie::ptweedie(y, mu = mu, phi = phi, power = 1.5)
  # Same inversion pocket, not bitwise-identical CDFs; within quantile-residual scale.
  expect_equal(p_fit, p_anchor, tolerance = 5e-5)

  snapped <- drmTMB:::drm_tweedie_dpq_power_snap(power_fit)
  expect_equal(snapped, 1.5)
  expect_equal(
    drmTMB:::drm_tweedie_dpq_power_snap(c(1.49, 1.45, 1.51)),
    c(1.49, 1.45, 1.51)
  )
})

test_that("check_drm() on a clean tweedie fit stays fast when nu is near 1.5 (#1994)", {
  testthat::skip_if_not_installed("tweedie")
  set.seed(20285226)
  n <- 1000L
  G <- 100L
  g <- factor(rep_len(seq_len(G), n))
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  mu <- exp(0.5 + 0.5 * x)
  sig <- exp(0 + 0.3 * z)
  phi <- sig^2
  p <- 1.5
  lam <- mu^(2 - p) / (phi * (2 - p))
  N <- stats::rpois(n, lam)
  y <- vapply(
    seq_len(n),
    function(i) {
      if (N[i] == 0) {
        0
      } else {
        sum(stats::rgamma(
          N[i],
          shape = (2 - p) / (p - 1),
          scale = phi[i] * (p - 1) * mu[i]^(p - 1)
        ))
      }
    },
    0
  )
  dat <- data.frame(y = y, x = x, z = z)
  fast_control <- drm_control(se = FALSE)

  fit <- drmTMB(
    bf(y ~ x, sigma ~ z),
    family = tweedie(),
    data = dat,
    control = fast_control
  )
  nu_hat <- predict(fit, dpar = "nu")[1]
  expect_lt(abs(nu_hat - 1.5), 1e-4)
  expect_gt(abs(nu_hat - 1.5), 0)

  mu_hat <- predict(fit, dpar = "mu")
  sigma_hat <- predict(fit, dpar = "sigma")
  fd <- fitted_distribution(fit)
  nu_eval <- drmTMB:::drm_tweedie_dpq_power_snap(nu_hat)[1]
  expect_equal(nu_eval, 1.5)
  p_at_snap <- tweedie::ptweedie(
    dat$y, mu = mu_hat, phi = sigma_hat^2, power = nu_eval
  )
  expect_equal(fd$p(dat$y), p_at_snap)
  # The unsnapped power is the slow path, so compare it on three rows only.
  rows <- which(dat$y > 0)[1:3]
  p_at_fit <- tweedie::ptweedie(
    dat$y[rows], mu = mu_hat[rows], phi = sigma_hat[rows]^2, power = nu_hat
  )
  expect_equal(p_at_snap[rows], p_at_fit, tolerance = 5e-5)

  elapsed <- system.time({
    ck <- check_drm(fit)
  })[[3]]
  expect_lt(elapsed, 45)
  residual_row <- ck[ck$check == "residual_outliers", , drop = FALSE]
  expect_equal(residual_row$status, "ok")
})
