# The inflated-SE step of convergence_status() must not depend on where a
# predictor has its zero or on its units. The intercept of an uncentred
# predictor is the linear predictor extrapolated to predictor = 0; its large
# standard error says nothing about the fit.

test_that("the coefficient map removes the origin and the units of a column", {
  X <- cbind(`(Intercept)` = 1, year = c(2023, 2024, 2024, 2023), f = c(0, 1, 1, 1))
  A <- drm_predictor_free_map(X)
  expect_equal(A, rbind(c(1, 2023.5, 0.75), c(0, 1, 0), c(0, 0, 1)))

  # A column with more than three distinct values is scaled by its standard
  # deviation (divisor n), one with two or three by its range.
  x <- c(1, 2, 3, 6)
  A3 <- drm_predictor_free_map(cbind(1, x, c(5, 5, 9, 9), c(-1, 0, 1, 1)))
  expect_equal(
    A3,
    rbind(
      c(1, 3, 7, 0.25),
      c(0, sqrt(mean((x - 3)^2)), 0, 0),
      c(0, 0, 4, 0),
      c(0, 0, 0, 2)
    )
  )

  # Shifting and rescaling the year column (year2 = a + b * year) changes the
  # coefficients by a known linear map B, and leaves the transformed
  # covariance as it was.
  V <- solve(crossprod(X))
  a <- -5000
  b <- 1e6
  X2 <- X
  X2[, "year"] <- a + b * X[, "year"]
  B <- rbind(c(1, -a / b, 0), c(0, 1 / b, 0), c(0, 0, 1))
  V2 <- B %*% V %*% t(B)
  A2 <- drm_predictor_free_map(X2)
  expect_equal(A2 %*% V2 %*% t(A2), A %*% V %*% t(A), tolerance = 1e-8)

  # No intercept: units only.
  expect_equal(
    drm_predictor_free_map(cbind(c(0, 5, 10, 15))),
    matrix(sqrt(31.25))
  )
  # Intercept only: unchanged.
  expect_equal(drm_predictor_free_map(cbind(rep(1, 4))), matrix(1))
})

test_that("a raw calendar year reads converged and agrees with the centred fit", {
  set.seed(4201)
  n <- 300
  year <- sample(c(2023, 2024), n, replace = TRUE)
  dat <- data.frame(year = year, year_c = year - mean(year))
  dat$y <- stats::rpois(n, exp(1 + 0.8 * dat$year_c))
  fit_raw <- drmTMB(bf(y ~ year), family = stats::poisson(), data = dat)
  fit_cen <- drmTMB(bf(y ~ year_c), family = stats::poisson(), data = dat)

  expect_identical(convergence_status(fit_cen), "converged")
  expect_identical(convergence_status(fit_raw), "converged")
  expect_true(is_converged(fit_raw))
  expect_equal(as.numeric(logLik(fit_raw)), as.numeric(logLik(fit_cen)), tolerance = 1e-8)
  se_raw <- sqrt(diag(stats::vcov(fit_raw)))
  se_cen <- sqrt(diag(stats::vcov(fit_cen)))
  expect_equal(se_raw[["mu:year"]], se_cen[["mu:year_c"]], tolerance = 1e-4)
  # The raw intercept is the extrapolation to year 0: large, and not a fault.
  expect_gt(se_raw[["mu:(Intercept)"]], 50)
})

test_that("a change of units alone does not change the status", {
  set.seed(4202)
  n <- 300
  day <- as.numeric(sample(1:365, n, replace = TRUE))
  dat <- data.frame(day_c = day - mean(day))
  dat$tiny <- dat$day_c * 1e-6
  dat$y <- stats::rpois(n, exp(1 + 0.003 * dat$day_c))
  fit <- drmTMB(bf(y ~ day_c), family = stats::poisson(), data = dat)
  fit_tiny <- drmTMB(bf(y ~ tiny), family = stats::poisson(), data = dat)
  expect_identical(convergence_status(fit), "converged")
  expect_identical(convergence_status(fit_tiny), "converged")
})

test_that("nearly collinear predictors stay degenerate wherever their origin is", {
  set.seed(4203)
  n <- 300
  x1 <- stats::rnorm(n)
  x2 <- x1 + stats::rnorm(n, sd = 1e-6)
  dat <- data.frame(x1 = x1, x2 = x2, s1 = x1 + 2000, s2 = x2 + 2000)
  dat$y <- stats::rpois(n, exp(1 + 0.3 * x1))
  fit <- suppressWarnings(drmTMB(bf(y ~ x1 + x2), family = stats::poisson(), data = dat))
  fit_shifted <- suppressWarnings(
    drmTMB(bf(y ~ s1 + s2), family = stats::poisson(), data = dat)
  )
  expect_false(identical(convergence_status(fit), "converged"))
  expect_false(identical(convergence_status(fit_shifted), "converged"))
})

