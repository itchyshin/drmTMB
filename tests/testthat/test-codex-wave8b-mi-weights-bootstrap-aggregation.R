# Regression tests for Gaussian sufficient statistics, bootstrap shard
# validation, and objective-at-a-point state and label handling.

test_that("aggregated Gaussian likelihood standardizes before squaring", {
  aggregate_rows <- drmTMB:::drm_gaussian_aggregation
  loglik <- drmTMB:::drm_gaussian_aggregated_loglik

  # Both SDs are representable, but their squares are not. Singleton
  # cells isolate the between-cell quadratic from the CSS term.
  for (ls in c(-400, 400)) {
    sigma <- exp(ls)
    y <- c(0, 2 * sigma, -3 * sigma)
    X_mu <- matrix(seq_along(y), ncol = 1L)
    X_sigma <- matrix(1, nrow = length(y), ncol = 1L)
    a <- aggregate_rows(y, X_mu, X_sigma)

    expect_equal(a$n_cells, 3L)
    expect_equal(a$css, rep(0, 3L))
    expect_null(a[["log_root_css"]])
    actual <- loglik(a, beta_mu = 0, beta_sigma = ls)
    expected <- sum(stats::dnorm(y, mean = 0, sd = sigma, log = TRUE))
    expect_true(is.finite(actual))
    expect_equal(actual, expected, tolerance = 1e-12)
    expect_equal(
      actual,
      -3 * (0.5 * log(2 * pi) + ls) - 0.5 * (4 + 9),
      tolerance = 1e-12
    )
  }
})

test_that("aggregated Gaussian likelihood retains finite within-cell contributions", {
  # The CSS fits in a double, but sigma^2 overflows.
  y <- c(-8e153, 8e153)
  X <- matrix(1, nrow = 2L, ncol = 1L)
  ls <- log(1.5e154)
  a <- drmTMB:::drm_gaussian_aggregation(y, X, X)
  expect_equal(a$n_cells, 1L)
  expect_equal(a$mean_y, 0)
  expect_true(is.finite(a$css) && a$css > 0)
  expect_null(a[["log_root_css"]])

  actual <- drmTMB:::drm_gaussian_aggregated_loglik(a, 0, ls)
  expected <- sum(stats::dnorm(y, 0, exp(ls), log = TRUE))
  normalizer <- -2 * (0.5 * log(2 * pi) + ls)
  expect_true(is.finite(actual))
  expect_equal(actual, expected, tolerance = 1e-12)
  expect_equal(normalizer - actual, (8e153 / exp(ls))^2, tolerance = 1e-10)
})

test_that("repeated cells retain spread when raw CSS is unrepresentable", {
  X <- matrix(1, nrow = 2L, ncol = 1L)
  for (ls in c(-400, 400)) {
    y <- c(-2, 2) * exp(ls)
    result <- drmTMB:::drm_gaussian_aggregation_parity(
      y, X, X, beta_mu = 0, beta_sigma = ls
    )
    a <- result$aggregation
    expect_equal(a$n_cells, 1L)
    expect_equal(a$n, 2)
    expect_equal(a$mean_y, 0)
    expect_true(is.finite(a$log_root_css[[1L]]))
    if (ls < 0) {
      expect_identical(a$css, 0)
    } else {
      expect_identical(a$css, Inf)
    }
    # Each standardized residual has magnitude two. Check the quadratic
    # directly so the much larger log-SD normalizer cannot hide its loss.
    normalizer <- -2 * (0.5 * log(2 * pi) + ls)
    expect_equal(normalizer - result$aggregated_loglik, 4, tolerance = 1e-10)
    expect_equal(normalizer - result$full_loglik, 4, tolerance = 1e-10)
    expect_equal(result$difference, 0, tolerance = 1e-10)
    expect_error(
      drmTMB:::drm_gaussian_aggregation_tmb_data(
        list(aggregation = list(gaussian = a))
      ),
      "within-cell sum of squares"
    )
  }
})

