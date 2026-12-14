# #1148: a fixed-effect profile or bootstrap interval on engine = "julia"
# must reuse the fitted Julia object. The interval columns, other than the
# wall-clock `julia.elapsed`, have to match a cold refit of the same target.
# Live checks skip when DRModels.jl / Julia is not available.

drm_julia_fixef_reuse_drop_elapsed <- function(ci) {
  ci$julia.elapsed <- NULL
  ci
}

drm_julia_fixef_reuse_child <- function(pkg, jl_path) {
  julia_home <- Sys.getenv(
    "DRM_JL_JULIA_HOME",
    Sys.getenv("JULIA_HOME", "")
  )
  if (nzchar(julia_home)) {
    Sys.setenv(JULIA_HOME = julia_home)
  }
  options(
    drmTMB.DRModels.jl.path = jl_path,
    drmTMB.DRM.jl.path = jl_path
  )
  suppressMessages(pkgload::load_all(pkg, quiet = TRUE))

  set.seed(1148)
  n <- 80L
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  y <- 0.2 + 0.5 * x - 0.3 * z + stats::rnorm(n, sd = 0.4)
  dat <- data.frame(y = y, x = x, z = z)
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + z, sigma ~ 1),
    data = dat,
    engine = "julia"
  )

  # Compile profile and bootstrap once, then time a cold call against a call
  # that reuses the fit built for a different coefficient.
  stats::confint(fit, parm = "fixef:mu:(Intercept)", method = "profile")
  stats::confint(
    fit, parm = "fixef:mu:(Intercept)", method = "bootstrap",
    R = 2L, seed = 1L
  )
  JuliaCall::julia_eval("drmTMB_fixef_cache_clear!()")

  profile_cold_time <- system.time(
    profile_cold <- stats::confint(
      fit, parm = "fixef:mu:x", method = "profile"
    )
  )
  JuliaCall::julia_eval("drmTMB_fixef_cache_clear!()")
  stats::confint(fit, parm = "fixef:mu:(Intercept)", method = "profile")
  profile_warm_time <- system.time(
    profile_warm <- stats::confint(
      fit, parm = "fixef:mu:x", method = "profile"
    )
  )
  profile_misses <- as.integer(JuliaCall::julia_eval(
    "drmTMB_fixef_fit_cache_misses[]"
  ))
  profile_hits <- as.integer(JuliaCall::julia_eval(
    "drmTMB_fixef_fit_cache_hits[]"
  ))

  JuliaCall::julia_eval("drmTMB_fixef_cache_clear!()")
  boot_cold_time <- system.time(
    boot_cold <- stats::confint(
      fit, parm = "fixef:mu:x", method = "bootstrap", R = 20L, seed = 1L
    )
  )
  JuliaCall::julia_eval("drmTMB_fixef_cache_clear!()")
  stats::confint(
    fit, parm = "fixef:mu:(Intercept)", method = "bootstrap",
    R = 20L, seed = 1L
  )
  boot_warm_time <- system.time(
    boot_warm <- stats::confint(
      fit, parm = "fixef:mu:x", method = "bootstrap", R = 20L, seed = 1L
    )
  )
  boot_misses <- as.integer(JuliaCall::julia_eval(
    "drmTMB_fixef_fit_cache_misses[]"
  ))
  boot_hits <- as.integer(JuliaCall::julia_eval(
    "drmTMB_fixef_fit_cache_hits[]"
  ))

  list(
    profile_cold = as.data.frame(profile_cold),
    profile_warm = as.data.frame(profile_warm),
    boot_cold = as.data.frame(boot_cold),
    boot_warm = as.data.frame(boot_warm),
    profile_cold_s = unname(profile_cold_time[["elapsed"]]),
    profile_warm_s = unname(profile_warm_time[["elapsed"]]),
    boot_cold_s = unname(boot_cold_time[["elapsed"]]),
    boot_warm_s = unname(boot_warm_time[["elapsed"]]),
    profile_misses = profile_misses,
    profile_hits = profile_hits,
    boot_misses = boot_misses,
    boot_hits = boot_hits
  )
}

test_that("Julia fixed-effect inference source still profiles one cached fit", {
  src <- paste(
    readLines(testthat::test_path("..", "..", "R", "julia-bridge.R"), warn = FALSE),
    collapse = "\n"
  )
  expect_match(src, "drmTMB_fixef_fit_cache", fixed = TRUE)
  expect_match(
    src,
    "fit = drmTMB_backend._bridge_fit(bundle, fam, dat; tree = tree_obj, K = K, A = A, coords = coords, options = opts)",
    fixed = TRUE
  )
  expect_match(
    src,
    "result = drmTMB_backend.profile_result(fit; level = level, threads = threads, parm = blockparm => String(coefname))",
    fixed = TRUE
  )
  expect_match(
    src,
    "drmTMB_backend.bootstrap_result(fit; data = dat, B = Int(B), level = level, rng = rng,",
    fixed = TRUE
  )
})

test_that("reused Julia fit matches a cold fixed-effect profile and bootstrap", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("callr")
  skip_if_not_installed("pkgload")

  res <- callr::r(
    drm_julia_fixef_reuse_child,
    args = list(
      pkg = normalizePath(testthat::test_path("..", ".."), mustWork = TRUE),
      jl_path = drm_test_drmjl_path()
    ),
    error = "error"
  )

  message(sprintf(
    "fixef reuse timing: profile cold %.3fs warm %.3fs; bootstrap cold %.3fs warm %.3fs",
    res$profile_cold_s, res$profile_warm_s, res$boot_cold_s, res$boot_warm_s
  ))
  expect_equal(
    drm_julia_fixef_reuse_drop_elapsed(res$profile_warm),
    drm_julia_fixef_reuse_drop_elapsed(res$profile_cold)
  )
  expect_equal(
    drm_julia_fixef_reuse_drop_elapsed(res$boot_warm),
    drm_julia_fixef_reuse_drop_elapsed(res$boot_cold)
  )
  expect_identical(res$profile_misses, 1L)
  expect_identical(res$profile_hits, 1L)
  expect_identical(res$boot_misses, 1L)
  expect_identical(res$boot_hits, 1L)
  expect_true(is.finite(res$profile_cold_s) && is.finite(res$profile_warm_s))
  expect_true(is.finite(res$boot_cold_s) && is.finite(res$boot_warm_s))
})
