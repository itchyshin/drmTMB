# #1890 / #1966: the zero-inflated NB2 model with a mu random intercept and no
# sigma random effect is an accepted likelihood (test-zi-nbinom2*.R), so it is
# not refused up front. On this seed it must not report a clean convergence.

test_that("ZINB with mu RE and no sigma RE fits but is not reported converged", {
  set.seed(11261126)
  M <- 8
  ne <- 12
  id <- factor(rep(seq_len(M), each = ne))
  n <- length(id)
  x <- stats::rnorm(n)
  mu <- exp(0.3 + 0.2 * x)
  y <- stats::rnbinom(n, mu = mu, size = 4)
  y[stats::runif(n) < 0.12] <- 0L
  dat <- data.frame(y = y, x = x, id = id)

  fit <- drmTMB(
    bf(y ~ x + (1 | id), sigma ~ 1, zi ~ 1),
    family = nbinom2(),
    data = dat
  )
  expect_false(is_converged(fit))
  expect_true(convergence_status(fit) %in% c("degenerate", "boundary"))
})

test_that("the allowed ZINB sigma random-intercept q1 gate still fits", {
  set.seed(11261126)
  id <- factor(rep(seq_len(8), each = 12))
  n <- length(id)
  x <- stats::rnorm(n)
  y <- stats::rnbinom(n, mu = exp(0.3 + 0.2 * x), size = 4)
  y[stats::runif(n) < 0.12] <- 0L
  dat <- data.frame(y = y, x = x, id = id)
  expect_no_error(
    drmTMB(
      bf(y ~ x, sigma ~ 1 + (1 | id), zi ~ 1),
      family = nbinom2(),
      data = dat,
      control = drm_control(optimizer = list(iter.max = 80, eval.max = 80))
    )
  )
})