test_that("exceptional CSS recovery is cell-specific and order preserving", {
  X <- matrix(1, nrow = 6L, ncol = 1L)
  offsets <- c(-400, 0, 400, -400, 0, 400)
  y <- c(-2, 1, -3, 2, 3, 3) * exp(offsets)
  a <- drmTMB:::drm_gaussian_aggregation(y, X, X, offset_sigma = offsets)
  expect_identical(a$row_to_cell, c(1L, 2L, 3L, 1L, 2L, 3L))
  expect_equal(a$n, c(2, 2, 2))
  expect_identical(is.na(a$log_root_css), c(FALSE, TRUE, FALSE))
  expect_equal(a$css[[2L]], 2)
  expected <- -3 * log(2 * pi) - 0.5 * (4 + 1 + 9 + 4 + 9 + 9)
  expect_equal(
    drmTMB:::drm_gaussian_aggregated_loglik(a, 0, 0),
    expected,
    tolerance = 1e-11
  )
})

test_that("finite means survive overflowing sums and residual subtraction", {
  X <- matrix(1, nrow = 2L, ncol = 1L)
  ls <- log(1e308)
  a <- drmTMB:::drm_gaussian_aggregation(rep(1e308, 2), X, X)
  expect_equal(a$mean_y, 1e308)
  expect_identical(a$css, 0)
  expect_null(a[["log_root_css"]])
  expect_equal(
    drmTMB:::drm_gaussian_aggregated_loglik(a, 1e308, ls),
    -2 * (0.5 * log(2 * pi) + ls),
    tolerance = 1e-12
  )

  one <- matrix(1, nrow = 1L, ncol = 1L)
  result <- drmTMB:::drm_gaussian_aggregation_parity(
    1.6e308, one, one, beta_mu = -1.6e308, beta_sigma = ls
  )
  # 1.6e308 - (-1.6e308) is infinite in double precision, but its
  # standardized value is 3.2, not infinity.
  normalizer <- -0.5 * log(2 * pi) - ls
  expect_equal(normalizer - result$aggregated_loglik, 0.5 * 3.2^2,
               tolerance = 1e-10)
  expect_equal(normalizer - result$full_loglik, 0.5 * 3.2^2,
               tolerance = 1e-10)
  expect_equal(result$difference, 0, tolerance = 1e-10)
})

test_that("Gaussian likelihood handles extreme and ordinary cells together", {
  # A zero residual contributes exactly zero even when exp(log_sigma)
  # underflows. At the other extreme a standardized residual can still
  # be appreciable when exp(log_sigma) itself would overflow.
  y <- c(0, 1e308, 1, 3)
  X_mu <- matrix(c(1, 2, 3, 3), ncol = 1L)
  X_sigma <- matrix(1, nrow = 4L, ncol = 1L)
  offsets <- c(-800, 710, 0, 0)
  a <- drmTMB:::drm_gaussian_aggregation(
    y, X_mu, X_sigma, offset_sigma = offsets
  )
  expect_equal(a$n, c(1, 1, 2))
  expect_equal(a$css, c(0, 0, 2))

  actual <- drmTMB:::drm_gaussian_aggregated_loglik(a, 0, 0)
  full <- drmTMB:::drm_gaussian_full_loglik(
    y, X_mu, X_sigma, 0, 0, offset_sigma = offsets
  )
  z <- exp(log(1e308) - 710)
  expected <- -4 * 0.5 * log(2 * pi) - sum(offsets) -
    0.5 * z^2 - 0.5 * (1 + 9)
  expect_true(is.finite(actual))
  expect_equal(actual, expected, tolerance = 1e-12)
  expect_equal(full, expected, tolerance = 1e-12)

  # A genuinely unrepresentable negative likelihood should remain -Inf,
  # not become NaN from a zero within-cell spread divided by zero.
  one <- matrix(1, nrow = 1L, ncol = 1L)
  miss <- drmTMB:::drm_gaussian_aggregation(1, one, one)
  expect_identical(
    drmTMB:::drm_gaussian_aggregated_loglik(miss, 0, -800), -Inf
  )
  expect_identical(
    drmTMB:::drm_gaussian_full_loglik(1, one, one, 0, -800), -Inf
  )
})

