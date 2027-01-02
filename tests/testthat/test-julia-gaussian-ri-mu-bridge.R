# Wave-1 bridge promotion and live post-fit/interval parity for
# gaussian_random_intercept_mu (2027-01-02, Refs #544).
# Locks against drm_julia_capability_comparison() and
# inst/extdata/julia-capabilities.tsv (no .Rbuildignore docs/ paths).

test_that("gaussian_random_intercept_mu is locked at partial/partial in registry and extdata TSV", {
  registry <- drmTMB:::drm_julia_capability_comparison()
  row <- registry[registry$capability_id == "gaussian_random_intercept_mu", , drop = FALSE]

  expect_identical(nrow(row), 1L)
  expect_identical(row$r_bridge_status, "partial")
  expect_identical(row$claim_status, "partial")
  expect_true(grepl(
    "PROMOTED r_bridge_status experimental -> partial 2027-01-02",
    row$claim_boundary,
    fixed = TRUE
  ))
  expect_true(grepl("test-julia-gaussian-ri-mu-bridge.R", row$claim_boundary, fixed = TRUE))
  expect_true(grepl("NOT interval coverage", row$claim_boundary, fixed = TRUE))

  inst_path <- system.file("extdata", "julia-capabilities.tsv", package = "drmTMB")
  if (!nzchar(inst_path)) {
    inst_path <- testthat::test_path("..", "..", "inst", "extdata", "julia-capabilities.tsv")
  }
  expect_true(nzchar(inst_path) && file.exists(inst_path))
  inst_tbl <- utils::read.delim(
    inst_path,
    stringsAsFactors = FALSE,
    check.names = FALSE,
    quote = "",
    encoding = "UTF-8"
  )
  inst_row <- inst_tbl[inst_tbl$capability_id == "gaussian_random_intercept_mu", , drop = FALSE]
  expect_identical(nrow(inst_row), 1L)
  expect_identical(inst_row$r_bridge_status, "partial")
  expect_identical(inst_row$claim_status, "partial")
})

test_that("gaussian_random_intercept_mu runs unopted non-interactively and matches TMB post-fit and profile/bootstrap CIs", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")

  # 1. Wave-1 unopted non-interactive Rscript subprocess check (docs/design/192)
  sub_script <- tempfile(fileext = ".R")
  on.exit(unlink(sub_script), add = TRUE)
  writeLines(c(
    "suppressMessages(library(drmTMB))",
    "set.seed(20270102L)",
    "g <- factor(rep(paste0('g', 1:6), each = 6L))",
    "x <- stats::rnorm(36L)",
    "u <- stats::rnorm(6L, 0, 0.6)",
    "d <- data.frame(y = 0.4 + 0.7 * x + u[g] + stats::rnorm(36L, 0, 0.5), x = x, g = g)",
    "fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = stats::gaussian(), data = d, engine = 'julia')",
    "stopifnot(inherits(fit, 'drmTMB_julia'), isTRUE(is_converged(fit)), is.finite(as.numeric(stats::logLik(fit))))",
    "cat('UNOPTED_RI_OK\\n')"
  ), sub_script)

  rscript_bin <- file.path(R.home("bin"), "Rscript")
  out <- system2(
    rscript_bin,
    args = c("--no-init-file", sub_script),
    stdout = TRUE,
    stderr = TRUE,
    env = c(
      "DRMTMB_JULIA_TESTS=",
      "NOT_CRAN=",
      "_R_CHECK_PACKAGE_NAME_=",
      "TESTTHAT_IS_CHECKING="
    )
  )
  status <- attr(out, "status")
  expect_true(is.null(status) || identical(status, 0L), info = paste(out, collapse = "\n"))
  expect_true(any(grepl("UNOPTED_RI_OK", out, fixed = TRUE)), info = paste(out, collapse = "\n"))

  # 2. Exact parity_ranef.R dat_ri draw (n = 150, 15 groups x 10, seed 20260904)
  set.seed(20260904L)
  ng <- 15L
  per <- 10L
  n <- ng * per
  g <- factor(rep(paste0("g", seq_len(ng)), each = per))
  x <- stats::rnorm(n)
  u <- stats::rnorm(ng, 0, 0.6)
  ux <- stats::rnorm(ng, 0, 0.4)
  dat_ri <- data.frame(y = 0.5 + 0.8 * x + u[g] + stats::rnorm(n, 0, 0.7), x = x, g = g)

  ft <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = stats::gaussian(), data = dat_ri, engine = "tmb")
  fj <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = stats::gaussian(), data = dat_ri, engine = "julia")

  expect_true(is_converged(ft))
  expect_true(is_converged(fj))
  expect_lt(max(abs(unlist(fixef(ft)) - unlist(fixef(fj)))), 1e-8)
  expect_lt(abs(as.numeric(stats::logLik(ft)) - as.numeric(stats::logLik(fj))), 1e-9)

  se_t <- sqrt(diag(as.matrix(stats::vcov(ft))))
  se_j <- sqrt(diag(as.matrix(stats::vcov(fj))))
  expect_lt(max(abs(se_t - se_j) / pmax(abs(se_t), 1e-12)), 1e-5)
  expect_equal(unname(ft$sdpars$mu[[1L]]), unname(fj$sdpars$mu[[1L]]), tolerance = 1e-6)

  expect_lt(max(abs(stats::fitted(ft) - stats::fitted(fj))), 1e-8)
  expect_lt(max(abs(stats::residuals(ft) - stats::residuals(fj))), 1e-8)
  expect_lt(max(abs(stats::predict(ft) - stats::predict(fj))), 1e-8)

  ci_prof_t <- stats::confint(ft, parm = "fixef:mu:x", method = "profile")
  ci_prof_j <- stats::confint(fj, parm = "fixef:mu:x", method = "profile")
  sc_p <- max(abs(c(ci_prof_t$lower, ci_prof_t$upper, ci_prof_j$lower, ci_prof_j$upper)), 1e-12)
  expect_lt(max(abs(c(ci_prof_t$lower - ci_prof_j$lower, ci_prof_t$upper - ci_prof_j$upper))) / sc_p, 1e-5)

  set.seed(20260824L)
  ci_boot_t <- stats::confint(ft, parm = "fixef:mu:x", method = "bootstrap", R = 29L)
  set.seed(20260824L)
  ci_boot_j <- stats::confint(fj, parm = "fixef:mu:x", method = "bootstrap", R = 29L)
  expect_gt(min(ci_boot_t$upper, ci_boot_j$upper), max(ci_boot_t$lower, ci_boot_j$lower))
})
