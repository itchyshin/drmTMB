# #1464, follow-up to #1462. A correct Gaussian-limit log likelihood
# can still hide lost shape derivatives or a non-finite Hessian.
w61_student_data <- function() {
  i <- seq_len(48)
  x <- sin(0.31 * i)
  data.frame(y = cos(0.7 * i) + 0.3 * x, x = x)
}

test_that("Student objective, score and curvature match Julia through the Gaussian limit", {
  # tools/drmjl-parity/student-limit/reference.jl uses DRModels and ForwardDiff.
  ref <- read.csv(test_path("fixtures", "w61-student-limit", "reference.csv"))
  expect_equal(ref$eta, c(-800, -2, log(98) + c(-1e-6, 1e-6), 8, 20,
                          40, 55, 400, 680, 710, 800), tolerance = 1e-14)
  d <- w61_student_data()
  fit <- drmTMB(bf(y ~ x, sigma ~ 1, nu ~ 1), student(), d,
                control = drm_control(se = FALSE))
  p <- fit$obj$par
  expect_identical(names(p), c("beta_mu", "beta_mu", "beta_sigma", "beta_nu"))
  z <- (d$y - 0.1 - 0.3 * d$x) * exp(0.4)
  # log f_t(z) = log phi(z) + (z^4 - 2*z^2 - 1)/(4*nu) + O(1/nu^2).
  # Divide by exp(-eta) so even a tiny derivative can't pass as zero.
  leading <- sum((z^4 - 2 * z^2 - 1) / 4)
  for (i in seq_len(nrow(ref))) {
    eta <- ref$eta[i]
    p[] <- c(0.1, 0.3, -0.4, eta)
    nll <- fit$obj$fn(p)
    g <- as.numeric(fit$obj$gr(p))
    H <- fit$obj$he(p)
    obs <- c(nll, g, H[upper.tri(H, diag = TRUE)])
    expected <- as.numeric(ref[i, -1L])
    label <- paste("eta_nu", eta)
    expect_true(all(is.finite(c(obs, H))), info = label)
    expect_equal(H, t(H), tolerance = 1e-11, info = label)
    expect_lt(max(abs(obs - expected)), 1e-10, label = label)
    if (eta >= 20 && eta <= 710) {
      shape <- c("g4", "h14", "h24", "h34", "h44")
      expect_equal(c(g[4], H[, 4]) / exp(-eta),
                   as.numeric(ref[i, shape]) / exp(-eta),
                   tolerance = 1e-10, info = label)
    }
    if (eta >= 40 && eta <= 710) {
      expect_equal(c(g[4], H[4, 4]) / exp(-eta), c(leading, -leading),
                   tolerance = 1e-11, info = label)
    }
  }
})

test_that("Student shape regression can cross both exponential limits on one tape", {
  d <- w61_student_data()
  d$group <- rep(c(-1, 0, 1), length.out = nrow(d))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1, nu ~ group), student(), d,
                control = drm_control(se = FALSE))
  p <- fit$obj$par
  # The first residual is exactly zero. The middle group always has nu = 8.
  p[names(p) == "beta_mu"] <- c(d$y[1], 0)
  p[names(p) == "beta_sigma"] <- 0
  z <- d$y - d$y[1]
  for (slope in c(800, -800, 0)) {
    p[names(p) == "beta_nu"] <- c(log(6), slope)
    nu <- 2 + exp(log(6) + slope * d$group)
    expected <- -sum(stats::dt(z, df = nu, log = TRUE))
    expect_equal(fit$obj$fn(p), expected, tolerance = 1e-11)
    expect_true(all(is.finite(fit$obj$gr(p))))
    H <- fit$obj$he(p)
    expect_true(all(is.finite(H)))
    t <- z^2 / nu
    expect_equal(H[1, 1], sum((1 + 1 / nu) * (1 - t) / (1 + t)^2),
                 tolerance = 1e-11)
  }
})

test_that("large Student residuals retain their tail even when nu is large", {
  d <- w61_student_data()
  d$y[1] <- 0
  fit <- drmTMB(bf(y ~ 1, sigma ~ 1, nu ~ 1), student(), d,
                control = drm_control(se = FALSE))
  p <- fit$obj$par
  # Hit |z| = 1 and z^2 = nu exactly, on both sides of the location.
  for (mu in c(-2, -1, 1, 2)) {
    p[] <- c(mu, 0, log(2))
    z <- d$y - mu
    u <- z^2 / 4
    expect_equal(fit$obj$fn(p), -sum(stats::dt(z, df = 4, log = TRUE)),
                 tolerance = 1e-12)
    expect_equal(fit$obj$he(p)[1, 1], sum(1.25 * (1 - u) / (1 + u)^2),
                 tolerance = 1e-11)
  }
  # Move z^2 / nu across the log1p ratio's series cutoff, then far above it.
  nu <- 2 + exp(40)
  for (u in c(0.000999, 0.001001, 4, 1e6)) {
    mu <- sqrt(u * nu)
    p[] <- c(mu, 0, 40)
    z <- d$y - mu
    expect_equal(fit$obj$fn(p), -sum(stats::dt(z, df = nu, log = TRUE)),
                 tolerance = 1e-12)
    expect_equal(as.numeric(fit$obj$gr(p))[1], -sum(z * (1 + 1 / nu) / (1 + z^2 / nu)),
                 tolerance = 1e-11)
    expect_true(all(is.finite(fit$obj$he(p))))
  }
})

