# Live G3 bridge inference parity test for `hurdle_nbinom2` (Refs #544).
# Evidence receipt: docs/dev-log/evidence/julia-r-parity/hurdle-nbinom2-g3/receipt.md.
#
# Scope: evidence only. This file does not change `r_bridge_status` (stays
# "partial") and does not touch the `nbinom2() + hu` alias fence.

hurdle_nb2_g3_fixture <- function(n = 1800L, seed = 20260623L) {
  set.seed(seed)
  dat <- data.frame(
    x = stats::rnorm(n),
    z = stats::rnorm(n),
    w = stats::rnorm(n),
    habitat = factor(rep(c("open", "closed"), length.out = n))
  )
  X_mu <- stats::model.matrix(~ x + habitat, dat)
  X_sigma <- stats::model.matrix(~ z, dat)
  X_hu <- stats::model.matrix(~ w + habitat, dat)
  mu <- exp(as.vector(X_mu %*% c(0.40, -0.22, 0.20)))
  sigma <- exp(as.vector(X_sigma %*% c(-0.75, 0.18)))
  hu <- stats::plogis(as.vector(X_hu %*% c(-0.85, 0.45, -0.35)))
  p0 <- stats::dnbinom(0, size = 1 / sigma^2, mu = mu)
  positive_u <- p0 + pmax(stats::runif(n), .Machine$double.eps) * (1 - p0)
  dat$count <- ifelse(
    stats::runif(n) < hu,
    0,
    stats::qnbinom(positive_u, size = 1 / sigma^2, mu = mu)
  )
  dat
}

test_that("hurdle_nbinom2 G3 fixture and capability row stay at partial", {
  dat <- hurdle_nb2_g3_fixture(n = 60L)
  expect_true(all(c("count", "x", "z", "w", "habitat") %in% names(dat)))
  expect_true(all(dat$count >= 0))
  caps <- drmTMB:::drm_julia_capability_comparison()
  row <- caps[caps$capability_id == "hurdle_nbinom2", , drop = FALSE]
  expect_identical(nrow(row), 1L)
  expect_identical(row$r_bridge_status, "partial")
})

test_that("live: hurdle_nbinom2 G3 confint, predict, fitted, residuals, quantile match tmb", {
  drm_skip_live_julia()
  drm_test_local_julia_home()

  dat <- hurdle_nb2_g3_fixture()
  fml <- bf(count ~ x + habitat, sigma ~ z, hu ~ w + habitat)
  fam <- truncated_nbinom2()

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
  expect_identical(nrow(wm), 8L)
  expect_lt(max(abs(wm$lower_tmb - wm$lower_jl)), 1e-4)
  expect_lt(max(abs(wm$upper_tmb - wm$upper_jl)), 1e-4)

  pt_j <- profile_targets(fj)
  expect_true(all(pt_j$profile_ready))

  for (target in c("fixef:mu:x", "fixef:sigma:z", "fixef:hu:w")) {
    pr_t <- stats::confint(ft, parm = target, method = "profile")
    pr_j <- stats::confint(fj, parm = target, method = "profile")
    expect_identical(pr_j$conf.status[1L], "profile", info = target)
    expect_lt(abs(pr_t$lower[1L] - pr_j$lower[1L]), 1e-4, label = paste(target, "lower"))
    expect_lt(abs(pr_t$upper[1L] - pr_j$upper[1L]), 1e-4, label = paste(target, "upper"))
  }

  for (target in c("fixef:mu:x", "fixef:hu:w")) {
    bt_t <- stats::confint(ft, parm = target, method = "bootstrap", R = 99L, seed = 20260824L)
    bt_j <- stats::confint(fj, parm = target, method = "bootstrap", R = 99L, seed = 20260824L)
    expect_identical(bt_j$conf.status[1L], "bootstrap", info = target)
    expect_true(
      (bt_t$lower[1L] <= bt_j$upper[1L]) && (bt_j$lower[1L] <= bt_t$upper[1L]),
      info = paste("bootstrap overlap:", target)
    )
  }

  nd <- dat[seq_len(10L), , drop = FALSE]
  for (dp in c("mu", "sigma", "hu")) {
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
  expect_lt(max(abs(stats::fitted(ft) - stats::fitted(fj))), 1e-6)
  expect_lt(max(abs(stats::residuals(ft) - stats::residuals(fj))), 1e-6)
  qt_r <- as.matrix(stats::predict(ft, newdata = nd, type = "quantile", prob = c(0.25, 0.5, 0.75)))
  qj_r <- as.matrix(stats::predict(fj, newdata = nd, type = "quantile", prob = c(0.25, 0.5, 0.75)))
  expect_lt(max(abs(qt_r - qj_r)), 1e-6)
})
