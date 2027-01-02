# Wave-1 r_bridge_status promotion (experimental -> partial) and converged live
# R-bridge receipts for location_scale_scale (2027-01-02, Refs #544).

test_that("location_scale_scale is locked at r_bridge_status=partial and claim_status=covered", {
  registry <- drmTMB:::drm_julia_capability_comparison()
  row <- registry[registry$capability_id == "location_scale_scale", , drop = FALSE]

  expect_identical(nrow(row), 1L)
  expect_identical(row$r_bridge_status, "partial")
  expect_identical(row$claim_status, "covered")
  expect_true(grepl(
    "PROMOTED r_bridge_status experimental -> partial 2027-01-02",
    row$claim_boundary,
    fixed = TRUE
  ))
  expect_true(grepl("test-julia-location-scale-scale-bridge.R", row$claim_boundary, fixed = TRUE))
  expect_true(grepl("PARITY_PASS", row$claim_boundary, fixed = TRUE))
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
  inst_row <- inst_tbl[inst_tbl$capability_id == "location_scale_scale", , drop = FALSE]
  expect_identical(nrow(inst_row), 1L)
  expect_identical(inst_row$r_bridge_status, "partial")
  expect_identical(inst_row$claim_status, "covered")
})

test_that("location_scale_scale runs unopted non-interactively and passes group and phylo LSS live bridge parity", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("ape")

  # 1. Wave-1 unopted non-interactive Rscript subprocess check (docs/design/192)
  sub_script <- tempfile(fileext = ".R")
  on.exit(unlink(sub_script), add = TRUE)
  writeLines(c(
    "suppressMessages(library(drmTMB))",
    "set.seed(701L)",
    "G <- 24L; m <- 10L",
    "g <- factor(rep(paste0('g_', seq_len(G)), each = m))",
    "n <- length(g); x <- stats::rnorm(n)",
    "xg_grp <- stats::rnorm(G); names(xg_grp) <- levels(g)",
    "xg <- unname(xg_grp[as.character(g)])",
    "u_raw <- stats::rnorm(G); names(u_raw) <- levels(g)",
    "y <- 0.3 + 0.6 * x + exp(-0.4 + 0.35 * xg) * u_raw[as.character(g)] + exp(-0.5 + 0.2 * x) * stats::rnorm(n)",
    "d <- data.frame(y = y, x = x, xg = xg, g = g)",
    "fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x, sd(g) ~ xg), family = stats::gaussian(), data = d, engine = 'julia')",
    "stopifnot(inherits(fit, 'drmTMB_julia'), isTRUE(is_converged(fit)), is.finite(as.numeric(stats::logLik(fit))))",
    "cat('UNOPTED_LSS_OK\\n')"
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
  expect_true(any(grepl("UNOPTED_LSS_OK", out, fixed = TRUE)), info = paste(out, collapse = "\n"))

  canon_lss_name <- function(nm) {
    nm <- gsub(":", "_", nm, fixed = TRUE)
    sub("^(sd(?:_phylo)?)\\([^)]+\\)_", "\\1_", nm)
  }
  flatten_coefs <- function(fit) {
    cf <- stats::coef(fit)
    vals <- numeric(); nms <- character()
    for (blk in names(cf)) {
      v <- cf[[blk]]
      for (tn in names(v)) {
        vals <- c(vals, unname(v[[tn]]))
        nms <- c(nms, canon_lss_name(paste0(blk, "_", tn)))
      }
    }
    stats::setNames(vals, nms)
  }
  flatten_se <- function(fit) {
    V <- as.matrix(stats::vcov(fit))
    s <- sqrt(diag(V))
    nms <- rownames(V)
    if (is.null(nms)) nms <- names(s)
    stats::setNames(as.numeric(s), vapply(nms, canon_lss_name, character(1L)))
  }

  # 2. Ordinary group LSS: bf(y ~ x + (1 | g), sigma ~ x, sd(g) ~ xg)
  set.seed(701L)
  G <- 24L; m <- 10L
  g <- factor(rep(paste0("g_", seq_len(G)), each = m))
  n <- length(g); x <- stats::rnorm(n)
  xg_grp <- stats::rnorm(G); names(xg_grp) <- levels(g)
  xg <- unname(xg_grp[as.character(g)])
  u_raw <- stats::rnorm(G); names(u_raw) <- levels(g)
  y <- 0.3 + 0.6 * x + exp(-0.4 + 0.35 * xg) * u_raw[as.character(g)] +
    exp(-0.5 + 0.2 * x) * stats::rnorm(n)
  d_grp <- data.frame(y = y, x = x, xg = xg, g = g)
  f_grp <- bf(y ~ x + (1 | g), sigma ~ x, sd(g) ~ xg)

  ft_g <- drmTMB(f_grp, family = stats::gaussian(), data = d_grp, engine = "tmb")
  fj_g <- drmTMB(f_grp, family = stats::gaussian(), data = d_grp, engine = "julia")
  expect_true(is_converged(ft_g))
  expect_true(is_converged(fj_g))
  expect_lt(abs(as.numeric(stats::logLik(ft_g)) - as.numeric(stats::logLik(fj_g))), 1e-6)

  ct_g <- flatten_coefs(ft_g); cj_g <- flatten_coefs(fj_g)
  expect_identical(sort(names(ct_g)), sort(names(cj_g)))
  expect_lt(max(abs(ct_g[names(ct_g)] - cj_g[names(ct_g)])), 1e-6)

  st_g <- flatten_se(ft_g); sj_g <- flatten_se(fj_g)
  expect_lt(max(abs(st_g[names(st_g)] - sj_g[names(st_g)]) / pmax(abs(st_g[names(st_g)]), 1e-12)), 1e-4)

  # Ordinary group LSS matches conditional fitted/residuals and population predict
  expect_lt(max(abs(stats::fitted(ft_g) - stats::fitted(fj_g))), 1e-6)
  expect_lt(max(abs(stats::residuals(ft_g) - stats::residuals(fj_g))), 1e-6)
  expect_lt(
    max(abs(stats::predict(ft_g, newdata = d_grp, type = "response") -
            stats::predict(fj_g, newdata = d_grp, type = "response"))),
    1e-6
  )
  expect_lt(
    max(abs(stats::predict(ft_g, newdata = d_grp, dpar = "sigma", type = "response") -
            stats::predict(fj_g, newdata = d_grp, dpar = "sigma", type = "response"))),
    1e-6
  )

  pg_t <- stats::confint(ft_g, parm = "fixef:mu:x", method = "profile")
  pg_j <- stats::confint(fj_g, parm = "fixef:mu:x", method = "profile")
  expect_lt(max(abs(c(pg_t$lower - pg_j$lower, pg_t$upper - pg_j$upper))), 1e-4)

  bg_t <- stats::confint(ft_g, parm = "fixef:mu:x", method = "bootstrap", R = 29L, seed = 20260824L)
  bg_j <- stats::confint(fj_g, parm = "fixef:mu:x", method = "bootstrap", R = 29L, seed = 20260824L)
  expect_true(min(bg_t$upper, bg_j$upper) > max(bg_t$lower, bg_j$lower))

  # 3. Phylogenetic LSS: bf(y ~ x + phylo(1 | sp, tree = tr), sigma ~ x, sd(sp, level = "phylogenetic") ~ x_sp)
  set.seed(702L)
  p <- 24L; m2 <- 4L
  tr <- ape::compute.brlen(ape::rcoal(p), method = "Grafen", power = 0.7)
  tr$tip.label <- paste0("sp_", seq_len(p))
  tr$edge.length <- tr$edge.length / max(diag(ape::vcv.phylo(tr)))
  C <- ape::vcv.phylo(tr, corr = TRUE)
  u0 <- drop(t(chol(C)) %*% stats::rnorm(p)); names(u0) <- tr$tip.label
  sp <- factor(rep(tr$tip.label, each = m2), levels = tr$tip.label)
  n2 <- length(sp); x2 <- stats::rnorm(n2)
  xsp_tip <- stats::rnorm(p); names(xsp_tip) <- tr$tip.label
  x_sp <- unname(xsp_tip[as.character(sp)])
  y2 <- 0.2 + 0.5 * x2 + exp(-0.4 + 0.3 * x_sp) * u0[as.character(sp)] +
    exp(-0.6 + 0.2 * x2) * stats::rnorm(n2)
  d_phy <- data.frame(y = y2, x = x2, x_sp = x_sp, sp = sp)
  f_phy <- bf(y ~ x + phylo(1 | sp, tree = tr), sigma ~ x, sd(sp, level = "phylogenetic") ~ x_sp)

  ft_p <- drmTMB(f_phy, family = stats::gaussian(), data = d_phy, engine = "tmb")
  fj_p <- drmTMB(f_phy, family = stats::gaussian(), data = d_phy, engine = "julia")
  expect_true(is_converged(ft_p))
  expect_true(is_converged(fj_p))
  expect_lt(abs(as.numeric(stats::logLik(ft_p)) - as.numeric(stats::logLik(fj_p))), 1e-6)

  ct_p <- flatten_coefs(ft_p); cj_p <- flatten_coefs(fj_p)
  expect_identical(sort(names(ct_p)), sort(names(cj_p)))
  expect_lt(max(abs(ct_p[names(ct_p)] - cj_p[names(ct_p)])), 1e-6)

  st_p <- flatten_se(ft_p); sj_p <- flatten_se(fj_p)
  expect_lt(max(abs(st_p[names(st_p)] - sj_p[names(st_p)]) / pmax(abs(st_p[names(st_p)]), 1e-12)), 1e-4)

  # Population-level predict agrees; document honest fitted() boundary on phylo LSS
  pop_p <- stats::predict(ft_p, newdata = d_phy, type = "response")
  expect_lt(max(abs(pop_p - stats::predict(fj_p, newdata = d_phy, type = "response"))), 1e-6)
  expect_lt(max(abs(pop_p - stats::fitted(fj_p))), 1e-6)
  expect_lt(
    max(abs(stats::predict(ft_p, newdata = d_phy, dpar = "sigma", type = "response") -
            stats::predict(fj_p, newdata = d_phy, dpar = "sigma", type = "response"))),
    1e-6
  )

  pp_t <- stats::confint(ft_p, parm = "fixef:mu:x", method = "profile")
  pp_j <- stats::confint(fj_p, parm = "fixef:mu:x", method = "profile")
  expect_lt(max(abs(c(pp_t$lower - pp_j$lower, pp_t$upper - pp_j$upper))), 1e-4)

  bp_t <- stats::confint(ft_p, parm = "fixef:mu:x", method = "bootstrap", R = 29L, seed = 20260824L)
  bp_j <- stats::confint(fj_p, parm = "fixef:mu:x", method = "bootstrap", R = 29L, seed = 20260824L)
  expect_true(min(bp_t$upper, bp_j$upper) > max(bp_t$lower, bp_j$lower))
})
