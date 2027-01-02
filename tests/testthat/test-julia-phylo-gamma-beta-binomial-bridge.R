# Wave-1 r_bridge_status promotion (experimental -> partial) and converged live
# R-bridge receipts for phylo_gamma_beta_binomial (2027-01-02, Refs #544).

test_that("phylo_gamma_beta_binomial is locked at r_bridge_status=partial and claim_status=covered", {
  registry <- drmTMB:::drm_julia_capability_comparison()
  row <- registry[registry$capability_id == "phylo_gamma_beta_binomial", , drop = FALSE]

  expect_identical(nrow(row), 1L)
  expect_identical(row$r_bridge_status, "partial")
  expect_identical(row$claim_status, "covered")
  expect_true(grepl(
    "PROMOTED r_bridge_status experimental -> partial 2027-01-02",
    row$claim_boundary,
    fixed = TRUE
  ))
  expect_true(grepl("test-julia-phylo-gamma-beta-binomial-bridge.R", row$claim_boundary, fixed = TRUE))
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
  inst_row <- inst_tbl[inst_tbl$capability_id == "phylo_gamma_beta_binomial", , drop = FALSE]
  expect_identical(nrow(inst_row), 1L)
  expect_identical(inst_row$r_bridge_status, "partial")
  expect_identical(inst_row$claim_status, "covered")
})

