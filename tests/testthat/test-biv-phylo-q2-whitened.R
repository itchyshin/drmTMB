test_that("biv_gaussian q=2 constant-SD phylo whitening matches exact dense NLL, SE, and BLUPs", {
  skip_if_not_installed("ape")
  set.seed(20261212)
  tr <- ape::rcoal(30)
  V <- ape::vcv(tr)
  Vn <- V / max(diag(V))
  sp_levels <- rownames(Vn)
  n_per <- 4L
  species <- rep(sp_levels, each = n_per)
  n <- length(species)
  x <- stats::rnorm(n)
  L_v <- t(chol(Vn))
  u_shared <- as.numeric(L_v %*% stats::rnorm(length(sp_levels)))
  u1 <- 1.2 * u_shared
  u2 <- 0.04 * u_shared
  idx <- match(species, sp_levels)
  y1 <- -0.2 + 0.5 * x + u1[idx] + stats::rnorm(n, sd = 0.85)
  y2 <- -0.2 - 0.3 * x + u2[idx] + stats::rnorm(n, sd = 0.55)
  d <- data.frame(y1 = y1, y2 = y2, x = x, species = species)

  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | p | species, tree = tr),
      mu2 = y2 ~ x + phylo(1 | p | species, tree = tr),
      sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = d
  )

  expect_equal(fit$opt$convergence, 0L)

  par <- fit$obj$env$last.par.best[fit$obj$env$lfixed()]
  pnames <- names(par)
  i_mu1 <- which(pnames == "beta_mu1")
  i_mu2 <- which(pnames == "beta_mu2")
  i_s1  <- which(pnames == "beta_sigma1")
  i_s2  <- which(pnames == "beta_sigma2")
  i_r12 <- which(pnames == "beta_rho12")
  i_lsd <- which(pnames == "log_sd_phylo")
  i_eta <- which(pnames == "eta_cor_phylo")

  X <- cbind(1, d$x)
  C_obs <- Vn[idx, idx]
  nll_dense <- function(p) {
    s1 <- exp(p[i_lsd[1]]); s2 <- exp(p[i_lsd[2]])
    r <- 0.999999 * tanh(p[i_eta])
    sig1 <- exp(p[i_s1]); sig2 <- exp(p[i_s2])
    rho12 <- 0.999999 * tanh(p[i_r12])
    S11 <- s1^2 * C_obs + diag(sig1^2, n)
    S12 <- (s1 * s2 * r) * C_obs + diag(rho12 * sig1 * sig2, n)
    S22 <- s2^2 * C_obs + diag(sig2^2, n)
    Sigma <- rbind(cbind(S11, S12), cbind(t(S12), S22))
    res <- c(d$y1 - X %*% p[i_mu1], d$y2 - X %*% p[i_mu2])
    L <- chol(Sigma)
    0.5 * (2 * n * log(2 * pi) + 2 * sum(log(diag(L))) + sum(forwardsolve(t(L), res)^2))
  }

  # 1. Marginal NLL matches exact dense NLL at the MLE and near both +/-1 correlation caps
  expect_equal(as.numeric(fit$obj$fn(par)), nll_dense(par), tolerance = 1e-8)
  for (eta_test in c(0.5, 8.0, -8.0)) {
    p_test <- par
    p_test[i_eta] <- eta_test
    expect_equal(as.numeric(fit$obj$fn(p_test)), nll_dense(p_test), tolerance = 1e-8)
  }

  # 2. SE(mu1:(Intercept)) matches exact dense Hessian SE at an interior correlation
  p_int <- par; p_int[i_eta] <- 0.5
  H_dense <- stats::optimHess(p_int, nll_dense)
  H_tmb <- stats::optimHess(p_int, fit$obj$fn, fit$obj$gr)
  expect_equal(
    sqrt(diag(solve(H_tmb)))[i_mu1[1]],
    sqrt(diag(solve(H_dense)))[i_mu1[1]],
    tolerance = 1e-6
  )

  # 3. Verify ranef() back-transformation matches exact dense Gaussian BLUPs on the u-scale
  s1 <- exp(par[i_lsd[1]]); s2 <- exp(par[i_lsd[2]])
  r <- 0.999999 * tanh(par[i_eta])
  sig1 <- exp(par[i_s1]); sig2 <- exp(par[i_s2])
  rho12 <- 0.999999 * tanh(par[i_r12])
  S11 <- s1^2 * C_obs + diag(sig1^2, n)
  S12 <- (s1 * s2 * r) * C_obs + diag(rho12 * sig1 * sig2, n)
  S22 <- s2^2 * C_obs + diag(sig2^2, n)
  Sigma <- rbind(cbind(S11, S12), cbind(t(S12), S22))
  res <- c(d$y1 - X %*% par[i_mu1], d$y2 - X %*% par[i_mu2])
  alpha <- solve(Sigma, res)
  C_tip_obs <- Vn[, idx, drop = FALSE]
  blup1 <- as.numeric(s1^2 * (C_tip_obs %*% alpha[seq_len(n)]) +
    (s1 * s2 * r) * (C_tip_obs %*% alpha[n + seq_len(n)]))
  blup2 <- as.numeric((s1 * s2 * r) * (C_tip_obs %*% alpha[seq_len(n)]) +
    s2^2 * (C_tip_obs %*% alpha[n + seq_len(n)]))
  re <- ranef(fit)[[1]]
  t1 <- re$terms[[1]][paste0("mu1:", sp_levels)]
  t2 <- re$terms[[2]][paste0("mu2:", sp_levels)]
  expect_equal(unname(t1), blup1, tolerance = 1e-5)
  expect_equal(unname(t2), blup2, tolerance = 1e-5)
})
