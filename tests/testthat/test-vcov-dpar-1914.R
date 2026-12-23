test_that("vcov(..., dpar) returns one fixed-effect block (#1914)", {
  set.seed(20261127)
  n <- 60L
  dat <- data.frame(
    x = stats::rnorm(n),
    g = factor(rep(1:6, each = 10)),
    y = stats::rnorm(n)
  )
  fit <- drmTMB(
    drm_formula(y ~ x + (1 | g), sigma ~ x),
    family = gaussian(),
    data = dat,
    control = drm_control(se = TRUE)
  )

  full <- vcov(fit)
  mu_block <- vcov(fit, dpar = "mu")
  mu_coef <- coef(fit, dpar = "mu")

  expect_length(mu_coef, 2L)
  expect_equal(dim(mu_block), c(2L, 2L))
  expect_equal(rownames(mu_block), paste0("mu:", names(mu_coef)))
  expect_equal(colnames(mu_block), rownames(mu_block))

  keep <- rownames(mu_block)
  expect_equal(mu_block, full[keep, keep, drop = FALSE])
})

test_that("vcov(..., dpar) matches sigma block on Gaussian mu and sigma slopes", {
  set.seed(20260525)
  dat <- data.frame(
    y = 0.3 + 0.6 * seq(-1, 1, length.out = 36) + stats::rnorm(36, sd = 0.7),
    x = seq(-1, 1, length.out = 36)
  )
  fit <- drmTMB(bf(y ~ x, sigma ~ x), data = dat, control = drm_control(se = TRUE))

  full <- vcov(fit)
  expected <- list(
    mu = c("mu:(Intercept)", "mu:x"),
    sigma = c("sigma:(Intercept)", "sigma:x")
  )
  for (dpar in names(expected)) {
    rows <- expected[[dpar]]
    block <- vcov(fit, dpar = dpar)
    expect_identical(dimnames(block), list(rows, rows))
    expect_equal(block, full[rows, rows, drop = FALSE])
  }

  expect_error(vcov(fit, dpar = "nu"), class = "drmTMB_unknown_dpar")
  expect_error(vcov(fit, dpar = c("mu", "sigma")), class = "drmTMB_unknown_dpar")
})

test_that("vcov(..., dpar) errors clearly for a block a temporal fit drops", {
  set.seed(12)
  dat <- expand.grid(occasion = c(0L, 1L, 2L, 5L, 9L), id = sprintf("id_%02d", 1:30))
  dat$x <- stats::rnorm(nrow(dat))
  dat$y <- 0.3 * dat$x + stats::rnorm(nrow(dat))
  fit <- suppressWarnings(drmTMB(
    bf(y ~ x + temporal(1 | id, time = occasion, structure = "ar1"), sigma ~ 1),
    data = dat, family = gaussian(), REML = FALSE
  ))

  expect_identical(
    rownames(vcov(fit, dpar = "mu")),
    c("mu:(Intercept)", "mu:x")
  )
  expect_error(vcov(fit, dpar = "sigma"), "No covariance rows")
})