test_that("Gaussian aggregation preserves ordinary offset and repeated-cell parity", {
  X_mu <- cbind(1, c(-1, 2, -1, 2, -1))
  X_sigma <- matrix(1, nrow = 5L, ncol = 1L)
  y <- c(4, -2, 7, 3, 1)
  off_mu <- c(0.5, -1, 0.5, -1, 0.5)
  off_sigma <- c(-0.2, 0.3, -0.2, 0.3, -0.2)
  a <- drmTMB:::drm_gaussian_aggregation(
    y, X_mu, X_sigma, offset_mu = off_mu, offset_sigma = off_sigma
  )
  expect_equal(a$n, c(3, 2))
  expect_null(a[["log_root_css"]])
  expect_identical(dim(a$X_mu), c(2L, 2L))
  expect_identical(dim(a$X_sigma), c(2L, 1L))
  b <- c(1.2, -0.7)
  expected <- sum(stats::dnorm(
    y, as.vector(X_mu %*% b) + off_mu, exp(0.4 + off_sigma), log = TRUE
  ))
  expect_equal(
    drmTMB:::drm_gaussian_full_loglik(
      y, X_mu, X_sigma, b, 0.4, off_mu, off_sigma
    ),
    expected,
    tolerance = 1e-12
  )
  expect_equal(
    drmTMB:::drm_gaussian_aggregated_loglik(a, b, 0.4),
    expected,
    tolerance = 1e-12
  )
  tmb <- drmTMB:::drm_gaussian_aggregation_tmb_data(
    list(aggregation = list(gaussian = a))
  )
  expect_identical(tmb$use_gaussian_aggregation, 1L)
  expect_identical(tmb$agg_css, a$css)
})

test_that("Gaussian likelihood preserves empty and single-cell shapes", {
  empty <- drmTMB:::empty_gaussian_aggregation()
  expect_identical(
    drmTMB:::drm_gaussian_aggregated_loglik(empty, numeric(), numeric()), 0
  )
  one <- matrix(1, nrow = 1L, ncol = 1L)
  a <- drmTMB:::drm_gaussian_aggregation(2, one, one)
  expect_identical(dim(a$X_mu), c(1L, 1L))
  expect_identical(dim(a$X_sigma), c(1L, 1L))
  expect_identical(a$css, 0)
  actual <- drmTMB:::drm_gaussian_aggregated_loglik(a, 1, 0)
  expect_equal(actual, stats::dnorm(2, 1, 1, log = TRUE))
  expect_null(attributes(actual))
  expect_error(
    drmTMB:::drm_gaussian_aggregation(
      numeric(), matrix(numeric(), 0L, 1L), matrix(numeric(), 0L, 1L)
    ),
    "at least one response row"
  )
})

test_that("bootstrap shard indices reject invalid integers without warnings", {
  fit <- structure(list(data = data.frame(y = 1)), class = "drmTMB")
  check_indices <- function(indices, seed = 1L) {
    withCallingHandlers(
      drmTMB:::drm_bootstrap_shard(fit, "unused", indices, seed),
      warning = function(w) stop("Unexpected coercion warning", call. = FALSE)
    )
  }
  too_large <- as.double(.Machine$integer.max) + 1
  invalid <- list(
    NULL, Inf, -Inf, NaN, NA_real_, too_large, 1e100,
    c(1, Inf), c(1, too_large), c(1, NaN),
    numeric(), 0, -1, 1.25, c(1, 1), c(2, 1, 2), "1",
    matrix(c(1, 1), nrow = 1L),
    matrix(c(1, 2, 3, 1), nrow = 2L),
    array(c(2, 1, 2), dim = c(1L, 1L, 3L))
  )
  for (indices in invalid) {
    expect_error(check_indices(indices), "distinct positive whole numbers")
  }
  expect_error(
    check_indices(as.double(.Machine$integer.max), seed = 0.5),
    "single whole number"
  )
})

test_that("bootstrap shard seeds reject nonfinite and overflowing values cleanly", {
  fit <- structure(list(data = data.frame(y = 1)), class = "drmTMB")
  check_seed <- function(seed) {
    withCallingHandlers(
      drmTMB:::drm_bootstrap_shard(fit, "unused", 1L, seed),
      warning = function(w) stop("Unexpected coercion warning", call. = FALSE)
    )
  }
  outside <- as.double(.Machine$integer.max) + 1
  invalid <- list(
    NULL, Inf, -Inf, NaN, NA_real_, outside, -outside, 1e100, -1e100,
    0.5, -0.5, numeric(), c(1, 2), "123"
  )
  for (seed in invalid) {
    expect_error(check_seed(seed), "single whole number")
  }
})

