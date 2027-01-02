# Wave-1 r_bridge_status promotion (experimental -> partial) and converged 64-tip
# SE_PASS + profile/bootstrap receipt for gaussian_phylo_mean (2027-01-02, Refs #544).

test_that("gaussian_phylo_mean is locked at r_bridge_status=partial and claim_status=covered", {
  registry <- drmTMB:::drm_julia_capability_comparison()
  row <- registry[registry$capability_id == "gaussian_phylo_mean", , drop = FALSE]

  expect_identical(nrow(row), 1L)
  expect_identical(row$r_bridge_status, "partial")
  expect_identical(row$claim_status, "covered")
  expect_true(grepl(
    "PROMOTED r_bridge_status experimental -> partial 2027-01-02",
    row$claim_boundary,
    fixed = TRUE
  ))
  expect_true(grepl("test-julia-gaussian-phylo-mean-bridge.R", row$claim_boundary, fixed = TRUE))
  expect_true(grepl("SE_PASS", row$claim_boundary, fixed = TRUE))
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
  inst_row <- inst_tbl[inst_tbl$capability_id == "gaussian_phylo_mean", , drop = FALSE]
  expect_identical(nrow(inst_row), 1L)
  expect_identical(inst_row$r_bridge_status, "partial")
  expect_identical(inst_row$claim_status, "covered")
})

test_that("gaussian_phylo_mean runs unopted non-interactively and passes 64-tip SE, fitted, and profile/bootstrap parity", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("ape")

  # 1. Wave-1 unopted non-interactive Rscript subprocess check (docs/design/192)
  sub_script <- tempfile(fileext = ".R")
  on.exit(unlink(sub_script), add = TRUE)
  writeLines(c(
    "suppressMessages(library(drmTMB))",
    "set.seed(404L)",
    "tr <- ape::rcoal(16L)",
    "tr$tip.label <- paste0('sp_', seq_len(16L))",
    "tr$edge.length <- tr$edge.length / max(diag(ape::vcv.phylo(tr)))",
    "C <- ape::vcv.phylo(tr, corr = TRUE)",
    "b <- drop(t(chol(C)) %*% stats::rnorm(16L)) * 0.7",
    "names(b) <- tr$tip.label",
    "sp <- factor(rep(tr$tip.label, each = 3L), levels = tr$tip.label)",
    "x <- stats::rnorm(48L)",
    "d <- data.frame(y = 0.4 + 0.6 * x + b[as.character(sp)] + stats::rnorm(48L, 0, 0.5), x = x, species = sp)",
    "fit <- drmTMB(bf(y ~ x + phylo(1 | species, tree = tr), sigma ~ 1), family = stats::gaussian(), data = d, engine = 'julia')",
    "stopifnot(inherits(fit, 'drmTMB_julia'), isTRUE(is_converged(fit)), is.finite(as.numeric(stats::logLik(fit))))",
    "cat('UNOPTED_PHYLO_MEAN_OK\\n')"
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
  expect_true(any(grepl("UNOPTED_PHYLO_MEAN_OK", out, fixed = TRUE)), info = paste(out, collapse = "\n"))

  # 2. Seed-404 64-tip x 3 draw (unit-height tree so raw == correlation phylo SD)
  set.seed(404L)
  tr64 <- ape::rcoal(64L)
  tr64$tip.label <- paste0("sp_", seq_len(64L))
  tr64$edge.length <- tr64$edge.length / max(diag(ape::vcv.phylo(tr64)))
  C64 <- ape::vcv.phylo(tr64, corr = TRUE)
  b64 <- drop(t(chol(C64)) %*% stats::rnorm(64L)) * 0.7
  names(b64) <- tr64$tip.label
  sp64 <- factor(rep(tr64$tip.label, each = 3L), levels = tr64$tip.label)
  xp64 <- stats::rnorm(64L * 3L)
  dat_p64 <- data.frame(
    y = 0.4 + 0.6 * xp64 + b64[as.character(sp64)] + stats::rnorm(64L * 3L, 0, 0.5),
    x = xp64,
    species = sp64
  )

  ft <- drmTMB(bf(y ~ x + phylo(1 | species, tree = tr64), sigma ~ 1), family = stats::gaussian(), data = dat_p64, engine = "tmb")
  fj <- drmTMB(bf(y ~ x + phylo(1 | species, tree = tr64), sigma ~ 1), family = stats::gaussian(), data = dat_p64, engine = "julia")

  expect_true(is_converged(ft))
  expect_true(is_converged(fj))
  expect_lt(max(abs(unlist(fixef(ft)) - unlist(fixef(fj)))), 1e-7)
  expect_lt(abs(as.numeric(stats::logLik(ft)) - as.numeric(stats::logLik(fj))), 1e-9)

  se_t <- sqrt(diag(as.matrix(stats::vcov(ft))))
  se_j <- sqrt(diag(as.matrix(stats::vcov(fj))))
  expect_lt(max(abs(se_t - se_j) / pmax(abs(se_t), 1e-12)), 1e-5)
  expect_equal(unname(ft$sdpars$mu[[1L]]), unname(fj$sdpars$mu[[1L]]), tolerance = 1e-5)

  expect_lt(max(abs(stats::fitted(ft) - stats::fitted(fj))), 1e-7)
  expect_lt(max(abs(stats::residuals(ft) - stats::residuals(fj))), 1e-7)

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
