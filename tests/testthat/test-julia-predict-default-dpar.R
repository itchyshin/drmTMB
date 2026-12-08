# predict() with dpar = NULL must default to the location parameter "mu" on
# the Julia bridge, as the native engine does, whatever order the engine
# lists its coefficient blocks in. A hurdle NB2 bridge fit lists "hu" first.
test_that("bridge predict() default dpar is mu when hu is listed first", {
  result <- list(
    coef_names = c("hu_(Intercept)", "mu_(Intercept)", "mu_x", "sigma_(Intercept)"),
    coefficients = c(0.3, 0.1, 0.4, -0.2),
    vcov = diag(c(0.01, 0.02, 0.03, 0.04)),
    loglik = -12.5, aic = 33, bic = 35, df = 4L, nobs = 6L,
    converged = TRUE, fitted = seq_len(6), residuals = rep(0.1, 6),
    sigma = rep(0.8, 6), corpairs = list()
  )
  fit <- drmTMB:::new_drmTMB_julia(
    result = result,
    call = quote(drmTMB(bf(y ~ x, sigma ~ 1, hu ~ 1), family = truncated_nbinom2(),
                        data = dat, engine = "julia")),
    formula = bf(y ~ x, sigma ~ 1, hu ~ 1),
    family = truncated_nbinom2(),
    data = data.frame(y = seq_len(6), x = seq_len(6)),
    family_type = "truncated_nbinom2"
  )
  expect_identical(names(fit$coefficients)[[1L]], "hu")
  expect_equal(predict(fit), predict(fit, dpar = "mu"))
  expect_equal(predict(fit, newdata = data.frame(x = 1)),
               predict(fit, newdata = data.frame(x = 1), dpar = "mu"))
})

# Live: default predict() on engine = "julia" must equal the native default for
# every multi-dpar model the default touches (hurdle NB2 lists "hu" first on the
# bridge; zero-inflated and location-scale fits list other blocks), and an
# explicit dpar = must still work.
test_that("live: bridge predict() default is mu and matches TMB for multi-dpar fits", {
  drm_skip_live_julia()
  testthat::skip_if_not_installed("JuliaCall")
  testthat::skip_if_not_installed("callr")
  pkg <- normalizePath(testthat::test_path("..", ".."), mustWork = TRUE)
  jl_path <- drm_test_drmjl_path()
  res <- callr::r(
    function(pkg, jl_path) {
      julia_home <- Sys.getenv("DRM_JL_JULIA_HOME", Sys.getenv("JULIA_HOME", ""))
      if (nzchar(julia_home)) Sys.setenv(JULIA_HOME = julia_home)
      options(drmTMB.DRM.jl.path = jl_path)
      Sys.setenv(DRM_JL_PATH = jl_path)
      suppressMessages(pkgload::load_all(pkg, quiet = TRUE))
      n <- 400
      set.seed(20261208)
      dat <- data.frame(x = stats::rnorm(n), z = stats::rnorm(n), w = stats::rnorm(n))
      mu <- exp(0.4 - 0.22 * dat$x)
      sigma <- exp(-0.75 + 0.18 * dat$z)
      p_extra <- stats::plogis(-0.85 + 0.45 * dat$w)
      p0 <- stats::dnbinom(0, size = 1 / sigma^2, mu = mu)
      u <- p0 + pmax(stats::runif(n), .Machine$double.eps) * (1 - p0)
      dat$count <- ifelse(stats::runif(n) < p_extra, 0,
                          stats::qnbinom(u, size = 1 / sigma^2, mu = mu))
      dat$zi_count <- ifelse(stats::runif(n) < p_extra, 0L,
                             stats::rnbinom(n, size = 1 / sigma^2, mu = mu))
      dat$y <- 0.3 + 0.5 * dat$x + exp(-0.4 + 0.3 * dat$z) * stats::rnorm(n)
      nd <- data.frame(x = c(-0.5, 0.2, 1.1), z = c(0.1, -0.3, 0.8), w = c(0, 1, -1))
      cases <- list(
        hurdle = list(
          formula = drmTMB::bf(count ~ x, sigma ~ z, hu ~ w),
          family = drmTMB::truncated_nbinom2(), extra = "hu"),
        zi = list(
          formula = drmTMB::bf(zi_count ~ x, sigma ~ z, zi ~ w),
          family = drmTMB::nbinom2(), extra = NULL),
        lss = list(
          formula = drmTMB::bf(y ~ x, sigma ~ z),
          family = stats::gaussian(), extra = "sigma")
      )
      lapply(cases, function(case) {
        ft <- drmTMB::drmTMB(case$formula, family = case$family, data = dat, engine = "tmb")
        fj <- drmTMB::drmTMB(case$formula, family = case$family, data = dat, engine = "julia")
        out <- list(
          first_block = names(fj$coefficients)[[1L]],
          default_tmb = stats::predict(ft),
          default_julia = stats::predict(fj),
          mu_julia = stats::predict(fj, dpar = "mu"),
          new_tmb = stats::predict(ft, newdata = nd),
          new_julia = stats::predict(fj, newdata = nd)
        )
        if (!is.null(case$extra)) {
          out$extra_tmb <- stats::predict(ft, dpar = case$extra)
          out$extra_julia <- stats::predict(fj, dpar = case$extra)
        }
        out
      })
    },
    args = list(pkg = pkg, jl_path = jl_path),
    error = "stack"
  )

  # the regression this PR fixes: the hurdle bridge lists "hu" first
  expect_identical(res$hurdle$first_block, "hu")
  for (nm in names(res)) {
    r <- res[[nm]]
    # default is mu, not the first block, and equals the native default
    expect_equal(r$default_julia, r$mu_julia, tolerance = 1e-12, info = nm)
    expect_equal(r$default_julia, r$default_tmb, tolerance = 1e-4, info = nm)
    expect_equal(r$new_julia, r$new_tmb, tolerance = 1e-4, info = nm)
    # an explicit dpar = still selects that block (and is not mu)
    if (!is.null(r$extra_julia)) {
      expect_equal(r$extra_julia, r$extra_tmb, tolerance = 1e-4, info = nm)
      expect_gt(max(abs(r$extra_julia - r$default_julia)), 1e-3)
    }
  }
})
