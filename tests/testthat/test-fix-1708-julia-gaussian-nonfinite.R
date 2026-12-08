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
