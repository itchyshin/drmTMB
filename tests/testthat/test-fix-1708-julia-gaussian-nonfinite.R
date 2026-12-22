# #1708: engine = "julia" must apply the #1697 finite-value check before any
# hand-off to Julia (pure R side; no Julia needed).
test_that("julia #1708: Inf in y aborts with the drmTMB finite-response error", {
  set.seed(1)
  d <- data.frame(y = rnorm(20), x = rnorm(20))
  d$y[1] <- Inf
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = d, engine = "julia"),
    regexp = "finite observed response",
    class = "rlang_error"
  )
})

test_that("julia #1708: Inf in a predictor aborts and names the design column", {
  set.seed(1)
  d <- data.frame(y = rnorm(20), x = rnorm(20))
  d$x[1] <- Inf
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = d, engine = "julia"),
    regexp = "\\bx\\b",
    class = "rlang_error"
  )
  d2 <- data.frame(y = rnorm(20), z = rnorm(20))
  d2$z[2] <- -Inf
  expect_error(
    drmTMB(bf(y ~ 1, sigma ~ z), family = gaussian(), data = d2, engine = "julia"),
    regexp = "\\bz\\b",
    class = "rlang_error"
  )
})

test_that("julia #1708: the pre-handoff check leaves NA and NaN alone", {
  set.seed(1)
  d <- data.frame(y = rnorm(20), x = rnorm(20))
  d$y[1] <- NaN
  d$y[2] <- NA_real_
  expect_silent(drmTMB:::drm_julia_abort_if_nonfinite_gaussian(
    bf(y ~ x, sigma ~ 1), d, globalenv()
  ))
})

# Same condition class and message as the native TMB engine, for +/-Inf in the
# response, a mu predictor and a sigma predictor.
test_that("julia #1708: Inf and -Inf give the same error as engine = tmb", {
  set.seed(1)
  d0 <- data.frame(y = rnorm(20), x = rnorm(20), z = rnorm(20))
  fit_err <- function(d, engine) {
    tryCatch(
      drmTMB(bf(y ~ x, sigma ~ z), family = gaussian(), data = d,
             engine = engine),
      error = function(e) e
    )
  }
  for (bad in c(Inf, -Inf)) {
    for (col in c("y", "x", "z")) {
      d <- d0
      d[[col]][3] <- bad
      e_tmb <- fit_err(d, "tmb")
      e_jl <- fit_err(d, "julia")
      expect_s3_class(e_jl, "rlang_error")
      expect_identical(class(e_jl), class(e_tmb))
      expect_identical(conditionMessage(e_jl), conditionMessage(e_tmb))
    }
  }
})

test_that("julia #1708: the pre-handoff check leaves NA/NaN predictors and complete data alone", {
  set.seed(1)
  d0 <- data.frame(y = rnorm(20), x = rnorm(20), z = rnorm(20))
  f <- bf(y ~ x, sigma ~ z)
  expect_silent(drmTMB:::drm_julia_abort_if_nonfinite_gaussian(f, d0, globalenv()))
  for (miss in list(NA_real_, NaN)) {
    for (col in c("x", "z")) {
      d <- d0
      d[[col]][3] <- miss
      expect_silent(drmTMB:::drm_julia_abort_if_nonfinite_gaussian(f, d, globalenv()))
    }
  }
})

# The Julia hand-off is stubbed, so these run without Julia. A finite data set
# must still reach the stub.
expect_nonfinite_caught_before_julia <- function(formula, d) {
  fit <- function(data) {
    drmTMB(formula, family = gaussian(), data = data, engine = "julia")
  }
  expect_error(fit(d), "reached the Julia hand-off")
  for (bad in c(Inf, -Inf)) {
    d_y <- d
    d_y$y[3] <- bad
    expect_error(fit(d_y), "finite observed response", class = "rlang_error")
    d_x <- d
    d_x$x[3] <- bad
    err <- expect_error(
      fit(d_x),
      "finite fixed-effect design",
      class = "rlang_error"
    )
    expect_match(conditionMessage(err), "\\bx\\b")
  }
}

test_that("julia #1708: Inf is caught when the formula has (1 | g)", {
  local_mocked_bindings(
    drm_julia_bridge_payload = function(...) stop("reached the Julia hand-off"),
    .package = "drmTMB"
  )
  set.seed(1)
  d <- data.frame(y = rnorm(24), x = rnorm(24), g = factor(rep(1:6, each = 4)))
  expect_nonfinite_caught_before_julia(bf(y ~ x + (1 | g), sigma ~ 1), d)
})

test_that("julia #1708: Inf is caught on the structured route", {
  local_mocked_bindings(
    drm_julia_call_structured = function(...) stop("reached the Julia hand-off"),
    .package = "drmTMB"
  )
  set.seed(1)
  d <- data.frame(y = rnorm(24), x = rnorm(24), g = factor(rep(1:6, each = 4)))
  K <- diag(6)
  dimnames(K) <- list(levels(d$g), levels(d$g))
  expect_nonfinite_caught_before_julia(
    bf(y ~ x + relmat(1 | g, K = K), sigma ~ 1),
    d
  )
})

test_that("julia #1708: the check does not depend on options(na.action)", {
  set.seed(1)
  d <- data.frame(y = rnorm(20), x = rnorm(20))
  d$x[1] <- NA_real_
  d$x[2] <- Inf
  old <- options(na.action = "na.fail")
  on.exit(options(old), add = TRUE)
  expect_error(
    drmTMB:::drm_julia_abort_if_nonfinite_gaussian(
      bf(y ~ x, sigma ~ 1), d, globalenv()
    ),
    "finite fixed-effect design",
    class = "rlang_error"
  )
})