test_that("Student tail curvature survives large residuals and large degrees of freedom", {
  d <- w61_student_data()
  fit <- drmTMB(bf(y ~ 1, sigma ~ 1, nu ~ 1), student(), d,
                control = drm_control(se = FALSE))
  p <- fit$obj$par
  # z^4 overflows in intermediate derivatives at the first two locations.
  # At the third, even z^2 overflows. The log likelihood is still finite.
  for (mu in c(1e85, 1e100, 1e160)) {
    p[] <- c(mu, 0, 400)
    nu <- 2 + exp(400)
    z <- d$y - mu
    u <- (z / sqrt(nu))^2
    expected <- -sum(stats::dt(z, df = nu, log = TRUE))
    expect_equal(fit$obj$fn(p) / expected, 1, tolerance = 1e-12)
    g <- as.numeric(fit$obj$gr(p))
    expect_equal(g[1] / -sum((1 + 1 / nu) * z / (1 + u)), 1, tolerance = 1e-11)
    H <- fit$obj$he(p)
    expect_true(all(is.finite(H)))
    expect_equal(H[1, 1] / sum((1 + 1 / nu) * (1 - u) / (1 + u)^2),
                 1, tolerance = 1e-11)
  }
})

test_that("binary mi() keeps the Student mixture and its derivatives at the limit", {
  d <- w61_student_data()
  d$tr <- as.integer(seq_len(nrow(d)) %% 5 < 2)
  d$y <- d$y + 0.5 * d$tr
  d$tr[c(4, 7, 23, 27, 36)] <- NA
  fit <- drmTMB(bf(y ~ x + mi(tr), sigma ~ 1, nu ~ 1), student(), d,
                impute = list(tr = impute_model(tr ~ x, family = binomial())),
                missing = miss_control(predictor = "model"),
                control = drm_control(se = FALSE))
  p <- fit$obj$par
  p[names(p) == "beta_mu"] <- c(0.1, 0.3, 0.5)
  p[names(p) == "beta_sigma"] <- -0.4
  p[names(p) == "beta_mi"] <- c(-0.1, 0.8)
  p[names(p) == "beta_nu"] <- 800
  pr <- plogis(-0.1 + 0.8 * d$x)
  mu <- 0.1 + 0.3 * d$x
  a <- (1 - pr) * dnorm(d$y, mu, exp(-0.4))
  b <- pr * dnorm(d$y, mu + 0.5, exp(-0.4))
  mass <- ifelse(is.na(d$tr), a + b, ifelse(d$tr == 0, a, b))
  expect_equal(fit$obj$fn(p), -sum(log(mass)), tolerance = 1e-11)
  expect_true(all(is.finite(fit$obj$gr(p))))
  expect_true(all(is.finite(fit$obj$he(p))))
})

test_that("Student value, score and curvature match dt() either side of the kernel switches", {
  d <- w61_student_data()
  fit <- drmTMB(bf(y ~ 1, sigma ~ 1, nu ~ 1), student(), d,
                control = drm_control(se = FALSE))
  p <- fit$obj$par
  nu <- 8
  # |z| = 1, z^2 = nu, z^2 / nu = 1e-3 and nu / z^2 = 1e-3; put the first
  # residual just below and just above each one, on both signs.
  cuts <- c(1, sqrt(nu), sqrt(nu * 1e-3), sqrt(nu / 1e-3))
  for (z0 in c(outer(cuts, c(-1, 1) * 1e-7 + 1))) {
    for (sign in c(-1, 1)) {
      mu <- d$y[1] - sign * z0
      z <- d$y - mu
      p[] <- c(mu, 0, log(nu - 2))
      w <- (nu + 1) / (nu + z^2)
      expect_equal(fit$obj$fn(p), -sum(stats::dt(z, df = nu, log = TRUE)),
                   tolerance = 1e-12)
      g <- as.numeric(fit$obj$gr(p))
      expect_equal(g[1:2], c(-sum(w * z), -sum(w * z^2 - 1)), tolerance = 1e-11)
      expect_equal(fit$obj$he(p)[1, 1], sum(w * (nu - z^2) / (nu + z^2)),
                   tolerance = 1e-11)
    }
  }
})
