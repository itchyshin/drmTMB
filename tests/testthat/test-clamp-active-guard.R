# Wave 1 honesty guard 4 (raised by Hao Qin): when the log(sigma) soft-clamp is
# active at the optimum, the scale ran to the clamp and the fit may have
# "converged" artificially -- the objective is flat in the saturated tail, so the
# gradient is ~0 and nlminb can return convergence = 0 falsely, with estimates
# and SEs that reflect the clamp rather than the data. Previously nothing warned.
# A detector reads the reported log_sigma against the clamp band; the fit path
# warns. The detector is unit-tested with synthetic reports (deterministic); a
# fit with a narrow band forces the clamp active without a platform-dependent
# overshoot.

test_that("drm_logsigma_clamp_active flags saturation, ignores healthy and disabled", {
  band <- c(-12, 12, 3)
  on <- list(use_logsigma_clamp = 1L, logsigma_clamp = band)
  off <- list(use_logsigma_clamp = 0L, logsigma_clamp = band)
  expect_null(drm_logsigma_clamp_active(list(log_sigma = c(-0.5, 0.2)), on))
  expect_null(drm_logsigma_clamp_active(list(log_sigma = 14), off))
  info <- drm_logsigma_clamp_active(list(log_sigma = c(0.1, 14.2)), on)
  expect_false(is.null(info))
  expect_equal(info$value, 14.2)
  # bivariate scale fields are both checked
  info2 <- drm_logsigma_clamp_active(
    list(log_sigma1 = 0.1, log_sigma2 = 13.5),
    on
  )
  expect_false(is.null(info2))
  expect_equal(info2$value, 13.5)
})

test_that("drm_logsigma_clamp_active detects the lower (scale -> 0) boundary too", {
  on <- list(use_logsigma_clamp = 1L, logsigma_clamp = c(-12, 12, 3))
  # A scale at the lower clamp (e.g. meta-analysis tau -> 0) is often a
  # legitimate variance-zero boundary, but it also fires when the response is
  # on a small numeric scale and the scale coefficient is badly wrong
  # (Dinnage audit C1). The predicate must be two-sided; severity is decided
  # downstream (check_drm() reports the lower arm as a note, not a warning).
  info <- drm_logsigma_clamp_active(list(log_sigma = -13.2), on)
  expect_false(is.null(info))
  expect_equal(info$arm, "lower")
  expect_equal(info$value, -13.2)
})

test_that("drm_logsigma_clamp_active reports arm = 'upper' on the upper boundary", {
  on <- list(use_logsigma_clamp = 1L, logsigma_clamp = c(-12, 12, 3))
  info <- drm_logsigma_clamp_active(list(log_sigma = c(0.1, 14.2)), on)
  expect_equal(info$arm, "upper")
  expect_equal(info$value, 14.2)
})

test_that("drm_logsigma_clamp_active is robust to missing fields and non-finite values", {
  on <- list(use_logsigma_clamp = 1L, logsigma_clamp = c(-12, 12, 3))
  expect_null(drm_logsigma_clamp_active(list(), on))
  expect_null(drm_logsigma_clamp_active(list(log_sigma = numeric(0)), on))
  expect_null(drm_logsigma_clamp_active(list(log_sigma = c(NA_real_, 0.2)), on))
})

test_that("drm_logsigma_clamp_active ignores unclamped _mi imputation scales", {
  on <- list(use_logsigma_clamp = 1L, logsigma_clamp = c(-12, 12, 3))
  # The missing-predictor imputation scale is not clamped, so an out-of-band
  # log_sigma_mi must not be read as a clamp-active main scale.
  expect_null(drm_logsigma_clamp_active(list(log_sigma_mi = 14), on))
  expect_false(is.null(
    drm_logsigma_clamp_active(list(log_sigma = 14, log_sigma_mi = 14), on)
  ))
})

test_that("a fit with the clamp active at the optimum warns", {
  set.seed(1)
  n <- 60
  x <- stats::rnorm(n)
  dat <- data.frame(y = 1 + 0.5 * x + stats::rnorm(n, 0, 0.6), x = x)
  # A band whose upper bound sits below the true log(sigma) (~ -0.5) forces the
  # UPPER clamp active for a normal-scale fit, so the detector fires
  # deterministically (no reliance on a pathological overshoot).
  expect_warning(
    allow_nonconvergence(
      drmTMB(
        bf(y ~ x, sigma ~ 1),
        family = gaussian(),
        data = dat,
        control = drm_control(logsigma_clamp = c(-3, -0.8))
      )
    ),
    class = "drmTMB_clamp_active_warning"
  )
})

test_that("a clean fit does not emit a clamp-active warning", {
  set.seed(1)
  n <- 60
  x <- stats::rnorm(n)
  dat <- data.frame(y = 1 + 0.5 * x + stats::rnorm(n, 0, 0.6), x = x)
  expect_no_warning(
    drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  )
})

test_that("the clamp-active warning now covers non-Gaussian scale families", {
  # Wave 2 extended the clamp to all scale families, so the detector must flag a
  # non-Gaussian (gamma) scale that runs to the upper clamp.
  set.seed(2)
  n <- 120
  x <- stats::rnorm(n)
  dat <- data.frame(
    y = stats::rgamma(n, shape = 3, rate = 3 / exp(0.4 + 0.3 * x)),
    x = x
  )
  expect_warning(
    allow_nonconvergence(
      drmTMB(
        bf(y ~ x, sigma ~ 1),
        family = stats::Gamma(link = "log"),
        data = dat,
        control = drm_control(logsigma_clamp = c(-3, -0.8))
      )
    ),
    class = "drmTMB_clamp_active_warning"
  )
})

