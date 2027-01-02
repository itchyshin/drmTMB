# Regression tests for itchyshin/drmTMB#2181: beta-binomial
# fitted_distribution() must assign zero mass outside the integer count
# support 0, 1, ..., trials, including on the log scale, and p()/q() must
# follow the same discrete-count conventions as pbinom()/qbinom().

fit_issue_2181_beta_binomial <- function() {
  dat <- data.frame(
    x = seq(-1, 1, length.out = 96),
    k = rep(c(1, 7, 2, 6, 3, 8, 4, 5), 12)
  )
  dat$fail <- 9 - dat$k
  fit <- drmTMB(
    bf(cbind(k, fail) ~ x, sigma ~ 1),
    family = beta_binomial(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  list(fit = fit, fd = fitted_distribution(fit), dat = dat)
}

test_that("beta_binomial fitted d() is zero outside integer support 0:trials", {
  obj <- fit_issue_2181_beta_binomial()
  fd <- obj$fd
  n <- nrow(fd$params)
  trials <- fd$params$trials
  expect_true(all(trials == 9))

  off_support <- c(-2, -1, -0.3, 0.7, 1.5, 9.3, 10, 11)
  for (k in off_support) {
    mass <- fd$d(k)
    expect_equal(length(mass), n)
    expect_true(all(mass == 0), info = paste("d(", k, ")"))
    log_mass <- fd$d(k, log = TRUE)
    expect_equal(length(log_mass), n)
    expect_true(all(is.infinite(log_mass) & log_mass < 0), info = paste("d(", k, ", log=TRUE)"))
  }

  # Issue fixture: first-row masses at -0.3, 0.7 and 9.3 must be zero.
  expect_equal(
    vapply(c(-0.3, 0.7, 9.3), function(k) fd$d(k)[1], numeric(1)),
    c(0, 0, 0)
  )
})

test_that("beta_binomial fitted d() is positive at boundaries 0 and trials and on interior counts", {
  obj <- fit_issue_2181_beta_binomial()
  fd <- obj$fd
  n <- nrow(fd$params)

  mass0 <- fd$d(0)
  mass9 <- fd$d(9)
  expect_equal(length(mass0), n)
  expect_true(all(mass0 > 0))
  expect_true(all(mass9 > 0))

  interior <- fd$d(4)
  expect_true(all(interior > 0))
  expect_equal(fd$d(4, log = TRUE), log(interior), tolerance = 1e-12)

  support_mass <- vapply(0:9, function(k) fd$d(k), numeric(n))
  expect_equal(rowSums(support_mass), rep(1, n), tolerance = 1e-10)

  log0 <- fd$d(0, log = TRUE)
  expect_true(all(is.finite(log0)))
  expect_equal(log0, log(mass0), tolerance = 1e-12)
})

test_that("beta_binomial fitted d/p/q accept vectorized mixed support and recycle scalars", {
  obj <- fit_issue_2181_beta_binomial()
  fd <- obj$fd
  n <- nrow(fd$params)

  y <- rep(c(-0.3, 0, 0.7, 1, 4, 9, 9.3, 10), length.out = n)
  mass <- fd$d(y)
  expect_equal(length(mass), n)
  on_support <- y %in% 0:9
  expect_true(all(mass[!on_support] == 0))
  expect_true(all(mass[on_support] > 0))
  expect_equal(fd$d(y, log = TRUE)[!on_support], rep(-Inf, sum(!on_support)))

  expect_equal(length(fd$d(-0.3)), n)
  expect_equal(length(fd$p(0.7)), n)
  expect_equal(length(fd$q(0.5)), n)
  expect_equal(fd$p(0.7), fd$p(0))
  expect_equal(fd$d(0), fd$d(rep(0, n)))
})

test_that("beta_binomial fitted p() matches discrete-count CDF conventions", {
  obj <- fit_issue_2181_beta_binomial()
  fd <- obj$fd
  n <- nrow(fd$params)

  expect_equal(fd$p(-1), rep(0, n))
  expect_equal(fd$p(-0.3), rep(0, n))
  expect_equal(fd$p(0.7), fd$p(0))
  expect_equal(fd$p(8.9), fd$p(8))
  expect_equal(fd$p(9), rep(1, n))
  expect_equal(fd$p(9.3), rep(1, n))
  expect_equal(fd$p(10), rep(1, n))
  expect_true(all(is.na(fd$p(NA_real_))))
  y_na <- rep(1, n)
  y_na[1] <- NA_real_
  y_na[2] <- -0.3
  y_na[3] <- 0.7
  p_na <- fd$p(y_na)
  expect_true(is.na(p_na[1]))
  expect_equal(p_na[2], 0)
  expect_equal(p_na[3], fd$p(0)[3])

  # CDF at integer k equals the cumulative sum of d() on 0:k.
  cdf4 <- fd$p(4)
  summed <- Reduce(`+`, lapply(0:4, function(k) fd$d(k)))
  expect_equal(cdf4, summed, tolerance = 1e-10)
})

test_that("beta_binomial fitted q() is the discrete right inverse on [0, 1]", {
  obj <- fit_issue_2181_beta_binomial()
  fd <- obj$fd
  n <- nrow(fd$params)
  trials <- fd$params$trials

  expect_equal(fd$q(0), rep(0, n))
  expect_equal(fd$q(1), trials)

  u <- c(0.01, 0.25, 0.5, 0.75, 0.99)
  for (a in u) {
    q_val <- fd$q(rep(a, n))
    expect_true(all(q_val >= 0 & q_val <= trials))
    expect_true(all(fd$p(q_val) >= a - 1e-10))
    left <- q_val > 0
    if (any(left)) {
      expect_true(all(fd$p(q_val[left] - 1) < a))
    }
  }

  expect_true(all(is.nan(fd$q(-0.1))))
  expect_true(all(is.nan(fd$q(1.1))))
  expect_true(all(is.na(fd$q(NA_real_)) & !is.nan(fd$q(NA_real_))))
})

test_that("beta_binomial fitted d()/p() accept counts that are integers up to rounding", {
  obj <- fit_issue_2181_beta_binomial()
  fd <- obj$fd

  k <- 0.1 * 3 * 10
  expect_false(k == 3)
  expect_equal(fd$d(k), fd$d(3))
  expect_equal(fd$d(k, log = TRUE), fd$d(3, log = TRUE))
  expect_equal(fd$p(3 - 1e-12), fd$p(3))
})

test_that("beta_binomial fitted d() of an empty count is empty, as dbinom()", {
  fd <- fit_issue_2181_beta_binomial()$fd
  expect_identical(fd$d(numeric(0)), numeric(0))
})
