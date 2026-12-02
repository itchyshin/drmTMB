# Owner decision 2 Dec 2026: conf.status is "bootstrap" only when the number
# of retained refits is at least max(10, attempted %/% 2), the same floor as
# DRModels.jl _mf_boot_status (#1051) and _bootstrap_status (#1650).

if (requireNamespace("TMB", quietly = TRUE)) {
  TMB::openmp(1L)
}

floor_fit <- local({
  set.seed(1458)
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

test_that("the Julia fixed-effect bridge uses the same retained-refit floor", {
  src <- paste(readLines(drm_pkg_path("R/julia-bridge.R")), collapse = "\n")
  expect_match(src, "boot_floor = max(10, result.attempted", fixed = TRUE)
  expect_false(grepl("result.used >= 2", src, fixed = TRUE))
  expect_match(
    src,
    "need at least $(boot_floor) (max(10, attempted",
    fixed = TRUE
  )
})