test_that("check_drm() reports a clamp-active row (warning when active, ok when not)", {
  set.seed(1)
  n <- 60
  x <- stats::rnorm(n)
  dat <- data.frame(y = 1 + 0.5 * x + stats::rnorm(n, 0, 0.6), x = x)

  clean <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  chk_clean <- check_drm(clean)
  row_clean <- chk_clean[chk_clean$check == "logsigma_clamp_active", ]
  expect_equal(nrow(row_clean), 1L)
  expect_equal(row_clean$status, "ok")

  active <- allow_nonconvergence(drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(logsigma_clamp = c(-3, -0.8))
  ))
  chk_active <- check_drm(active)
  row_active <- chk_active[chk_active$check == "logsigma_clamp_active", ]
  expect_equal(row_active$status, "warning")
})

test_that("check_drm() reports the LOWER clamp arm as a note with lower-bound wording", {
  # Dinnage audit C1 + Fisher review: a scale that runs to the lower clamp is
  # reported (it also fires when the response sits on a tiny numeric scale and
  # the scale coefficients are wrong), but as a note, not a warning, because
  # sigma -> 0 is a legitimate result (e.g. a meta-analysis at tau = 0).
  set.seed(1)
  n <- 60
  x <- stats::rnorm(n)
  dat <- data.frame(y = 1 + 0.5 * x + stats::rnorm(n, 0, 0.6), x = x)
  # A band whose LOWER bound sits above the true log(sigma) (~ -0.5) forces the
  # lower clamp active deterministically.
  fit <- allow_nonconvergence(drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(logsigma_clamp = c(0.5, 3))
  ))
  chk <- check_drm(fit)
  row <- chk[chk$check == "logsigma_clamp_active", ]
  expect_equal(nrow(row), 1L)
  expect_equal(row$status, "note")
  expect_match(row$message, "below the clamp band lower bound", fixed = TRUE)
  expect_match(row$message, "tau = 0", fixed = TRUE)
})

# Issue #1539: the bare log(1e4) scale-spread guard shared with DRModels.jl#1066.
# Unit-free: a spread of fitted log(sigma) above log(1e4) across observations is
# flagged whether or not the clamp is hit; sigma ~ 1 (zero spread) never fires.

test_that("drm_logsigma_scale_spread flags a spread above log(1e4) only", {
  expect_null(drm_logsigma_scale_spread(list(log_sigma = rep(0.3, 10))))
  expect_null(drm_logsigma_scale_spread(list(log_sigma = c(0, log(1e4)))))
  info <- drm_logsigma_scale_spread(list(log_sigma = c(-5, 5)))
  expect_false(is.null(info))
  expect_equal(info$spread, 10)
  # shifting every log(sigma) equally (rescaling y) does not change the verdict
  expect_equal(
    drm_logsigma_scale_spread(list(log_sigma = c(-5, 5) + 3))$spread,
    10
  )
  # each bivariate scale is judged on its own; _mi imputation scales are ignored
  expect_null(drm_logsigma_scale_spread(list(
    log_sigma1 = c(0, 5),
    log_sigma2 = c(0, 5)
  )))
  expect_false(is.null(drm_logsigma_scale_spread(list(
    log_sigma1 = c(0, 5),
    log_sigma2 = c(-5, 5)
  ))))
  expect_null(drm_logsigma_scale_spread(list(log_sigma_mi = c(-5, 5))))
  expect_null(drm_logsigma_scale_spread(list()))
  expect_null(drm_logsigma_scale_spread(list(log_sigma = c(NA_real_, 5, -Inf))))
})

test_that("a Gaussian sigma ~ x fit with a spread above 10^4 warns without the clamp", {
  set.seed(1539)
  n <- 1500
  x <- stats::runif(n)
  dat <- data.frame(x = x, y = stats::rnorm(n, 1, exp(-5 + 10 * x)))
  expect_warning(
    allow_nonconvergence(
      drmTMB(bf(y ~ 1, sigma ~ x), family = gaussian(), data = dat)
    ),
    class = "drmTMB_scale_spread_warning"
  )
})

test_that("a Gaussian sigma ~ x fit with a moderate spread does not warn", {
  set.seed(1539)
  n <- 400
  x <- stats::runif(n)
  dat <- data.frame(x = x, y = stats::rnorm(n, 1, exp(-1 + 2 * x)))
  expect_no_warning(
    drmTMB(bf(y ~ 1, sigma ~ x), family = gaussian(), data = dat)
  )
})

test_that("a scale spread above 10^4 demotes convergence_status to not_converged (#1999)", {
  set.seed(1539)
  n <- 1500
  x <- stats::runif(n)
  dat <- data.frame(x = x, y = stats::rnorm(n, 1, exp(-5 + 10 * x)))
  fit <- suppressWarnings(
    allow_nonconvergence(
      drmTMB(bf(y ~ 1, sigma ~ x), family = gaussian(), data = dat)
    )
  )
  expect_identical(convergence_status(fit), "not_converged")
  expect_false(is_converged(fit))
  expect_true(drm_scale_runoff(fit))
})

test_that("a moderate scale spread keeps convergence_status converged (#1999)", {
  set.seed(1539)
  n <- 400
  x <- stats::runif(n)
  dat <- data.frame(x = x, y = stats::rnorm(n, 1, exp(-1 + 2 * x)))
  fit <- drmTMB(bf(y ~ 1, sigma ~ x), family = gaussian(), data = dat)
  expect_false(drm_scale_runoff(fit))
  expect_identical(convergence_status(fit), "converged")
})
