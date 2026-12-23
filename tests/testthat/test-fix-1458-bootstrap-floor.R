# #1458: conf.status is "bootstrap" only when the number of retained refits is
# at least max(10, attempted %/% 2), the rule of DRModels.jl _mf_boot_status
# (DRModels.jl #1051).

# File-level OpenMP and RNG changes must not leak into later test files.
# withr::local_seed() and withr::defer() attach to the sourcing frame
# (testthat's file evaluator, or source() itself) and run on the way out,
# after confint(seed = ...) has touched the stream.
withr::local_seed(1458)
if (requireNamespace("TMB", quietly = TRUE)) {
  floor_openmp <- TMB::openmp(NULL, DLL = "drmTMB")
  withr::defer(
    TMB::openmp(as.integer(unname(floor_openmp)), DLL = "drmTMB")
  )
  TMB::openmp(1L, DLL = "drmTMB")
}

floor_fit <- local({
  x <- stats::rnorm(30)
  dat <- data.frame(
    y = 0.15 + 0.35 * x + stats::rnorm(30, sd = 0.6),
    x = x
  )
  drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE)
  )
})

mock_bootstrap_refits <- function(n_ok) {
  force(n_ok)
  function(index, target_names, ...) {
    out <- drmTMB:::bootstrap_empty_draws(index, target_names)
    if (index <= n_ok) {
      out$estimate <- rep(0.35, length(target_names))
      out$link_estimate <- rep(log(0.6), length(target_names))
      out$refit_ok <- TRUE
      out$refit_convergence <- 0L
      out$refit_converged <- TRUE
      out$target_available <- TRUE
      out$estimate_finite <- TRUE
      out$link_estimate_finite <- TRUE
      out$refit_status <- "ok"
      out$refit_message <- "ok"
    } else {
      out$refit_status <- "refit_error"
      out$refit_message <- "forced failure"
    }
    out
  }
}

confint_with_retained <- function(n_ok, R) {
  testthat::local_mocked_bindings(
    bootstrap_refit_one = mock_bootstrap_refits(n_ok),
    .package = "drmTMB"
  )
  stats::confint(
    floor_fit,
    parm = "fixef:mu:x",
    method = "bootstrap",
    R = R,
    seed = 1458L,
    parallel = "none"
  )
}

test_that("the retained-refit floor is max(10, attempted %/% 2)", {
  expect_identical(drmTMB:::bootstrap_retained_refit_floor(1L), 10L)
  expect_identical(drmTMB:::bootstrap_retained_refit_floor(10L), 10L)
  expect_identical(drmTMB:::bootstrap_retained_refit_floor(19L), 10L)
  expect_identical(drmTMB:::bootstrap_retained_refit_floor(20L), 10L)
  expect_identical(drmTMB:::bootstrap_retained_refit_floor(21L), 10L)
  expect_identical(drmTMB:::bootstrap_retained_refit_floor(22L), 11L)
  expect_identical(drmTMB:::bootstrap_retained_refit_floor(199L), 99L)
  expect_identical(drmTMB:::bootstrap_retained_refit_floor(200L), 100L)
})

test_that("bootstrap status is bootstrap at the floor and unavailable just below it", {
  # Small B: attempted %/% 2 is below 10, so the floor is 10.
  at_ten <- confint_with_retained(n_ok = 10L, R = 10L)
  expect_identical(at_ten$conf.status, "bootstrap")
  expect_identical(at_ten$bootstrap.n, 10L)
  expect_identical(at_ten$bootstrap.failed, 0L)
  expect_identical(at_ten$profile.message, "10/10 successful refits")
  expect_true(is.finite(at_ten$lower))
  expect_true(is.finite(at_ten$upper))

  below_ten <- confint_with_retained(n_ok = 9L, R = 10L)
  expect_identical(below_ten$conf.status, "bootstrap_unavailable")
  expect_identical(below_ten$bootstrap.n, 9L)
  expect_identical(below_ten$bootstrap.failed, 1L)
  expect_true(is.na(below_ten$lower))
  expect_true(is.na(below_ten$upper))
  expect_identical(
    below_ten$profile.message,
    paste0(
      "9/10 successful bootstrap refits; need at least 10 ",
      "(max(10, attempted %/% 2))"
    )
  )

  # B = 200: the floor is attempted %/% 2 = 100.
  at_half <- confint_with_retained(n_ok = 100L, R = 200L)
  expect_identical(at_half$conf.status, "bootstrap")
  expect_identical(at_half$bootstrap.n, 100L)
  expect_identical(at_half$bootstrap.failed, 100L)
  expect_identical(at_half$profile.message, "100/200 successful refits")
  expect_true(is.finite(at_half$lower))
  expect_true(is.finite(at_half$upper))

  below_half <- confint_with_retained(n_ok = 99L, R = 200L)
  expect_identical(below_half$conf.status, "bootstrap_unavailable")
  expect_identical(below_half$bootstrap.n, 99L)
  expect_identical(below_half$bootstrap.failed, 101L)
  expect_true(is.na(below_half$lower))
  expect_true(is.na(below_half$upper))
  expect_identical(
    below_half$profile.message,
    paste0(
      "99/200 successful bootstrap refits; need at least 100 ",
      "(max(10, attempted %/% 2))"
    )
  )
})

