test_that("Julia bridge matches native cumulative logit with two categories (#1714)", {
  skip_if_not_installed("JuliaCall")
  drm_skip_live_julia()
  jl_path <- drm_test_drmjl_path("DRM_JL_PATH")
  skip_if(!nzchar(jl_path) || !dir.exists(jl_path), "DRM_JL_PATH not available")
  drm_test_local_drmjl_path(jl_path)
  drm_test_local_julia_home()

  set.seed(1714)
  n <- 300
  x <- stats::rnorm(n)
  y <- stats::rbinom(n, 1L, stats::plogis(0.5 + x))
  dat <- data.frame(
    y = ordered(c("lo", "hi")[y + 1L], levels = c("lo", "hi")),
    yb = y,
    x = x
  )
  form <- bf(y ~ x)
  fit_tmb <- drmTMB(form, family = cumulative_logit(), data = dat, engine = "tmb")
  fit_julia <- drmTMB(
    form,
    family = cumulative_logit(),
    data = dat,
    engine = "julia"
  )

  expect_equal(coef(fit_julia, "mu"), coef(fit_tmb, "mu"), tolerance = 1e-3)
  expect_named(fit_julia$ordinal$cutpoints, "lo|hi")
  expect_equal(
    fit_julia$ordinal$cutpoints,
    fit_tmb$ordinal$cutpoints,
    tolerance = 1e-3
  )
  expect_equal(
    as.numeric(logLik(fit_julia)),
    as.numeric(logLik(fit_tmb)),
    tolerance = 1e-4
  )
})
