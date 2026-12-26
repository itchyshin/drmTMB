# DRModels.jl uses r = exp(-2 * eta_sigma). Probe the objective returned
# by the public fit so the same AD tape crosses both numerical switches.
w26b_counts <- c(0, 0, 0, 1, 1, 1, 2, 2, 3, 5, 8, 16)

w26b_fit <- function(hurdle = FALSE) {
  dat <- data.frame(y = w26b_counts)
  control <- drm_control(se = FALSE, logsigma_clamp = NULL)
  if (hurdle) {
    drmTMB(bf(y ~ 1, sigma ~ 1, hu ~ 1), family = truncated_nbinom2(),
           data = dat, control = control)
  } else {
    drmTMB(bf(y ~ 1, sigma ~ 1), family = nbinom2(),
           data = dat, control = control)
  }
}

w26b_probe <- function(fit, eta, ls) {
  p <- fit$obj$par
  p[["beta_mu"]] <- eta
  p[["beta_sigma"]] <- ls
  if ("beta_zi" %in% names(p)) p[["beta_zi"]] <- qlogis(0.25)
  expect_equal(fit$obj$report(p)$log_sigma[[1]], ls)
  ll <- -fit$obj$fn(p)
  score <- setNames(-as.numeric(fit$obj$gr(p)), names(p))
  expect_true(all(is.finite(c(ll, score))))
  list(ll = ll, mu = score[["beta_mu"]], sigma = score[["beta_sigma"]])
}

test_that("NB2 fitted logLik and scores follow the inverse-square size convention", {
  fit <- w26b_fit()
  y <- w26b_counts
  mu <- exp(unname(coef(fit, "mu")[[1]]))
  size <- exp(-2 * coef(fit, "sigma")[[1]])
  expect_equal(fit$opt$convergence, 0L)
  expect_equal(as.numeric(logLik(fit)),
               sum(stats::dnbinom(y, size = size, mu = mu, log = TRUE)),
               tolerance = 1e-10)

  for (mu in c(1e-7, 2, 1e5)) {
    for (ls in c(-2, 0, 2)) {
      got <- w26b_probe(fit, log(mu), ls)
      r <- exp(-2 * ls)
      ref <- sum(stats::dnbinom(y, size = r, mu = mu, log = TRUE))
      # Differentiate the size parameterization independently of the
      # count-product series. The chain rule gives dr/dlog_sigma = -2r.
      dr <- digamma(y + r) - digamma(r) - log1p(mu / r) + (mu - y) / (r + mu)
      expect_equal(got$ll, ref, tolerance = 1e-9)
      expect_equal(got$mu, sum((y - mu) / (1 + mu / r)), tolerance = 1e-10)
      expect_equal(got$sigma, -2 * r * sum(dr), tolerance = 1e-10)
    }
  }
})

test_that("NB2 values and scores agree with finite sums across both switches", {
  fit <- w26b_fit()
  y <- w26b_counts
  # Empty products for zeros and ones contribute nothing to either sum.
  j <- unlist(lapply(y, function(k) seq_len(max(0, k - 1))))
  mu <- 2.5
  for (cut in c(1e-2 / c(1, 2, 16), exp(-18) / mu)) {
    for (a in cut * c(1 - 1e-7, 1, 1 + 1e-7)) {
      got <- w26b_probe(fit, log(mu), log(a) / 2)
      x <- a * mu
      norm <- log1p(x) / a
      ll <- sum(y * (log(mu) - log1p(x)) - lgamma(y + 1) - norm) +
        sum(log1p(j * a))
      ds <- 2 * (sum(j * a / (1 + j * a)) +
        sum(norm - (mu + y * x) / (1 + x)))
      expect_lt(abs(got$ll - ll), 1e-10)
      expect_lt(abs(got$mu - sum((y - mu) / (1 + x))), 1e-10)
      expect_lt(abs(got$sigma - ds), 1e-10)
    }
  }
})

test_that("NB2 approaches Poisson smoothly through dispersion underflow", {
  fit <- w26b_fit()
  y <- w26b_counts
  mu <- 3
  target <- sum(stats::dpois(y, mu, log = TRUE))
  # First-order log likelihood correction is alpha/2 * ((y-mu)^2 - y).
  slope <- sum((y - mu)^2 - y)
  errors <- vapply(c(-6, -9, -12, -15, -20, -177, -400), function(ls) {
    got <- w26b_probe(fit, log(mu), ls)
    a <- exp(2 * ls)
    expect_equal(got$mu, sum((y - mu) / (1 + a * mu)), tolerance = 1e-12)
    expect_lte(abs(got$sigma - a * slope), 1e4 * a^2 + 1e-14)
    abs(got$ll - target)
  }, numeric(1))
  expect_true(all(diff(errors) <= 1e-12))
  expect_lt(max(errors[4:7]), 1e-10)
})

test_that("hurdle NB2 preserves the positive normalizer at tiny means", {
  fit <- w26b_fit(hurdle = TRUE)
  y <- w26b_counts
  for (eta in c(-90, log(2), log(100))) {
    for (ls in c(0, -15, -400)) {
      got <- w26b_probe(fit, eta, ls)
      mu <- exp(eta)
      a <- exp(2 * ls)
      # At -400 even the size overflows. At -15 the small NB correction
      # still matters for mu = 100, so retain the first-order correction.
      if (ls == 0) {
        mass <- stats::dnbinom(y, size = 1, mu = mu, log = TRUE)
        p0 <- -log1p(mu)
      } else {
        mass <- stats::dpois(y, mu, log = TRUE) + a / 2 * ((y - mu)^2 - y)
        p0 <- -mu + a * mu^2 / 2
      }
      ll <- sum(ifelse(y == 0, log(0.25),
                       log(0.75) + mass - log(-expm1(p0))))
      score <- sum((y[y > 0] - mu / (-expm1(p0))) / (1 + a * mu))
      expect_lt(abs(got$ll - ll), 1e-9)
      expect_lt(abs(got$mu - score), 1e-9)
    }
  }
})