test_that("Julia bootstrap_unavailable returns NA_real_ endpoints", {
  target <- data.frame(
    parm = "fixef:mu:x",
    estimate = 0.35,
    link_estimate = 0.35,
    scale = "link",
    transformation = "linear_predictor",
    tmb_parameter = "beta",
    index = 2L,
    target_class = "fixed-effect",
    stringsAsFactors = FALSE
  )
  finite <- list(
    lower = 0.11,
    upper = 0.59,
    status = "bootstrap_unavailable",
    message = paste0(
      "9/10 successful bootstrap refits; need at least 10 ",
      "(max(10, attempted ÷ 2))"
    ),
    threaded = FALSE,
    worker_threads = 1L,
    julia_threads = 1L,
    blas_threads = 1L,
    elapsed = 0.1,
    used = 9L,
    failed = 1L
  )
  unavailable <- drmTMB:::drm_julia_fixef_inference_confint_row(
    target = target,
    result = finite,
    level = 0.95,
    method = "bootstrap",
    link_offset = 0
  )
  expect_identical(unavailable$conf.status, "bootstrap_unavailable")
  expect_identical(unavailable$lower, NA_real_)
  expect_identical(unavailable$upper, NA_real_)
  expect_true(is.na(unavailable$profile.boundary))
  expect_identical(unavailable$bootstrap.n, 9L)
  expect_identical(unavailable$bootstrap.failed, 1L)

  # The bridge's Float64 missing value is NaN. The published row must still
  # be native R's NA_real_, not NaN.
  missing_bounds <- finite
  missing_bounds$lower <- NaN
  missing_bounds$upper <- NaN
  from_nan <- drmTMB:::drm_julia_fixef_inference_confint_row(
    target = target,
    result = missing_bounds,
    level = 0.95,
    method = "bootstrap",
    link_offset = 0
  )
  expect_identical(from_nan$lower, NA_real_)
  expect_identical(from_nan$upper, NA_real_)
  expect_true(is.na(from_nan$profile.boundary))

  ready <- finite
  ready$status <- "bootstrap"
  ready$message <- "10/10 successful refits"
  ready$used <- 10L
  ready$failed <- 0L
  kept <- drmTMB:::drm_julia_fixef_inference_confint_row(
    target = target,
    result = ready,
    level = 0.95,
    method = "bootstrap",
    link_offset = 0
  )
  expect_identical(kept$conf.status, "bootstrap")
  expect_identical(kept$lower, 0.11)
  expect_identical(kept$upper, 0.59)
  expect_false(kept$profile.boundary)
})

test_that("the Julia fixed-effect bridge uses the same retained-refit floor", {
  src <- paste(readLines(drm_pkg_path("R/julia-bridge.R")), collapse = "\n")
  # The divisor is part of the assertion. A prefix match would still pass
  # if `\u00f7 2` became `\u00f7 3`. The source spells the sign as an escape.
  expect_match(
    src,
    "boot_floor = max(10, result.attempted \\u00f7 2)",
    fixed = TRUE
  )
  expect_false(grepl("result.used >= 2", src, fixed = TRUE))
  expect_match(
    src,
    "need at least $(boot_floor) (max(10, attempted \\u00f7 2))",
    fixed = TRUE
  )
  # Below the floor the snippet must replace the percentile endpoints
  # before flatten, so the bridge does not forward a finite interval.
  blank <- regexpr(
    "row = merge(row, (lower = NaN, upper = NaN))",
    src,
    fixed = TRUE
  )
  # readLines() sees the R source, including the backslash before the quote.
  flatten <- regexpr(
    r"(return drmTMB_backend._bridge_inference_flatten(row; method = \"bootstrap\")",
    src,
    fixed = TRUE
  )
  expect_true(blank > 0L)
  expect_true(flatten > blank)
})

test_that("a request for fewer than 10 refits says at the start that no interval can result", {
  expect_message(
    too_few <- confint_with_retained(n_ok = 9L, R = 9L),
    class = "drmTMB_bootstrap_small_R"
  )
  expect_identical(too_few$conf.status, "bootstrap_unavailable")
  expect_no_message(
    confint_with_retained(n_ok = 10L, R = 10L),
    class = "drmTMB_bootstrap_small_R"
  )
})
