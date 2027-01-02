# #2280: engine = "julia" must apply an explicit predictor = "fail" policy
# before it drops incomplete rows. The tests replace the two Julia call sites,
# so they need no Julia: reaching a call site signals the rows it would get.

issue_2280_data <- function() {
  x <- seq(-1, 1, length.out = 24)
  d <- data.frame(x = x, y = 1 + 2 * x + 0.2 * cos(seq_along(x)))
  d$y[11] <- NA_real_
  d$x[11] <- NA_real_
  d$x[5] <- NA_real_
  d
}

# Returns the data frame handed to Julia.
issue_2280_julia_rows <- function(expr) {
  signal_rows <- function(formula, family, data, ...) {
    rlang::abort("reached Julia", class = "issue_2280_reached", rows = data)
  }
  testthat::local_mocked_bindings(
    drm_julia_call_bridge = signal_rows,
    drm_julia_call_structured = signal_rows,
    .package = "drmTMB"
  )
  tryCatch(
    {
      force(expr)
      stop("the Julia call was not reached")
    },
    issue_2280_reached = function(cnd) cnd$rows
  )
}

test_that("engine = 'julia' rejects explicit predictor = 'fail' (#2280)", {
  d <- issue_2280_data()
  ctl <- miss_control(predictor = "fail")
  expect_error(
    issue_2280_julia_rows(
      drmTMB(bf(y ~ x), data = d, missing = ctl, engine = "julia")
    ),
    "requires complete predictors"
  )
  expect_error(
    issue_2280_julia_rows(
      drmTMB(bf(y ~ x), data = d, missing = miss_control(), engine = "julia")
    ),
    "requires complete predictors"
  )
})

test_that("the structured Julia route applies the same policy (#2280)", {
  d <- issue_2280_data()
  d$id <- factor(rep(letters[1:6], 4))
  K <- diag(6)
  dimnames(K) <- list(letters[1:6], letters[1:6])
  expect_error(
    issue_2280_julia_rows(drmTMB(
      bf(y ~ x + relmat(1 | id, K = K), sigma ~ 1),
      data = d,
      missing = miss_control(predictor = "fail"),
      engine = "julia"
    )),
    "requires complete predictors"
  )
  rows <- issue_2280_julia_rows(drmTMB(
    bf(y ~ x + relmat(1 | id, K = K), sigma ~ 1),
    data = d,
    engine = "julia"
  ))
  expect_equal(nrow(rows), 22L)
})

test_that("omitted and response-only controls still drop rows (#2280)", {
  d <- issue_2280_data()
  omitted <- issue_2280_julia_rows(
    drmTMB(bf(y ~ x), data = d, engine = "julia")
  )
  expect_equal(nrow(omitted), 22L)
  response_only <- issue_2280_julia_rows(drmTMB(
    bf(y ~ x),
    data = d,
    missing = miss_control(response = "drop"),
    engine = "julia"
  ))
  expect_equal(nrow(response_only), 22L)
})

test_that("explicit predictor = 'fail' allows a missing response only (#2280)", {
  d <- issue_2280_data()
  d$x <- seq(-1, 1, length.out = 24)
  rows <- issue_2280_julia_rows(drmTMB(
    bf(y ~ x),
    data = d,
    missing = miss_control(predictor = "fail"),
    engine = "julia"
  ))
  expect_equal(nrow(rows), 23L)
})

test_that("the genuine JuliaCall route agrees with native TMB (#2280)", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  drm_test_local_drmjl_path(drm_test_drmjl_path())
  d <- issue_2280_data()
  expect_error(
    drmTMB(
      bf(y ~ x),
      data = d,
      missing = miss_control(predictor = "fail"),
      engine = "julia"
    ),
    "requires complete predictors"
  )
  native <- drmTMB(bf(y ~ x), data = d)
  julia <- drmTMB(bf(y ~ x), data = d, engine = "julia")
  expect_equal(stats::nobs(julia), stats::nobs(native))
  expect_equal(
    as.numeric(stats::logLik(julia)),
    as.numeric(stats::logLik(native)),
    tolerance = 1e-5
  )
})
