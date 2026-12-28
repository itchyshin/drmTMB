# refs #2225: Gaussian exceedance must not lose positive upper-tail mass when
# the lower-tail CDF rounds to 1.

test_that("gaussian: extreme upper-tail exceedance uses direct survival (#2225)", {
  data <- data.frame(y = stats::qnorm(stats::ppoints(40)))
  fit <- drmTMB(bf(y ~ 1, sigma ~ 1), family = gaussian(), data = data)
  p <- fitted_distribution(fit)$params
  threshold <- p$mu[1] + 9 * p$sigma[1]
  exc <- exceedance(fit, threshold)[1]
  direct <- stats::pnorm(
    threshold,
    mean = p$mu[1],
    sd = p$sigma[1],
    lower.tail = FALSE
  )
  expect_equal(exc, direct, tolerance = 0)
  expect_gt(exc, 0)
})

test_that("gaussian: per-row thresholds and metadata are preserved (#2225)", {
  set.seed(22251228)
  n <- 6
  x <- stats::rnorm(n)
  dat <- data.frame(y = 0.3 * x + stats::rnorm(n), x = x)
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  fd <- fitted_distribution(fit)
  mu_hat <- fd$params$mu
  sig_hat <- fd$params$sigma
  threshold <- mu_hat + c(2, 3, 4, 5, 6, 9) * sig_hat

  exc <- exceedance(fit, threshold = threshold)
  expect_equal(length(exc), n)
  expect_identical(attr(exc, "calibrated"), FALSE)
  expect_identical(attr(exc, "lower.tail"), FALSE)
  expect_equal(attr(exc, "threshold"), threshold)

  direct <- stats::pnorm(threshold, mu_hat, sig_hat, lower.tail = FALSE)
  expect_equal(as.numeric(exc), direct, tolerance = 0)
})

test_that("gaussian: lower-tail exceedance still uses the lower CDF (#2225)", {
  data <- data.frame(y = stats::qnorm(stats::ppoints(40)))
  fit <- drmTMB(bf(y ~ 1, sigma ~ 1), family = gaussian(), data = data)
  p <- fitted_distribution(fit)$params
  threshold <- p$mu[1] - 9 * p$sigma[1]
  exc_lower <- exceedance(fit, threshold, lower.tail = TRUE)
  expect_identical(attr(exc_lower, "lower.tail"), TRUE)
  expect_equal(
    as.numeric(exc_lower),
    stats::pnorm(threshold, p$mu, p$sigma),
    tolerance = 0
  )
  exc_upper <- exceedance(fit, threshold)
  expect_equal(as.numeric(exc_lower) + as.numeric(exc_upper), rep(1, nrow(data)))
})

test_that("biv_gaussian: extreme marginal upper-tail exceedance uses direct survival (#2225)", {
  set.seed(22251228)
  n <- 30
  x <- stats::rnorm(n)
  dat <- data.frame(
    y1 = 0.4 + 0.5 * x + stats::rnorm(n, sd = 0.9),
    y2 = -0.1 + 0.2 * x + stats::rnorm(n, sd = 1.1),
    x = x
  )
  fit <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
    family = biv_gaussian(),
    data = dat
  )
  for (resp in c(1L, 2L)) {
    fd <- fitted_distribution(fit, response = resp)
    threshold <- fd$params$mu + 9 * fd$params$sigma
    exc <- exceedance(fit, threshold = threshold, response = resp)
    direct <- stats::pnorm(
      threshold,
      fd$params$mu,
      fd$params$sigma,
      lower.tail = FALSE
    )
    expect_equal(as.numeric(exc), direct, tolerance = 0)
    expect_true(all(exc > 0))
  }
})

test_that("biv_gaussian phylo corpair: extreme marginal upper-tail exceedance (#2225)", {
  skip_if_not_installed("ape")
  set.seed(22251229)
  tr <- ape::rcoal(20)
  V <- ape::vcv(tr)
  Vn <- V / max(diag(V))
  sp_levels <- rownames(Vn)
  n_per <- 3L
  species <- rep(sp_levels, each = n_per)
  n <- length(species)
  x <- stats::rnorm(n)
  d <- data.frame(
    y1 = stats::rnorm(n),
    y2 = stats::rnorm(n),
    x = x,
    species = species
  )
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | p | species, tree = tr),
      mu2 = y2 ~ x + phylo(1 | p | species, tree = tr),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1
    ),
    family = biv_gaussian(),
    data = d
  )
  expect_equal(fit$opt$convergence, 0L)
  fd <- fitted_distribution(fit, response = 1)
  threshold <- fd$params$mu[1] + 9 * fd$params$sigma[1]
  exc <- exceedance(fit, threshold = threshold, response = 1)[1]
  direct <- stats::pnorm(
    threshold,
    fd$params$mu[1],
    fd$params$sigma[1],
    lower.tail = FALSE
  )
  expect_equal(exc, direct, tolerance = 0)
  expect_gt(exc, 0)
})

test_that("discrete exceedance upper tail is unchanged on a non-Gaussian family (#2225)", {
  set.seed(1)
  n <- 25
  x <- stats::rnorm(n)
  y <- stats::rpois(n, lambda = exp(0.2 + 0.3 * x))
  fit <- drmTMB(bf(y ~ x), family = poisson(), data = data.frame(y = y, x = x))
  threshold <- 12
  exc <- exceedance(fit, threshold = threshold)
  fd <- fitted_distribution(fit)
  expect_equal(as.numeric(exc), 1 - fd$p(rep(threshold, n)))
})