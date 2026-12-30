# One-response Gaussian REML through `engine = "julia"` for the models that
# DRModels.jl's general REML engine fits: `relmat()` / `animal()` / `spatial()`
# on the mean, `phylo()` with a `sigma` predictor or an ordinary bar beside it,
# and ordinary random slopes and crossed intercepts. Each is compared with
# `engine = "tmb"` REML on the same data. Receipt:
# docs/dev-log/evidence/julia-r-parity/reml/reml-structured-mean-receipt.md.

reml_structured_fixture <- function(n_id = 16L, n_each = 5L, seed = 11L) {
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
  list(data = data, K = K, coords = coords, tree = tree)
}

reml_structured_forms <- function(fx) {
  K <- fx$K
  A <- fx$K
  coords <- fx$coords
  tree <- fx$tree
  list(
    relmat = drmTMB::bf(y ~ x + relmat(1 | id, K = K), sigma ~ 1),
    relmat_bar = drmTMB::bf(y ~ x + relmat(1 | id, K = K) + (1 | h), sigma ~ 1),
    animal = drmTMB::bf(y ~ x + animal(1 | id, A = A), sigma ~ 1),
    spatial = drmTMB::bf(y ~ x + spatial(1 | id, coords = coords), sigma ~ 1),
    spatial_bar = drmTMB::bf(
      y ~ x + spatial(1 | id, coords = coords) + (1 | h), sigma ~ 1
    ),
    phylo_sigma_x = drmTMB::bf(y ~ x + phylo(1 | id, tree = tree), sigma ~ x),
    phylo_bar = drmTMB::bf(y ~ x + phylo(1 | id, tree = tree) + (1 | h), sigma ~ 1),
    slope = drmTMB::bf(y ~ x + (1 + x | id), sigma ~ 1),
    crossed = drmTMB::bf(y ~ x + (1 | id) + (1 | h), sigma ~ 1)
  )
}

test_that("the structured-mean REML gate admits measured shapes only", {
  skip_if_not_installed("ape")
  fx <- reml_structured_fixture()
  forms <- reml_structured_forms(fx)
  ok <- function(f, family = "gaussian") {
    drmTMB:::drm_julia_structured_mean_reml_supported(f, family)
  }
  for (nm in c("relmat", "relmat_bar", "animal", "spatial", "spatial_bar")) {
    expect_true(ok(forms[[nm]]), info = nm)
  }
  K <- fx$K
  expect_false(ok(forms$relmat, "poisson"))
  expect_false(ok(forms$slope))
  expect_false(ok(drmTMB::bf(y ~ x, sigma ~ relmat(1 | id, K = K))))
  expect_false(ok(drmTMB::bf(y ~ x + relmat(1 | id, K = K), sigma ~ (1 | h))))
  expect_false(ok(drmTMB::bf(y ~ x + relmat(1 + x | id, K = K), sigma ~ 1)))
})

test_that("a marker beside ordinary bars gets one SD label per term", {
  skip_if_not_installed("ape")
  fx <- reml_structured_fixture()
  forms <- reml_structured_forms(fx)
  K <- fx$K
  label <- function(f, family = "gaussian") {
    drmTMB:::drm_julia_gaussian_marker_bar_resd(f, family)
  }
  expect_identical(names(label(forms$relmat_bar)), c("h", "id"))
  expect_identical(unname(label(forms$relmat_bar))[1L], "(1 | h)")
  expect_identical(names(label(forms$phylo_bar)), c("h", "id"))
  more <- drmTMB::bf(
    y ~ x + relmat(1 | id, K = K) + (1 | id) + (0 + x | h), sigma ~ 1
  )
  expect_identical(names(label(more)), c("id_iid", "h:x", "id"))
  expect_null(label(forms$relmat))
  expect_null(label(forms$crossed))
  expect_null(label(forms$relmat_bar, "poisson"))
})

test_that("engine = julia REML matches engine = tmb REML on the wider models", {
  skip_if_not_installed("ape")
  drm_skip_live_julia()
  drm_test_local_julia_home()

  fx <- reml_structured_fixture()
  forms <- reml_structured_forms(fx)
  norm_names <- function(x) gsub("[.:]", "_", x, perl = TRUE)
  for (nm in names(forms)) {
    ft <- drmTMB(forms[[nm]], family = gaussian(), data = fx$data, REML = TRUE)
    fj <- drmTMB(
      forms[[nm]],
      family = gaussian(),
      data = fx$data,
      REML = TRUE,
      engine = "julia"
    )
    expect_identical(fj$estimator, "REML", info = nm)
    expect_identical(
      toupper(as.character(fj$bridge$estim_method)[1L]), "REML",
      info = nm
    )
    # A relabelled ML fit would have no gap here.
    expect_gt(
      abs(as.numeric(fj$logLik) - as.numeric(fj$bridge$ml_loglik)), 1
    )
    expect_equal(
      as.numeric(fj$logLik), as.numeric(logLik(ft)),
      tolerance = 1e-6, info = nm
    )
    ct <- unlist(coef(ft))
    names(ct) <- norm_names(names(ct))
    cj <- fj$coef_vector
    names(cj) <- norm_names(names(cj))
    expect_true(all(names(ct) %in% names(cj)), info = nm)
    expect_lt(max(abs(ct - cj[names(ct)])), 1e-4)
    # The bridge leaves `sdpars` empty for `(1 + x | g)`, for ML too.
    if (nm == "slope") next
    sj <- fj$sdpars$mu
    st <- ft$sdpars$mu
    expect_length(sj, length(st))
    # Terms with a marker carry the same names in both engines.
    if (nm != "crossed") {
      expect_setequal(names(sj), names(st))
      sj <- sj[names(st)]
    }
    expect_lt(max(abs(sort(unname(sj)) / sort(unname(st)) - 1)), 0.01)
  }
})
