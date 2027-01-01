# Regression tests for heritability()/icc()/repeatability() using fitted
# clamped sigma(fit) and carrying the clamp through the delta-method gradient
# (refs DRModels.jl#2138, DRModels.jl#2059).

test_that("heritability(), icc(), and repeatability() use clamped sigma(fit) and carry clamp into delta SE", {
  set.seed(2059L)
  G <- 25L
  m <- 12L
  grp <- factor(rep(seq_len(G), each = m))
  b <- rnorm(G, sd = 0.05)
  y <- 1.0 + b[grp] + rnorm(G * m, sd = 0.05)
  dat <- data.frame(y = y, grp = grp)

  # Set logsigma_clamp so the fitted beta_sigma (~log(0.05) = -3.0) sits inside
  # the lower soft-clamp bend (lo = -2.2, hi = 2.0, margin = 0.5).
  fit <- drmTMB(
    bf(y ~ 1 + (1 | grp), sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(logsigma_clamp = c(-2.2, 2.0))
  )
  expect_true(is_converged(fit))

  beta_sigma_raw <- unname(fit$coefficients$sigma[["(Intercept)"]])
  b0_clamped <- drmTMB:::drm_clamped_sigma_eta(fit, "sigma", beta_sigma_raw)
  # Confirm the clamp is genuinely active at the optimum.
  expect_gt(abs(b0_clamped - beta_sigma_raw), 1e-3)

  sd_mu <- unname(fit$sdpars$mu[[1L]])
  sig_vec <- as.numeric(stats::sigma(fit))
  expect_true(all(abs(sig_vec - sig_vec[[1L]]) < 1e-12))
  sig_fit <- sig_vec[[1L]]
  expected_est <- sd_mu^2 / (sd_mu^2 + sig_fit^2)
  unclamped_est <- sd_mu^2 / (sd_mu^2 + exp(2 * beta_sigma_raw))
  expect_gt(abs(expected_est - unclamped_est), 1e-3)

  h <- heritability(fit)
  i <- icc(fit)
  r <- repeatability(fit)
  expect_equal(h$estimate, expected_est, tolerance = 1e-12)
  expect_equal(i$estimate, expected_est, tolerance = 1e-12)
  expect_equal(r$estimate, expected_est, tolerance = 1e-12)

  # Verify the delta-method SE carries d(softclamp(beta_sigma))/d(beta_sigma).
  eps <- 1e-6
  dc <- (
    drmTMB:::drm_clamped_sigma_eta(fit, "sigma", beta_sigma_raw + eps) -
      drmTMB:::drm_clamped_sigma_eta(fit, "sigma", beta_sigma_raw - eps)
  ) / (2 * eps)
  expect_lt(dc, 0.99)
  expect_gt(dc, 0)

  # For r = v_mu / (v_mu + v_e) with log(v_mu) = 2*log_sd_mu,
  # log(v_e) = 2*c(beta_sigma):
  # dr/d(log_sd_mu) = 2 * r * (1 - r),
  # dr/d(beta_sigma) = -2 * r * (1 - r) * dc.
  pos_mu <- which(names(fit$opt$par) == "log_sd_mu")[[1L]]
  pos_sig <- which(names(fit$opt$par) == "beta_sigma")[[1L]]
  cov_sub <- fit$sdr$cov.fixed[c(pos_mu, pos_sig), c(pos_mu, pos_sig), drop = FALSE]
  grad_clamped <- c(2 * expected_est * (1 - expected_est), -2 * expected_est * (1 - expected_est) * dc)
  grad_unclamped <- c(2 * expected_est * (1 - expected_est), -2 * expected_est * (1 - expected_est))
  se_expected <- sqrt(as.numeric(t(grad_clamped) %*% cov_sub %*% grad_clamped))
  se_unclamped <- sqrt(as.numeric(t(grad_unclamped) %*% cov_sub %*% grad_unclamped))

  expect_equal(h$se, se_expected, tolerance = 1e-6)
  expect_gt(abs(h$se - se_unclamped), 1e-5)
})
