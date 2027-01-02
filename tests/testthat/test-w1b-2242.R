testthat::test_that("is_diagonal_known_v is unit-invariant across response scales (#2242)", {
  is_diag <- drmTMB:::is_diagonal_known_v

  i <- seq_len(8L)
  v <- seq(0.03, 0.20, length.out = length(i))
  C <- 0.45^abs(outer(i, i, "-")) * outer(sqrt(v), sqrt(v))

  # Dense sampling covariance stays non-diagonal at unit, tiny, and large scales.
  testthat::expect_false(is_diag(C))
  testthat::expect_false(is_diag(C * (1e-4)^2))
  testthat::expect_false(is_diag(C * (1e-12)^2))
  testthat::expect_false(is_diag(C * (1e6)^2))

  # Exact diagonal matrices stay diagonal across scales and edge dimensions.
  testthat::expect_true(is_diag(diag(v)))
  testthat::expect_true(is_diag(diag(v * (1e-4)^2)))
  testthat::expect_true(is_diag(diag(v * (1e6)^2)))
  testthat::expect_true(is_diag(matrix(0, 4L, 4L)))
  testthat::expect_true(is_diag(matrix(0.05, 1L, 1L)))
  testthat::expect_true(is_diag(matrix(numeric(0), 0L, 0L)))

  # Floating-point off-diagonal noise of O(1e-15) relative to sqrt(v_i * v_j)
  # is still recognized as diagonal at any unit scale.
  for (s in c(1e-4, 1, 1e6)) {
    d <- v * s^2
    V_noisy <- diag(d) + 1e-15 * outer(sqrt(d), sqrt(d))
    diag(V_noisy) <- d
    testthat::expect_true(is_diag(V_noisy))
  }

  # Mixed variance scales do not mask a real off-diagonal correlation on smaller rows.
  V_mixed <- diag(c(1e8, 1e-4, 1e-4))
  V_mixed[2L, 3L] <- V_mixed[3L, 2L] <- 0.45 * 1e-4
  testthat::expect_false(is_diag(V_mixed))

  # Invalid or non-finite off-diagonal matrices stay non-diagonal for matrix validation.
  V_na_off <- diag(0.01, 3L)
  V_na_off[1L, 2L] <- V_na_off[2L, 1L] <- NA_real_
  testthat::expect_false(is_diag(V_na_off))

  V_inf_off <- diag(0.01, 3L)
  V_inf_off[1L, 2L] <- V_inf_off[2L, 1L] <- Inf
  testthat::expect_false(is_diag(V_inf_off))

  V_zero_diag_nz <- matrix(c(0, 1e-10, 1e-10, 1e-8), 2L, 2L)
  testthat::expect_false(is_diag(V_zero_diag_nz))

  V_neg_diag_nz <- matrix(c(-1e-8, 1e-10, 1e-10, 1e-8), 2L, 2L)
  testthat::expect_false(is_diag(V_neg_diag_nz))

  # An exact diagonal matrix with a missing diagonal variance keeps the diagonal path.
  V_na_diag <- diag(c(0.01, NA_real_, 0.02))
  testthat::expect_true(is_diag(V_na_diag))
})

testthat::test_that("rescaling response units preserves dense meta_V type and likelihood (#2242)", {
  i <- seq_len(32L)
  x <- cos(0.6 * i)
  dat <- data.frame(x = x, y = 0.4 + 0.2 * x + 0.3 * sin(1.2 * i))
  v <- seq(0.03, 0.20, length.out = length(i))
  C <- 0.45^abs(outer(i, i, "-")) * outer(sqrt(v), sqrt(v))

  s <- 1e-4
  V_orig <- C
  V_scaled <- C * s^2

  full <- drmTMB(
    bf(y ~ x + meta_V(V = V_orig), sigma ~ 1),
    family = gaussian(),
    data = dat
  )
  scaled <- drmTMB(
    bf(y ~ x + meta_V(V = V_scaled), sigma ~ 1),
    family = gaussian(),
    data = transform(dat, y = y * s)
  )

  testthat::expect_identical(full$model$V_known_type, "matrix")
  testthat::expect_identical(scaled$model$V_known_type, "matrix")
  testthat::expect_equal(scaled$model$V_known, V_scaled)

  chk_full <- check_drm(full)
  chk_scaled <- check_drm(scaled)
  row_full <- chk_full[chk_full$check == "known_sampling_covariance", , drop = FALSE]
  row_scaled <- chk_scaled[chk_scaled$check == "known_sampling_covariance", , drop = FALSE]
  testthat::expect_match(row_full$value, "type=matrix", fixed = TRUE)
  testthat::expect_match(row_scaled$value, "type=matrix", fixed = TRUE)

  at <- function(fit, scale) {
    theta <- fit$opt$par
    theta[names(theta) == "beta_mu"] <- c(0.4, 0.2) * scale
    theta[names(theta) == "beta_sigma"] <- log(0.45 * scale)
    -fit$obj$fn(theta) + nrow(dat) * log(scale)
  }

  ll_full <- at(full, 1)
  ll_scaled <- at(scaled, s)

  # Direct multivariate Gaussian oracle on the original scale.
  mu0 <- 0.4 + 0.2 * dat$x
  Omega_dense <- C + diag(0.45^2, nrow(dat))
  U_dense <- chol(Omega_dense)
  z_dense <- forwardsolve(t(U_dense), dat$y - mu0)
  ll_oracle_dense <- -0.5 * (
    nrow(dat) * log(2 * pi) +
      2 * sum(log(diag(U_dense))) +
      sum(z_dense^2)
  )
  ll_oracle_diag <- sum(stats::dnorm(
    dat$y,
    mean = mu0,
    sd = sqrt(diag(C) + 0.45^2),
    log = TRUE
  ))

  testthat::expect_equal(ll_full, ll_oracle_dense, tolerance = 1e-10)
  testthat::expect_equal(ll_scaled, ll_full, tolerance = 1e-10)
  testthat::expect_gt(abs(ll_scaled - ll_oracle_diag), 0.1)
})
