# Same-target parity test for the three refreshed phylo REML rows in
# docs/dev-log/dashboard/bridge-parity-smoke-status.tsv (Refs #544, #2311).
# Receipt: docs/dev-log/evidence/julia-r-parity/reml/bridge-smoke-reml-q1-receipt.md.

smoke_phylo_reml_fixtures <- function() {
  set.seed(7L)
  n_tip <- 30L
  n_each <- 3L
  tree1 <- ape::rcoal(n_tip)
  tree1$tip.label <- paste0("sp_", seq_len(n_tip))
  A1 <- ape::vcv(tree1, corr = TRUE)
  u1 <- as.vector(t(chol(A1)) %*% stats::rnorm(n_tip)) * 0.6
  tip1 <- rep(seq_len(n_tip), each = n_each)
  x1 <- stats::rnorm(n_tip * n_each)
  d1 <- data.frame(
    y = 0.4 + 0.7 * x1 + u1[tip1] + stats::rnorm(n_tip * n_each, 0, 0.5),
    x = x1,
    species = factor(tree1$tip.label[tip1], levels = tree1$tip.label)
  )

  set.seed(1008L)
  G <- 40L
  reps <- sample(4:14, G, TRUE)
  n <- sum(reps)
  gi <- rep(seq_len(G), reps)
  tree2 <- ape::rcoal(G)
  tree2$tip.label <- paste0("sp", seq_len(G))
  tree2$edge.length <- tree2$edge.length / max(ape::node.depth.edgelength(tree2)[seq_len(G)])
  L <- t(chol(ape::vcv(tree2, corr = TRUE)[tree2$tip.label, tree2$tip.label]))
  a <- as.numeric(L %*% stats::rnorm(G, 0, 0.7))
  b <- 0.5 * a / 0.7 * 0.4 + as.numeric(L %*% stats::rnorm(G, 0, 0.35))
  x2 <- stats::rnorm(n)
  z2 <- stats::rnorm(n)
  d2 <- data.frame(
    y = 0.3 + 0.6 * x2 + a[gi] + stats::rnorm(n, 0, exp(-0.4 + 0.3 * z2 + b[gi])),
    x = x2,
    z = z2,
    g = paste0("sp", gi)
  )
  list(d1 = d1, tree1 = tree1, d2 = d2, tree2 = tree2)
}

test_that("bridge-parity-smoke-status.tsv records updated phylo REML rows at experimental", {
  smoke_path <- testthat::test_path("..", "..", "docs", "dev-log", "dashboard", "bridge-parity-smoke-status.tsv")
  skip_if_not(file.exists(smoke_path), "docs/dev-log/dashboard not in build tarball")
  tbl <- utils::read.delim(smoke_path, sep = "\t", stringsAsFactors = FALSE, check.names = FALSE)
  ids <- c(
    "ayumi_bridge_gaussian_phylo_mean_reml",
    "ayumi_bridge_gaussian_sigma_phylo_reml",
    "ayumi_bridge_gaussian_mu_sigma_phylo_reml"
  )
  sub <- tbl[tbl$smoke_id %in% ids, , drop = FALSE]
  expect_identical(nrow(sub), 3L)
  expect_true(all(sub$r_via_julia_status == "covered"))
  expect_true(all(sub$parity_status == "covered"))
  expect_true(all(sub$bridge_status == "experimental"))
})

test_that("live: phylo mean/sigma/mu+sigma REML parity matches engine = tmb", {
  skip_if_not_installed("ape")
  drm_skip_live_julia()
  drm_test_local_julia_home()

  fx <- smoke_phylo_reml_fixtures()
  tree1 <- fx$tree1
  tree2 <- fx$tree2
  norm_names <- function(x) gsub("[.:]", "_", x, perl = TRUE)
  se_of <- function(f) {
    V <- as.matrix(stats::vcov(f))
    se <- sqrt(diag(V))
    names(se) <- norm_names(rownames(V))
    se
  }
  cells <- list(
    list(
      id = "phylo_mean_reml",
      fml = bf(y ~ x + phylo(1 | species, tree = tree1), sigma ~ 1),
      dat = fx$d1
    ),
    list(
      id = "sigma_phylo_reml",
      fml = bf(y ~ x, sigma ~ z + phylo(1 | g, tree = tree2)),
      dat = fx$d2
    ),
    list(
      id = "mu_sigma_phylo_reml",
      fml = bf(y ~ x + phylo(1 | g, tree = tree2), sigma ~ z + phylo(1 | g, tree = tree2)),
      dat = fx$d2
    )
  )
  for (cell in cells) {
    ft <- drmTMB(cell$fml, family = gaussian(), data = cell$dat, REML = TRUE, engine = "tmb")
    fj <- drmTMB(cell$fml, family = gaussian(), data = cell$dat, REML = TRUE, engine = "julia")
    expect_identical(fj$estimator, "REML", info = cell$id)
    expect_identical(as.integer(attr(logLik(fj), "df")), as.integer(attr(logLik(ft), "df")), info = cell$id)
    expect_lt(abs(as.numeric(logLik(ft)) - as.numeric(logLik(fj))), 1e-6, label = cell$id)
    ct <- unlist(coef(ft)); names(ct) <- norm_names(names(ct))
    cj <- fj$coef_vector; names(cj) <- norm_names(names(cj))
    shared_c <- intersect(names(ct), names(cj))
    expect_true(length(shared_c) >= 3L, info = cell$id)
    expect_lt(max(abs(ct[shared_c] - cj[shared_c])), 1e-4, label = cell$id)
    st <- se_of(ft); sj <- se_of(fj)
    shared_s <- intersect(names(st), names(sj))
    fin <- is.finite(st[shared_s]) & is.finite(sj[shared_s]) & st[shared_s] > 0
    expect_true(any(fin), info = cell$id)
    ks <- shared_s[fin]
    expect_lt(max(abs(st[ks] - sj[ks]) / pmax(abs(st[ks]), abs(sj[ks]))), 1e-4, label = cell$id)
    if (identical(cell$id, "mu_sigma_phylo_reml")) {
      expect_error(
        stats::confint(fj, parm = "fixef:mu:x", method = "bootstrap", R = 19L),
        "bootstrap"
      )
    }
  }
})
