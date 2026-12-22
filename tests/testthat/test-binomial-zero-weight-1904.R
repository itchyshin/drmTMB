test_that("binomial zero-weight rows match glm() and contribute no likelihood (#1904)", {
  dat <- data.frame(
    y = c(0L, 1L, 1L),
    x = c(0, 0, 1),
    w = c(1, 0, 1)
  )
  fit <- drmTMB(
    bf(y ~ x),
    family = stats::binomial(),
    data = dat,
    weights = dat$w,
    control = drm_control(se = FALSE)
  )
  ref <- stats::glm(y ~ x, family = stats::binomial(), data = dat, weights = dat$w)

  expect_equal(coef(fit, "mu"), stats::coef(ref), tolerance = 1e-5)
  expect_equal(as.numeric(logLik(fit)), as.numeric(logLik(ref)), tolerance = 1e-6)
})

zero_weight_1904_data <- function() {
  set.seed(19040001)
  dat <- data.frame(x = stats::rnorm(80L))
  dat$y <- stats::rbinom(80L, 1L, stats::pnorm(-0.2 + 0.7 * dat$x))
  dat$w <- rep(c(1, 1, 1, 0), 20L)
  dat
}

test_that("non-separated zero-weight binomial fits match glm() across links (#1904)", {
  dat <- zero_weight_1904_data()
  for (link in c("logit", "probit", "cloglog")) {
    fit <- drmTMB(
      bf(y ~ x),
      family = stats::binomial(link),
      data = dat,
      weights = dat$w,
      control = drm_control(se = FALSE)
    )
    ref <- stats::glm(
      y ~ x,
      family = stats::binomial(link),
      data = dat,
      weights = dat$w,
      control = stats::glm.control(epsilon = 1e-12, maxit = 100)
    )

    expect_identical(fit$opt$convergence, 0L, info = link)
    expect_equal(
      coef(fit, "mu"), stats::coef(ref),
      tolerance = 1e-4, info = link
    )
    expect_equal(
      as.numeric(logLik(fit)), as.numeric(logLik(ref)),
      tolerance = 1e-6, info = link
    )
  }
})

test_that("a zero-weight row is skipped, not multiplied by zero (#1904)", {
  # At x = 1e4 the cloglog log(1 - mu) = -exp(eta) is -Inf, so 0 * loglik is
  # NaN unless the C++ likelihood leaves the row out altogether.
  dat <- rbind(
    zero_weight_1904_data(),
    data.frame(x = 1e4, y = 0L, w = 0)
  )
  fit <- drmTMB(
    bf(y ~ x),
    family = stats::binomial("cloglog"),
    data = dat,
    weights = dat$w,
    control = drm_control(se = FALSE)
  )
  ref <- stats::glm(
    y ~ x,
    family = stats::binomial("cloglog"),
    data = dat[dat$w > 0, ],
    control = stats::glm.control(epsilon = 1e-12, maxit = 100)
  )

  expect_identical(fit$opt$convergence, 0L)
  expect_true(is.finite(fit$opt$objective))
  expect_equal(coef(fit, "mu"), stats::coef(ref), tolerance = 1e-4)
  expect_equal(
    as.numeric(logLik(fit)), as.numeric(logLik(ref)),
    tolerance = 1e-6
  )
})
