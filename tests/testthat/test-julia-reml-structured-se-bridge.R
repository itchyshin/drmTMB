# Post-#2318 SE, in-process bridge, and interval checks for Gaussian
# structured-mean REML models (Refs #544, #2318).
# Receipt: docs/dev-log/evidence/julia-r-parity/reml/reml-structured-mean-se-receipt.md.

reml_structured_se_fixture <- function(n_id = 16L, n_each = 5L, seed = 11L) {
  set.seed(seed)
  id_levels <- paste0("id", seq_len(n_id))
  tree <- ape::rcoal(n_id, tip.label = id_levels)
  K <- ape::vcv(tree, corr = TRUE)[id_levels, id_levels]
  coords <- data.frame(
    x = stats::runif(n_id),
    y = stats::runif(n_id),
    row.names = id_levels
  )
  row <- rep(seq_len(n_id), each = n_each)
  n <- length(row)
  h <- sample(rep_len(seq_len(8L), n))
  x <- stats::rnorm(n)
  u <- as.vector(t(chol(K)) %*% stats::rnorm(n_id)) * 0.7
  slope <- stats::rnorm(n_id, sd = 0.4)
  v <- stats::rnorm(8L, sd = 0.5)
  data <- data.frame(
    y = 0.4 + 0.7 * x + u[row] + slope[row] * x + v[h] +
      stats::rnorm(n, sd = exp(-0.6 + 0.2 * x)),
    x = x,
    id = factor(id_levels[row], levels = id_levels),
    h = factor(paste0("h", h))
  )
  list(data = data, K = K, A = K, coords = coords, tree = tree)
}

reml_structured_se_forms <- function(fx) {
  K <- fx$K
  A <- fx$A
  coords <- fx$coords
  tree <- fx$tree
  list(
    relmat = bf(y ~ x + relmat(1 | id, K = K), sigma ~ 1),
    relmat_bar = bf(y ~ x + relmat(1 | id, K = K) + (1 | h), sigma ~ 1),
    animal = bf(y ~ x + animal(1 | id, A = A), sigma ~ 1),
    spatial = bf(y ~ x + spatial(1 | id, coords = coords), sigma ~ 1),
    spatial_bar = bf(y ~ x + spatial(1 | id, coords = coords) + (1 | h), sigma ~ 1),
    phylo_sigma_x = bf(y ~ x + phylo(1 | id, tree = tree), sigma ~ x),
    phylo_bar = bf(y ~ x + phylo(1 | id, tree = tree) + (1 | h), sigma ~ 1),
    slope = bf(y ~ x + (1 + x | id), sigma ~ 1),
    crossed = bf(y ~ x + (1 | id) + (1 | h), sigma ~ 1)
  )
}

test_that("reml_structured_se fixture covers all 9 #2318 forms", {
  skip_if_not_installed("ape")
  fx <- reml_structured_se_fixture()
  forms <- reml_structured_se_forms(fx)
  expect_identical(length(forms), 9L)
  expect_setequal(
    names(forms),
    c(
      "relmat", "relmat_bar", "animal", "spatial", "spatial_bar",
      "phylo_sigma_x", "phylo_bar", "slope", "crossed"
    )
  )
})

test_that("live: in-process #2318 Gaussian REML models match tmb on fixed-effect SEs", {
  skip_if_not_installed("ape")
  drm_skip_live_julia()
  drm_test_local_julia_home()

  fx <- reml_structured_se_fixture()
  forms <- reml_structured_se_forms(fx)
  norm_names <- function(x) gsub("[.:]", "_", x, perl = TRUE)
  se_of <- function(f) {
    V <- as.matrix(stats::vcov(f))
    se <- sqrt(diag(V))
    names(se) <- norm_names(rownames(V))
    se
  }

  for (nm in names(forms)) {
    ft <- drmTMB(forms[[nm]], family = gaussian(), data = fx$data, REML = TRUE, engine = "tmb")
    fj <- drmTMB(forms[[nm]], family = gaussian(), data = fx$data, REML = TRUE, engine = "julia")
    expect_identical(fj$estimator, "REML", info = nm)
    expect_gt(abs(as.numeric(fj$logLik) - as.numeric(fj$bridge$ml_loglik)), 1, label = nm)
    expect_lt(abs(as.numeric(logLik(ft)) - as.numeric(fj$logLik)), 1e-6, label = nm)

    st <- se_of(ft)
    sj <- se_of(fj)
    shared <- intersect(names(st), names(sj))
    fin <- is.finite(st[shared]) & is.finite(sj[shared]) & st[shared] > 0
    expect_true(sum(fin) >= 3L, info = nm)
    ks <- shared[fin]
    expect_lt(
      max(abs(st[ks] - sj[ks]) / pmax(abs(st[ks]), abs(sj[ks]))),
      1e-4,
      label = paste("max_rel_se:", nm)
    )

    if (nm %in% c("slope", "crossed")) {
      expect_lt(max(abs(stats::fitted(ft) - stats::fitted(fj))), 1e-4, label = paste("fitted:", nm))
      expect_lt(max(abs(stats::residuals(ft) - stats::residuals(fj))), 1e-4, label = paste("resid:", nm))
    }
    if (identical(nm, "phylo_bar")) {
      expect_error(
        stats::confint(fj, parm = "fixef:mu:x", method = "bootstrap", R = 19L),
        "2 random fields"
      )
    }
  }
})