test_that("separation on an uncentred predictor stays flagged", {
  set.seed(4204)
  n <- 120
  year <- rep(c(2021, 2022, 2023, 2024), each = n / 4)
  succ <- ifelse(year >= 2023, 1L, 0L)
  dat <- data.frame(year = year, succ = succ, fail = 1L - succ)
  fit <- suppressWarnings(
    drmTMB(bf(cbind(succ, fail) ~ year), family = stats::binomial(), data = dat)
  )
  expect_false(identical(convergence_status(fit), "converged"))
})

test_that("a predictor in very large units does not read degenerate", {
  set.seed(4205)
  n <- 300
  day <- as.numeric(sample(1:365, n, replace = TRUE))
  dat <- data.frame(day_c = day - mean(day))
  dat$huge <- dat$day_c * 1e6
  dat$y <- stats::rpois(n, exp(1 + 0.003 * dat$day_c))
  fit <- drmTMB(bf(y ~ day_c), family = stats::poisson(), data = dat)
  fit_huge <- drmTMB(bf(y ~ huge), family = stats::poisson(), data = dat)
  expect_identical(convergence_status(fit_huge), "converged")
  expect_equal(
    sqrt(diag(stats::vcov(fit_huge)))[["mu:huge"]] * 1e6,
    sqrt(diag(stats::vcov(fit)))[["mu:day_c"]],
    tolerance = 1e-4
  )
})

test_that("the equilibrated inverse agrees with solve() and refuses a bad diagonal", {
  m <- matrix(c(2, 0.3, 0.3, 1), 2)
  expect_equal(drm_solve_equilibrated(m), solve(m), tolerance = 1e-12)
  expect_null(drm_solve_equilibrated(matrix(c(1, 0, 0, 0), 2)))
})

# Complete separation leaves every standard error huge. The rule used to
# compare them with the smallest one, so nothing stood out and the fit read
# "converged"; on a raw year only the extrapolated intercept gave it away.
test_that("complete separation is flagged, with a raw and with a centred year", {
  year <- rep(2015:2024, each = 15)
  succ <- 6L * (year >= 2020)
  dat <- data.frame(
    year = year,
    year_c = year - 2019.5,
    succ = succ,
    fail = 6L - succ,
    o = factor(1 + (year >= 2018) + (year >= 2021), ordered = TRUE)
  )
  fits <- suppressWarnings(list(
    drmTMB(bf(cbind(succ, fail) ~ year), family = beta_binomial(), data = dat),
    drmTMB(bf(cbind(succ, fail) ~ year_c), family = beta_binomial(), data = dat),
    drmTMB(bf(o ~ year), family = cumulative_logit(), data = dat),
    drmTMB(bf(o ~ year_c), family = cumulative_logit(), data = dat)
  ))
  for (fit in fits) {
    expect_false(identical(convergence_status(fit), "converged"))
    expect_false(is_converged(fit))
  }
})

test_that("a factor level with only successes stays flagged in any predictor units", {
  set.seed(5)
  n <- 150
  z <- stats::rnorm(n)
  f <- factor(rep(letters[1:3], 50))
  succ <- stats::rbinom(n, 6, stats::plogis(0.3 * z))
  succ[f == "c"] <- 6L
  for (scale in c(1, 1e4)) {
    dat <- data.frame(succ = succ, fail = 6L - succ, x = scale * z, f = f)
    fit <- suppressWarnings(drmTMB(
      bf(cbind(succ, fail) ~ x + f, sigma ~ x),
      family = beta_binomial(), data = dat
    ))
    expect_false(identical(convergence_status(fit), "converged"))
  }
})

# A sum or polynomial contrast of a three-level factor holds three values.
# Scaled by its standard deviation, the SE of a sparse separated level shrank
# below the cut and the fit read "converged".
test_that("a separated factor level is flagged with sum and polynomial contrasts", {
  one <- function(seed, contrast, n_rare) {
    set.seed(1000 + seed)
    n <- 160
    z <- stats::rnorm(n)
    f <- factor(c(rep("r", n_rare), rep(c("a", "b"), length.out = n - n_rare)))
    stats::contrasts(f) <- contrast(3)
    succ <- stats::rbinom(n, 6, stats::plogis(0.4 * z))
    succ[f == "r"] <- 6L
    suppressWarnings(drmTMB(
      bf(cbind(succ, fail) ~ z + f),
      family = beta_binomial(),
      data = data.frame(succ = succ, fail = 6L - succ, z = z, f = f)
    ))
  }
  expect_false(identical(convergence_status(one(1, stats::contr.sum, 2)), "converged"))
  expect_false(identical(convergence_status(one(9, stats::contr.sum, 4)), "converged"))
  expect_false(identical(convergence_status(one(36, stats::contr.poly, 40)), "converged"))
})