test_that("phylo_gamma_beta_binomial runs unopted non-interactively and passes Gamma/Beta/Binomial live bridge parity", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not_installed("ape")

  # 1. Wave-1 unopted non-interactive Rscript subprocess check (docs/design/192)
  sub_script <- tempfile(fileext = ".R")
  on.exit(unlink(sub_script), add = TRUE)
  writeLines(c(
    "suppressMessages(library(drmTMB))",
    "set.seed(513L)",
    "tr <- ape::compute.brlen(ape::rcoal(16L), method = 'Grafen', power = 0.7)",
    "tr$tip.label <- paste0('sp_', seq_len(16L))",
    "tr$edge.length <- tr$edge.length / max(diag(ape::vcv.phylo(tr)))",
    "A <- ape::vcv.phylo(tr, corr = TRUE)",
    "u <- drop(t(chol(A)) %*% stats::rnorm(16L)) * 0.75",
    "names(u) <- tr$tip.label",
    "sp <- factor(rep(tr$tip.label, each = 4L), levels = tr$tip.label)",
    "x <- stats::rnorm(64L)",
    "eta <- 0.4 + 0.45 * x + u[as.character(sp)]",
    "d <- data.frame(y = stats::rgamma(64L, shape = 10, rate = 10 / exp(eta)), x = x, species = sp)",
    "fit <- drmTMB(bf(y ~ x + phylo(1 | species, tree = tr), sigma ~ 1), family = stats::Gamma(link = 'log'), data = d, engine = 'julia')",
    "stopifnot(inherits(fit, 'drmTMB_julia'), isTRUE(is_converged(fit)), is.finite(as.numeric(stats::logLik(fit))))",
    "cat('UNOPTED_PHYLO_GBB_OK\\n')"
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
  expect_true(any(grepl("UNOPTED_PHYLO_GBB_OK", out, fixed = TRUE)), info = paste(out, collapse = "\n"))

  make_grafen_unit_tree <- function(n_tip, seed, power = 0.7) {
    set.seed(seed)
    tr <- ape::compute.brlen(ape::rcoal(n_tip), method = "Grafen", power = power)
    tr$tip.label <- paste0("sp_", seq_len(n_tip))
    tr$edge.length <- tr$edge.length / max(diag(ape::vcv.phylo(tr)))
    tr
  }

  # 2. Gamma(link = "log") + phylo(1 | species, tree = tr)
  p <- 24L; m <- 4L; n <- p * m
  tr_g <- make_grafen_unit_tree(p, seed = 513L, power = 0.7)
  A_g <- ape::vcv.phylo(tr_g, corr = TRUE)
  u_g <- drop(t(chol(A_g)) %*% stats::rnorm(p)) * 0.75
  names(u_g) <- tr_g$tip.label
  sp_g <- factor(rep(tr_g$tip.label, each = m), levels = tr_g$tip.label)
  x_g <- stats::rnorm(n)
  eta_g <- 0.4 + 0.45 * x_g + u_g[as.character(sp_g)]
  dat_g <- data.frame(
    y = stats::rgamma(n, shape = 10, rate = 10 / exp(eta_g)),
    x = x_g,
    species = sp_g
  )

  # 3. beta_family() + phylo(1 | species, tree = tr)
  tr_b <- make_grafen_unit_tree(p, seed = 514L, power = 0.7)
  A_b <- ape::vcv.phylo(tr_b, corr = TRUE)
  u_b <- drop(t(chol(A_b)) %*% stats::rnorm(p)) * 0.8
  names(u_b) <- tr_b$tip.label
  sp_b <- factor(rep(tr_b$tip.label, each = m), levels = tr_b$tip.label)
  x_b <- stats::rnorm(n)
  mu_b <- stats::plogis(0.1 + 0.5 * x_b + u_b[as.character(sp_b)])
  phi_b <- 12
  y_b <- stats::rbeta(n, mu_b * phi_b, (1 - mu_b) * phi_b)
  y_b <- pmin(pmax(y_b, 1e-4), 1 - 1e-4)
  dat_b <- data.frame(y = y_b, x = x_b, species = sp_b)

  # 4. stats::binomial(link = "logit") + phylo(1 | species, tree = tr)
  tr_bin <- make_grafen_unit_tree(p, seed = 515L, power = 0.7)
  A_bin <- ape::vcv.phylo(tr_bin, corr = TRUE)
  u_bin <- drop(t(chol(A_bin)) %*% stats::rnorm(p)) * 0.9
  names(u_bin) <- tr_bin$tip.label
  sp_bin <- factor(rep(tr_bin$tip.label, each = m), levels = tr_bin$tip.label)
  x_bin <- stats::rnorm(n)
  eta_bin <- -0.15 + 0.55 * x_bin + u_bin[as.character(sp_bin)]
  dat_bin <- data.frame(
    y_binom = stats::rbinom(n, 1L, stats::plogis(eta_bin)),
    x = x_bin,
    species = sp_bin
  )

  members <- list(
    list(
      name = "gamma",
      data = dat_g,
      y_col = "y",
      ft = drmTMB(bf(y ~ x + phylo(1 | species, tree = tr_g), sigma ~ 1),
                  family = stats::Gamma(link = "log"), data = dat_g, engine = "tmb"),
      fj = drmTMB(bf(y ~ x + phylo(1 | species, tree = tr_g), sigma ~ 1),
                  family = stats::Gamma(link = "log"), data = dat_g, engine = "julia")
    ),
    list(
      name = "beta",
      data = dat_b,
      y_col = "y",
      ft = drmTMB(bf(y ~ x + phylo(1 | species, tree = tr_b), sigma ~ 1),
                  family = beta_family(), data = dat_b, engine = "tmb"),
      fj = drmTMB(bf(y ~ x + phylo(1 | species, tree = tr_b), sigma ~ 1),
                  family = beta_family(), data = dat_b, engine = "julia")
    ),
    list(
      name = "binomial",
      data = dat_bin,
      y_col = "y_binom",
      ft = drmTMB(bf(y_binom ~ x + phylo(1 | species, tree = tr_bin)),
                  family = stats::binomial(link = "logit"), data = dat_bin, engine = "tmb"),
      fj = drmTMB(bf(y_binom ~ x + phylo(1 | species, tree = tr_bin)),
                  family = stats::binomial(link = "logit"), data = dat_bin, engine = "julia")
    )
  )

  for (mem in members) {
    ft <- mem$ft; fj <- mem$fj
    expect_true(is_converged(ft), info = mem$name)
    expect_true(is_converged(fj), info = mem$name)
    expect_lt(max(abs(unlist(fixef(ft)) - unlist(fixef(fj)))), 1e-6, label = paste0(mem$name, " fixef"))
    expect_lt(abs(as.numeric(stats::logLik(ft)) - as.numeric(stats::logLik(fj))), 1e-7, label = paste0(mem$name, " logLik"))

    se_t <- sqrt(diag(as.matrix(stats::vcov(ft))))
    se_j <- sqrt(diag(as.matrix(stats::vcov(fj))))
    expect_lt(max(abs(se_t - se_j) / pmax(abs(se_t), 1e-12)), 1e-4, label = paste0(mem$name, " SE"))
    expect_equal(unname(ft$sdpars$mu[[1L]]), unname(fj$sdpars$mu[[1L]]), tolerance = 1e-4, info = mem$name)

    # Current bridge contract: fitted() / residuals() on non-Gaussian phylo
    # routes return population-level values (matching predict(..., newdata = data)),
    # because ranef() is not populated on this route.
    pop_t <- stats::predict(ft, newdata = mem$data, type = "response")
    pop_j <- stats::predict(fj, newdata = mem$data, type = "response")
    expect_lt(max(abs(pop_t - pop_j)), 1e-5, label = paste0(mem$name, " predict"))
    expect_lt(max(abs(stats::fitted(fj) - pop_t)), 1e-5, label = paste0(mem$name, " fitted(pop)"))
    expect_lt(max(abs(stats::residuals(fj) - (mem$data[[mem$y_col]] - pop_t))), 1e-5, label = paste0(mem$name, " residuals(pop)"))

    ci_prof_t <- stats::confint(ft, parm = "fixef:mu:x", method = "profile")
    ci_prof_j <- stats::confint(fj, parm = "fixef:mu:x", method = "profile")
    sc_p <- max(abs(c(ci_prof_t$lower, ci_prof_t$upper, ci_prof_j$lower, ci_prof_j$upper)), 1e-12)
    expect_lt(max(abs(c(ci_prof_t$lower - ci_prof_j$lower, ci_prof_t$upper - ci_prof_j$upper))) / sc_p, 1e-5, label = paste0(mem$name, " profile"))

    set.seed(20260824L)
    ci_boot_t <- stats::confint(ft, parm = "fixef:mu:x", method = "bootstrap", R = 29L)
    set.seed(20260824L)
    ci_boot_j <- stats::confint(fj, parm = "fixef:mu:x", method = "bootstrap", R = 29L)
    expect_gt(min(ci_boot_t$upper, ci_boot_j$upper), max(ci_boot_t$lower, ci_boot_j$lower), label = paste0(mem$name, " bootstrap"))
  }
})
