# Wave-1 r_bridge_status promotion (experimental -> partial) and live parity
# receipt for phylo_count_large_p (2027-01-02, Refs #544).

test_that("phylo_count_large_p is locked at r_bridge_status=partial and claim_status=covered", {
  registry <- drmTMB:::drm_julia_capability_comparison()
  row <- registry[registry$capability_id == "phylo_count_large_p", , drop = FALSE]

  expect_identical(nrow(row), 1L)
  expect_identical(row$r_bridge_status, "partial")
  expect_identical(row$claim_status, "covered")
  expect_true(grepl(
    "PROMOTED r_bridge_status experimental -> partial 2027-01-02",
    row$claim_boundary,
    fixed = TRUE
  ))
  expect_true(grepl("test-julia-phylo-count-bridge.R", row$claim_boundary, fixed = TRUE))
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
  inst_row <- inst_tbl[inst_tbl$capability_id == "phylo_count_large_p", , drop = FALSE]
  expect_identical(nrow(inst_row), 1L)
  expect_identical(inst_row$r_bridge_status, "partial")
  expect_identical(inst_row$claim_status, "covered")
})

test_that("phylo_count_large_p runs unopted non-interactively and passes Poisson and NB2 SE/post-fit smoke", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("ape")

  sub_script <- tempfile(fileext = ".R")
  on.exit(unlink(sub_script), add = TRUE)
  writeLines(c(
    "suppressMessages(library(drmTMB))",
    "set.seed(512L)",
    "tr <- ape::compute.brlen(ape::rcoal(24L), method = 'Grafen', power = 0.7)",
    "tr$tip.label <- paste0('sp_', seq_len(24L))",
    "tr$edge.length <- tr$edge.length / max(diag(ape::vcv.phylo(tr)))",
    "C <- ape::vcv.phylo(tr, corr = TRUE)",
    "u <- drop(t(chol(C)) %*% stats::rnorm(24L)) * 0.8",
    "names(u) <- tr$tip.label",
    "sp <- factor(rep(tr$tip.label, each = 4L), levels = tr$tip.label)",
    "x <- stats::rnorm(96L)",
    "d <- data.frame(y = stats::rpois(96L, exp(0.4 + 0.5 * x + u[as.character(sp)])), x = x, species = sp)",
    "fit <- drmTMB(bf(y ~ x + phylo(1 | species, tree = tr)), family = stats::poisson(), data = d, engine = 'julia')",
    "stopifnot(inherits(fit, 'drmTMB_julia'), isTRUE(is_converged(fit)), is.finite(as.numeric(stats::logLik(fit))))",
    "cat('UNOPTED_PHYLO_COUNT_OK\\n')"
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
  expect_true(any(grepl("UNOPTED_PHYLO_COUNT_OK", out, fixed = TRUE)), info = paste(out, collapse = "\n"))

  set.seed(512L)
  p <- 24L
  m <- 4L
  tr <- ape::compute.brlen(ape::rcoal(p), method = "Grafen", power = 0.7)
  tr$tip.label <- paste0("sp_", seq_len(p))
  tr$edge.length <- tr$edge.length / max(diag(ape::vcv.phylo(tr)))
  C <- ape::vcv.phylo(tr, corr = TRUE)
  u <- drop(t(chol(C)) %*% stats::rnorm(p)) * 0.8
  names(u) <- tr$tip.label
  sp <- factor(rep(tr$tip.label, each = m), levels = tr$tip.label)
  n <- p * m
  x <- stats::rnorm(n)
  eta <- 0.4 + 0.5 * x + u[as.character(sp)]

  se_rel <- function(ft, fj) {
    st <- sqrt(diag(as.matrix(stats::vcov(ft))))
    sj <- sqrt(diag(as.matrix(stats::vcov(fj))))
    names(sj) <- sub("^([^_]+)_", "\\1:", names(sj))
    common <- intersect(names(st), names(sj))
    max(abs(st[common] - sj[common]) / pmax(abs(st[common]), 1e-12))
  }

  d_pois <- data.frame(y = stats::rpois(n, exp(eta)), x = x, species = sp)
  f_pois <- bf(y ~ x + phylo(1 | species, tree = tr))
  ft_p <- drmTMB(f_pois, family = stats::poisson(), data = d_pois, engine = "tmb")
  fj_p <- drmTMB(f_pois, family = stats::poisson(), data = d_pois, engine = "julia")

  expect_true(is_converged(ft_p) && is_converged(fj_p))
  expect_lt(max(abs(unlist(stats::coef(ft_p)) - unlist(stats::coef(fj_p)))), 1e-5)
  expect_lt(abs(as.numeric(stats::logLik(ft_p)) - as.numeric(stats::logLik(fj_p))), 1e-6)
  expect_lt(se_rel(ft_p, fj_p), 1e-3)
  expect_lt(abs(unname(ft_p$sdpars$mu[[1L]]) - unname(fj_p$sdpars$mu[[1L]])), 1e-5)
  expect_length(stats::fitted(fj_p), n)
  expect_true(all(is.finite(stats::fitted(fj_p))))
  expect_true(all(is.finite(stats::residuals(fj_p))))
  expect_lt(max(abs(unname(stats::fitted(fj_p)) - unname(stats::predict(fj_p, newdata = d_pois)))), 1e-10)
  expect_lt(max(abs(unname(stats::residuals(fj_p)) - (d_pois$y - unname(stats::fitted(fj_p))))), 1e-10)

  d_nb2 <- data.frame(y = stats::rnbinom(n, mu = exp(eta), size = 3), x = x, species = sp)
  f_nb2 <- bf(y ~ x + phylo(1 | species, tree = tr), sigma ~ 1)
  ft_n <- drmTMB(f_nb2, family = nbinom2(), data = d_nb2, engine = "tmb")
  fj_n <- drmTMB(f_nb2, family = nbinom2(), data = d_nb2, engine = "julia")

  expect_true(is_converged(ft_n) && is_converged(fj_n))
  expect_lt(max(abs(unlist(stats::coef(ft_n)) - unlist(stats::coef(fj_n)))), 1e-5)
  expect_lt(abs(as.numeric(stats::logLik(ft_n)) - as.numeric(stats::logLik(fj_n))), 1e-6)
  expect_lt(se_rel(ft_n, fj_n), 1e-3)
  expect_lt(abs(unname(ft_n$sdpars$mu[[1L]]) - unname(fj_n$sdpars$mu[[1L]])), 1e-5)
  expect_length(stats::fitted(fj_n), n)
  expect_true(all(is.finite(stats::fitted(fj_n))))
  expect_true(all(is.finite(stats::residuals(fj_n))))
  expect_lt(max(abs(unname(stats::fitted(fj_n)) - unname(stats::predict(fj_n, newdata = d_nb2)))), 1e-10)
  expect_lt(max(abs(unname(stats::residuals(fj_n)) - (d_nb2$y - unname(stats::fitted(fj_n))))), 1e-10)
})
