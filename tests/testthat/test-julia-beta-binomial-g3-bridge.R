# Live G3 bridge inference parity test for `fe_beta_binomial` (Refs #544).
# Evidence receipt: docs/dev-log/evidence/julia-r-parity/beta-binomial-g3/receipt.md.
#
# Scope: evidence only. This file does not change `r_bridge_status` (stays
# "partial") and does not touch production R or C++ code.

beta_binomial_g3_fixture <- function(n = 1200L, seed = 20260510L) {
  set.seed(seed)
  dat <- data.frame(
    x = stats::rnorm(n),
    z = stats::rnorm(n),
    trials = sample(8:24, n, replace = TRUE)
  )
  mu <- stats::plogis(-0.20 + 0.70 * dat$x)
  sigma <- exp(-1.10 + 0.25 * dat$z)
  phi <- 1 / sigma^2
  p <- stats::rbeta(n, shape1 = mu * phi, shape2 = (1 - mu) * phi)
  dat$success <- stats::rbinom(n, size = dat$trials, prob = p)
  dat$failure <- dat$trials - dat$success
  dat
}

test_that("fe_beta_binomial G3 fixture and capability row stay at partial", {
  dat <- beta_binomial_g3_fixture(n = 60L)
  expect_identical(dat$success + dat$failure, dat$trials)
  caps <- drmTMB:::drm_julia_capability_comparison()
  row <- caps[caps$capability_id == "fe_beta_binomial", , drop = FALSE]
  expect_identical(nrow(row), 1L)
  expect_identical(row$r_bridge_status, "partial")
})

test_that("live: fe_beta_binomial G3 confint, predict, fitted, and residuals match tmb", {
  drm_skip_live_julia()
  drm_test_local_julia_home()

  dat <- beta_binomial_g3_fixture()
  fml <- bf(cbind(success, failure) ~ x, sigma ~ z)
  fam <- beta_binomial()

  ft <- drmTMB(fml, family = fam, data = dat, engine = "tmb")
  fj <- drmTMB(fml, family = fam, data = dat, engine = "julia")

  expect_identical(fj$estimator, "ML")
  expect_identical(as.integer(attr(logLik(fj), "df")), as.integer(attr(logLik(ft), "df")))
  expect_identical(as.integer(nobs(fj)), as.integer(nobs(ft)))
  expect_lt(abs(as.numeric(logLik(ft)) - as.numeric(logLik(fj))), 1e-4)

  wt <- stats::confint(ft, method = "wald")
  wj <- stats::confint(fj, method = "wald")
  expect_setequal(wt$parm, wj$parm)
  wm <- merge(wt, wj, by = "parm", suffixes = c("_tmb", "_jl"))
  expect_identical(nrow(wm), 4L)
  expect_lt(max(abs(wm$lower_tmb - wm$lower_jl)), 1e-4)
  expect_lt(max(abs(wm$upper_tmb - wm$upper_jl)), 1e-4)

  pt_j <- profile_targets(fj)
  expect_true(all(pt_j$profile_ready))

  for (target in c("fixef:mu:x", "fixef:sigma:z")) {
    pr_t <- stats::confint(ft, parm = target, method = "profile")
    pr_j <- stats::confint(fj, parm = target, method = "profile")
    expect_identical(pr_j$conf.status[1L], "profile", info = target)
    expect_lt(abs(pr_t$lower[1L] - pr_j$lower[1L]), 1e-4, label = paste(target, "lower"))
    expect_lt(abs(pr_t$upper[1L] - pr_j$upper[1L]), 1e-4, label = paste(target, "upper"))
  }

  for (target in c("fixef:mu:x", "fixef:sigma:z")) {
    bt_t <- stats::confint(ft, parm = target, method = "bootstrap", R = 99L, seed = 20260824L)
    bt_j <- stats::confint(fj, parm = target, method = "bootstrap", R = 99L, seed = 20260824L)
    expect_identical(bt_j$conf.status[1L], "bootstrap", info = target)
    expect_true(
      (bt_t$lower[1L] <= bt_j$upper[1L]) && (bt_j$lower[1L] <= bt_t$upper[1L]),
      info = paste("bootstrap overlap:", target)
    )
  }

  nd <- dat[seq_len(10L), , drop = FALSE]
  for (dp in c("mu", "sigma")) {
    for (tp in c("response", "link")) {
      expect_lt(
        max(abs(
          as.numeric(stats::predict(ft, newdata = nd, dpar = dp, type = tp)) -
            as.numeric(stats::predict(fj, newdata = nd, dpar = dp, type = tp))
        )),
        1e-6,
        label = paste(dp, tp)
      )
    }
  }
  expect_lt(max(abs(as.numeric(stats::fitted(ft)) - as.numeric(stats::fitted(fj)))), 1e-6)
  expect_lt(max(abs(as.numeric(stats::residuals(ft)) - as.numeric(stats::residuals(fj)))), 1e-6)
})
