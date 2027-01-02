# Wave-1 bridge promotion, post-fit/bootstrap verification, and DRModels.jl#2171
# citation refresh for gaussian_reml_random_intercept_mu (2027-01-02, Refs #1142, Refs #544).

test_that("gaussian_reml_random_intercept_mu is locked at partial/partial on route reml", {
  registry <- drmTMB:::drm_julia_capability_comparison()
  row <- registry[registry$capability_id == "gaussian_reml_random_intercept_mu", , drop = FALSE]

  expect_identical(nrow(row), 1L)
  expect_identical(row$route, "reml")
  expect_identical(row$r_bridge_status, "partial")
  expect_identical(row$claim_status, "partial")
  expect_true(grepl(
    "PROMOTED r_bridge_status and claim_status experimental -> partial 2027-01-02",
    row$claim_boundary,
    fixed = TRUE
  ))
  expect_true(grepl("test-julia-gaussian-reml-ri-mu-bridge.R", row$claim_boundary, fixed = TRUE))
  expect_true(grepl("DRModels.jl#2171", row$claim_boundary, fixed = TRUE))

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
  inst_row <- inst_tbl[inst_tbl$capability_id == "gaussian_reml_random_intercept_mu", , drop = FALSE]
  expect_identical(nrow(inst_row), 1L)
  expect_identical(inst_row$route, "reml")
  expect_identical(inst_row$r_bridge_status, "partial")
  expect_identical(inst_row$claim_status, "partial")
})

test_that("gaussian_reml_random_intercept_mu runs unopted non-interactively with REML honesty and post-fit/bootstrap parity", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")

  # 1. Wave-1 unopted non-interactive Rscript subprocess check (docs/design/192)
  sub_script <- tempfile(fileext = ".R")
  on.exit(unlink(sub_script), add = TRUE)
  writeLines(c(
    "suppressMessages(library(drmTMB))",
    "set.seed(20270102L)",
    "g <- factor(rep(seq_len(6L), each = 6L))",
    "x <- stats::rnorm(36L)",
    "u <- stats::rnorm(6L, 0, 0.6)",
    "d <- data.frame(y = 0.4 + 0.8 * x + u[as.integer(g)] + stats::rnorm(36L, 0, 0.5), x = x, g = g)",
    "fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = stats::gaussian(), data = d, REML = TRUE, engine = 'julia')",
    "stopifnot(inherits(fit, 'drmTMB_julia'), identical(fit$estimator, 'REML'), isTRUE(fit$effective_REML), isTRUE(is_converged(fit)))",
    "cat('UNOPTED_REML_RI_OK\\n')"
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
  expect_true(any(grepl("UNOPTED_REML_RI_OK", out, fixed = TRUE)), info = paste(out, collapse = "\n"))

  # 2. Exact reml-uncited Cell 2 draw (n = 150, 15 groups x 10, seed 11)
  set.seed(11L)
  ng <- 15L
  nper <- 10L
  gg <- factor(rep(seq_len(ng), each = nper))
  u <- stats::rnorm(ng, sd = 0.7)
  x2 <- stats::rnorm(ng * nper)
  dat_reml <- data.frame(
    y = 0.4 + 0.9 * x2 + u[as.integer(gg)] + stats::rnorm(ng * nper, sd = 0.5),
    x = x2,
    g = gg
  )

  ft <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = stats::gaussian(), data = dat_reml, REML = TRUE, engine = "tmb")
  fj <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = stats::gaussian(), data = dat_reml, REML = TRUE, engine = "julia")
  fj_ml <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = stats::gaussian(), data = dat_reml, REML = FALSE, engine = "julia")

  expect_true(is_converged(ft))
  expect_true(is_converged(fj))
  expect_identical(ft$estimator, "REML")
  expect_identical(fj$estimator, "REML")
  expect_true(isTRUE(fj$effective_REML))
  expect_identical(as.character(fj$bridge$estim_method)[[1L]], "REML")
  expect_gt(as.numeric(stats::logLik(fj_ml)) - as.numeric(stats::logLik(fj)), 3.0)

  expect_lt(max(abs(unlist(fixef(ft)) - unlist(fixef(fj)))), 1e-8)
  expect_lt(abs(as.numeric(stats::logLik(ft)) - as.numeric(stats::logLik(fj))), 1e-9)

  se_t <- sqrt(diag(as.matrix(stats::vcov(ft))))
  se_j <- sqrt(diag(as.matrix(stats::vcov(fj))))
  expect_lt(max(abs(se_t - se_j) / pmax(abs(se_t), 1e-12)), 1e-5)
  expect_equal(unname(ft$sdpars$mu[[1L]]), unname(fj$sdpars$mu[[1L]]), tolerance = 1e-6)

  expect_lt(max(abs(stats::fitted(ft) - stats::fitted(fj))), 1e-6)
  expect_lt(max(abs(stats::residuals(ft) - stats::residuals(fj))), 1e-6)
  expect_lt(max(abs(stats::predict(ft) - stats::predict(fj))), 1e-6)

  set.seed(20260824L)
  ci_boot_t <- stats::confint(ft, parm = "fixef:mu:x", method = "bootstrap", R = 29L)
  set.seed(20260824L)
  ci_boot_j <- stats::confint(fj, parm = "fixef:mu:x", method = "bootstrap", R = 29L)
  expect_gt(min(ci_boot_t$upper, ci_boot_j$upper), max(ci_boot_t$lower, ci_boot_j$lower))
})
