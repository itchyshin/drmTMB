# qq_plot()/worm_plot() read drm_quantile_residual_qq_data() (#1460).

nonfinite_fit <- function() {
  set.seed(2026111801L)
  n <- 200L
  dat <- data.frame(x = stats::rnorm(n))
  dat$y <- 2 + 0.3 * dat$x + stats::rnorm(n, sd = 0.4)
  dat$y[c(3L, 7L, 11L)] <- NA
  drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    missing = miss_control(response = "include")
  )
}

test_that("missing responses are not reported as dropped misfit points", {
  fit <- nonfinite_fit()
  drmTMB:::drm_reset_adequacy_warning_state()
  expect_no_warning(qd <- drmTMB:::drm_quantile_residual_qq_data(fit))
  expect_identical(nrow(qd), 197L)
})

test_that("gaussian extreme tails stay finite in quantile residuals (#2223)", {
  fit <- nonfinite_fit()
  fit$model$y[1L] <- 1e6
  drmTMB:::drm_reset_adequacy_warning_state()
  expect_no_warning(qd <- drmTMB:::drm_quantile_residual_qq_data(fit))
  expect_identical(nrow(qd), 197L)
  qr <- residuals(fit, type = "quantile")
  expect_true(is.finite(qr[1L]))
})

test_that("a genuinely non-finite quantile residual is dropped with a warning", {
  set.seed(1460)
  dat <- data.frame(y = stats::rpois(197L, 3))
  fit <- drmTMB(bf(y ~ 1), family = stats::poisson(), data = dat)
  fit$model$y[1L] <- 1e6
  drmTMB:::drm_reset_adequacy_warning_state()
  expect_warning(
    qd <- drmTMB:::drm_quantile_residual_qq_data(fit),
    regexp = "1 of 197 residual"
  )
  expect_identical(nrow(qd), 196L)
})

test_that("points keep the quantiles of the full sample when one is infinite", {
  set.seed(14601)
  dat <- data.frame(y = stats::rpois(197L, 3))
  fit <- drmTMB(bf(y ~ 1), family = stats::poisson(), data = dat)
  grid <- stats::qnorm(stats::ppoints(197L))
  fit$model$y[1L] <- 1e6
  qd <- suppressWarnings(drmTMB:::drm_quantile_residual_qq_data(fit))
  expect_identical(qd$rank, 1:196)
  expect_equal(qd$theoretical, grid[1:196])

  set.seed(14602)
  dat2 <- data.frame(y = stats::rpois(197L, 3))
  fit2 <- drmTMB(bf(y ~ 1), family = stats::poisson(), data = dat2)
  fit2$model$y[1L] <- 1e6
  qd <- suppressWarnings(drmTMB:::drm_quantile_residual_qq_data(fit2))
  expect_identical(qd$rank, 1:196)
  expect_equal(qd$theoretical, grid[1:196])
  expect_false(is.unsorted(qd$sample))
})

test_that("an undefined quantile residual has no rank and is reported", {
  fit <- nonfinite_fit()
  local_mocked_bindings(
    drm_quantile_residuals = function(object, ...) {
      z <- seq(-2, 2, length.out = 200L)
      z[c(3L, 7L, 11L)] <- NA
      z[1L] <- NaN
      z[200L] <- Inf
      z
    },
    .package = "drmTMB"
  )
  drmTMB:::drm_reset_adequacy_warning_state()
  expect_warning(
    qd <- drmTMB:::drm_quantile_residual_qq_data(fit),
    regexp = "1 of these is undefined"
  )
  expect_identical(qd$rank, 1:195)
  expect_equal(qd$theoretical, stats::qnorm(stats::ppoints(196L))[1:195])
})

test_that("each envelope rank has one theoretical quantile", {
  set.seed(5L)
  dat <- data.frame(y = c(stats::rpois(300L, 3), 30:45))
  fit <- drmTMB(bf(y ~ 1), family = stats::poisson(), data = dat)
  qd <- suppressWarnings(
    drmTMB:::drm_quantile_residual_qq_data(fit, seed = 5L, nsim = 20L)
  )
  # The realizations drop different numbers of infinite residuals.
  expect_gt(length(unique(table(qd$sim))), 1L)
  expect_lt(max(qd$rank), 316L)
  expect_equal(qd$theoretical, stats::qnorm(stats::ppoints(316L))[qd$rank])
})