test_that("bootstrap integer boundaries and signed seeds reach target matching", {
  run <- drmTMB:::drm_bootstrap_shard
  environment(run) <- list2env(
    list(
      profile_match_confint_targets = function(...) {
        stop("reached target matching", call. = FALSE)
      }
    ),
    parent = environment(run)
  )
  fit <- structure(list(data = data.frame(y = 1)), class = "drmTMB")
  limit <- as.double(.Machine$integer.max)
  for (seed in c(-limit, -17, 0, 1, limit)) {
    expect_error(
      run(fit, "unused", indices = c(limit, 1), seed = seed),
      "reached target matching"
    )
  }
  expect_error(
    run(fit, "unused", indices = matrix(c(2, 1), nrow = 1L), seed = 0),
    "reached target matching"
  )
})

test_that("objective_at rejects duplicate public labels instead of overwriting", {
  validate <- drmTMB:::drm_objective_at_validate_at
  intercept <- "fixef:mu:(Intercept)"
  slope <- "fixef:mu:x"
  for (values in list(list(1, 2), list(2, 1), list(1, 1))) {
    at <- stats::setNames(values, c(intercept, intercept))
    expect_error(validate(at), "duplicate public start label")
  }
  separated <- stats::setNames(list(1, 3, 2), c(intercept, slope, intercept))
  expect_error(validate(separated), "duplicate public start label")

  valid <- stats::setNames(
    list(1, 2, -0.5), c(intercept, slope, "fixef:sigma:(Intercept)")
  )
  expect_identical(validate(valid), valid)
  expect_identical(validate(valid[1L]), valid[1L])
  expect_error(validate(NULL), "non-empty named list")
  expect_error(validate(list()), "non-empty named list")
  expect_error(validate(list(1, 2)), "name every element")
  expect_error(
    validate(stats::setNames(list(1, 2), c(intercept, NA_character_))),
    "name every element"
  )
  for (value in list(NULL, numeric(), NA_real_, Inf, NaN, c(1, 2))) {
    expect_error(
      validate(stats::setNames(list(value), intercept)),
      "single finite numbers"
    )
  }
})

test_that("objective_at re-pins retained state on objective and report failures", {
  # A stateful stand-in reproduces the TMB contract: fn() moves shared
  # state, report() reads the current point, and pinning restores the fit.
  evaluate <- drmTMB:::objective_at.drmTMB
  state <- new.env(parent = emptyenv())
  state$point <- -99
  state$pins <- 0L
  state$failure <- "fn"
  state$reported <- NULL
  fit <- structure(
    list(
      model = list(),
      opt = list(par = c(beta = 1)),
      tmb_state = state,
      obj = list(
        fn = function(par) {
          state$point <- par[[1L]]
          if (identical(state$failure, "fn")) {
            stop("objective failed at query", call. = FALSE)
          }
          state$point^2
        },
        report = function() {
          state$reported <- state$point
          if (identical(state$failure, "report")) {
            stop("report failed at query", call. = FALSE)
          }
          list(fixed_prior_penalty = state$point)
        }
      )
    ),
    class = "drmTMB"
  )
  environment(evaluate) <- list2env(
    list(
      drm_abort_mspl_inference = function(...) NULL,
      drm_resolve_public_start_target = function(spec, parsed, value, label) {
        list(component = "beta", index = 1L, value = value)
      },
      drm_pin_tmb_object_to_optimum = function(obj, opt, tmb_state) {
        tmb_state$point <- opt$par[[1L]]
        tmb_state$pins <- tmb_state$pins + 1L
        invisible(NULL)
      }
    ),
    parent = environment(evaluate)
  )
  at <- list("fixef:mu:(Intercept)" = 4)

  expect_error(evaluate(fit, at), "objective failed at query")
  expect_identical(state$point, 1)
  expect_identical(state$pins, 2L)
  expect_null(state$reported)

  state$failure <- "report"
  expect_error(evaluate(fit, at), "report failed at query")
  expect_identical(state$reported, 4)
  expect_identical(state$point, 1)
  expect_identical(state$pins, 4L)

  # A subsequent successful query must read the penalty at the query,
  # not the optimum, and restore exactly once after evaluation.
  state$failure <- NULL
  expect_identical(evaluate(fit, at), 12)
  expect_identical(state$reported, 4)
  expect_identical(state$point, 1)
  expect_identical(state$pins, 6L)
  expect_identical(fit$opt$par, c(beta = 1))

  # Validation errors occur before any TMB state is touched.
  duplicate <- c(at, at)
  expect_error(evaluate(fit, duplicate), "duplicate public start label")
  expect_identical(state$pins, 6L)
  expect_identical(state$point, 1)
})
