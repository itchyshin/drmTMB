# refs #1148: fixed-effect profile and bootstrap intervals should reuse the
# fitted object. Native TMB profiles already keep fit$obj. Julia-engine
# intervals keep the DrmFit from the first seed fit of the same payload.

drm_warm_reuse_drop_elapsed <- function(ci) {
  ci <- as.data.frame(ci)
  ci$julia.elapsed <- NULL
  ci
}

drm_warm_reuse_gaussian_data <- function(n = 80L, seed = 1148L) {
  set.seed(seed)
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  y <- 0.2 + 0.5 * x - 0.3 * z + stats::rnorm(n, sd = 0.4)
  data.frame(y = y, x = x, z = z)
}

drm_warm_reuse_count_makeadfun <- function(expr) {
  n <- 0L
  ns <- asNamespace("TMB")
  trace(
    "MakeADFun",
    tracer = quote(n <<- n + 1L),
    where = ns,
    print = FALSE
  )
  on.exit(untrace("MakeADFun", where = ns), add = TRUE)
  force(expr)
  n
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

test_that("native fixed-effect profile reuses the retained TMB object", {
  dat <- drm_warm_reuse_gaussian_data(n = 40L)
  fit <- drmTMB(bf(y ~ x + z, sigma ~ 1), data = dat)
  obj_before <- fit$obj

  n_make <- drm_warm_reuse_count_makeadfun({
    ci_x <- stats::confint(fit, parm = "fixef:mu:x", method = "profile")
    ci_z <- stats::confint(fit, parm = "fixef:mu:z", method = "profile")
    ci_x_again <- stats::confint(fit, parm = "fixef:mu:x", method = "profile")
  })

  expect_identical(n_make, 0L)
  expect_identical(fit$obj, obj_before)
  expect_equal(ci_x$lower, ci_x_again$lower)
  expect_equal(ci_x$upper, ci_x_again$upper)
  expect_true(is.finite(ci_x$lower) && is.finite(ci_x$upper))
  expect_true(is.finite(ci_z$lower) && is.finite(ci_z$upper))
  expect_identical(ci_x$method, "profile")
  expect_identical(ci_z$method, "profile")
})

test_that("native profile without a retained TMB object keeps the next-step abort", {
  dat <- drm_warm_reuse_gaussian_data(n = 30L)
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    data = dat,
    control = drm_control(keep_tmb_object = FALSE)
  )
  expect_error(
    stats::confint(fit, parm = "fixef:mu:x", method = "profile"),
    "keep_tmb_object = TRUE"
  )
})

test_that("native fixed-effect bootstrap intervals stay identical under a fixed seed", {
  set.seed(20261016)
  x <- stats::rnorm(30)
  dat <- data.frame(y = 0.2 + 0.5 * x + stats::rnorm(30, sd = 0.7), x = x)
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  ci_a <- stats::confint(
    fit, parm = "fixef:mu:x", method = "bootstrap", R = 20L, seed = 1148L
  )
  ci_b <- stats::confint(
    fit, parm = "fixef:mu:x", method = "bootstrap", R = 20L, seed = 1148L
  )
  expect_equal(ci_a$lower, ci_b$lower)
  expect_equal(ci_a$upper, ci_b$upper)
  expect_true(is.finite(ci_a$lower) && is.finite(ci_a$upper))
  expect_identical(ci_a$method, "bootstrap")
})

test_that("Julia fixed-effect inference source reuses one cached seed fit", {
  src <- paste(
    readLines(testthat::test_path("..", "..", "R", "julia-bridge.R"), warn = FALSE),
    collapse = "\n"
  )
  expect_match(src, "drmTMB_fixef_fit_cache", fixed = TRUE)
  expect_match(src, "drmTMB_fixef_cache_lookup", fixed = TRUE)
  expect_match(src, "cached.payload == payload", fixed = TRUE)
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
    drm_warm_reuse_drop_elapsed(res$profile_warm),
    drm_warm_reuse_drop_elapsed(res$profile_cold)
  )
  expect_equal(
    drm_warm_reuse_drop_elapsed(res$boot_warm),
    drm_warm_reuse_drop_elapsed(res$boot_cold)
  )
  expect_identical(res$profile_misses, 1L)
  expect_identical(res$profile_hits, 1L)
  expect_identical(res$boot_misses, 1L)
  expect_identical(res$boot_hits, 1L)
  expect_true(is.finite(res$profile_cold_s) && is.finite(res$profile_warm_s))
  expect_true(is.finite(res$boot_cold_s) && is.finite(res$boot_warm_s))
})
