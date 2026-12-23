# q = 2 mean axes with independent residuals. The fixture comes from
# tools/drmjl-parity/make-reference-jo-coevo.jl at DRModels.jl 45c69da2d.
coevo_q2_fixture <- function() {
  path <- function(file) testthat::test_path("fixtures", "drmjl-parity", file)
  ref <- utils::read.csv(path("reference-jo-coevo-q2.csv"))
  list(
    tree = ape::read.tree(path("tree-jo-coevo-q2.nwk")),
    data = utils::read.csv(path("data-jo-coevo-q2.csv")),
    reference = stats::setNames(ref$value, ref$quantity)
  )
}

expect_coevo_q2_scorecard <- function(actual, reference, quantities) {
  # Pin the compared set: c() silently drops a NULL entry (for example a
  # missing summary column), which would otherwise shrink names(actual) and
  # skip that quantity without a failure.
  expect_named(actual, quantities)
  expect_true(all(quantities %in% names(reference)))
  expect_identical(anyDuplicated(names(reference)), 0L)
  expected <- reference[names(actual)]
  expect_true(all(is.finite(actual)))
  expect_true(all(is.finite(expected)))
  # Exact scorecard rule at 45c69da2d, including the near-zero absolute floor.
  magnitude <- pmax(abs(actual), abs(expected))
  atol <- ifelse(names(actual) != "loglik" & magnitude < 0.05, 1e-4, 1e-6)
  for (key in names(actual)) {
    expect_lte(abs(actual[[key]] - expected[[key]]),
               atol[[key]] + 1e-4 * magnitude[[key]],
               label = key)
  }
}

test_that("q = 2 point estimates and ML logLik match fit_coevolution", {
  fixture <- coevo_q2_fixture()
  tree <- fixture$tree
  formula <- bf(
    mu1 = y1 ~ x + phylo(1 | p | species, tree = tree),
    mu2 = y2 ~ x + phylo(1 | p | species, tree = tree),
    sigma1 = ~1, sigma2 = ~1, rho12 = ~1
  )
  spec <- drmTMB:::drm_build_biv_gaussian_spec(formula, fixture$data)
  # Julia's diagonal residual covariance fixes rho12 at zero. Use the
  # existing internal TMB map because the public formula estimates rho12.
  spec$start$beta_rho12[] <- 0
  spec$map$beta_rho12 <- factor(NA)
  fit <- drmTMB:::drm_fit_spec(spec, formula, biv_gaussian(), drm_control())

  # The reduced objective converges. The public vcov includes an NA for the
  # mapped-out coefficient.
  status <- convergence_info(fit)
  expect_identical(status$optimizer_code, 0L)
  expect_true(status$pd_hessian)
  expect_lte(status$max_gradient, 1e-3)
  fixed_variances <- diag(vcov(fit))
  expect_named(fixed_variances[is.na(fixed_variances)], "rho12:(Intercept)")
  expect_identical(fit$REML, FALSE)
  expect_gt(length(rho12(fit)), 0L)
  expect_true(all(is.finite(rho12(fit))))
  expect_true(all(rho12(fit) == 0))
  pair <- subset(summary(fit)$covariance, level == "phylogenetic")
  expect_identical(pair$from_dpar, "mu1")
  expect_identical(pair$to_dpar, "mu2")
  expect_lt(abs(pair$correlation), 1)
  coefficients <- coef(fit)
  actual <- c(
    mu1_intercept = coefficients$mu1[["(Intercept)"]],
    mu1_x = coefficients$mu1[["x"]],
    mu2_intercept = coefficients$mu2[["(Intercept)"]],
    mu2_x = coefficients$mu2[["x"]],
    sigma1 = exp(coefficients$sigma1[["(Intercept)"]]),
    sigma2 = exp(coefficients$sigma2[["(Intercept)"]]),
    phylo_var1 = pair$from_variance,
    phylo_var2 = pair$to_variance,
    phylo_cov = pair$covariance,
    phylo_cor = pair$correlation,
    loglik = as.numeric(logLik(fit))
  )
  expect_coevo_q2_scorecard(
    actual, fixture$reference,
    c("mu1_intercept", "mu1_x", "mu2_intercept", "mu2_x", "sigma1", "sigma2",
      "phylo_var1", "phylo_var2", "phylo_cov", "phylo_cor", "loglik")
  )
})

test_that("covariance construction check: q = 2 tree and residual covariance", {
  fixture <- coevo_q2_fixture()
  species <- fixture$data$species
  phylo <- drmTMB:::drm_phylo_augmented_precision(fixture$tree)
  tree_cor <- solve(as.matrix(phylo$precision))
  node <- phylo$tip_node_index[species]
  # Simulator inputs in the Julia generator, converted from raw branch length
  # to R's unit tip variance scale. This compares covariances without draws.
  among_axes <- phylo$height * matrix(c(0.45, 0.13, 0.13, 0.28), 2L)
  residual_var <- c(0.5, 0.65)^2
  response_cov <- function(i, a, j, b) {
    tree_cor[node[i], node[j]] * among_axes[a, b] +
      if (i == j && a == b) residual_var[a] else 0
  }
  actual <- c(
    sim_var1 = response_cov(1, 1, 1, 1),
    sim_var2 = response_cov(1, 2, 1, 2),
    sim_same_row = response_cov(1, 1, 1, 2),
    sim_same_tip = response_cov(1, 1, 2, 1),
    sim_sister_tips = response_cov(1, 1, 5, 2),
    sim_root_split = response_cov(1, 1, 65, 2)
  )
  expect_coevo_q2_scorecard(
    actual, fixture$reference,
    c("sim_var1", "sim_var2", "sim_same_row", "sim_same_tip", "sim_sister_tips",
      "sim_root_split")
  )
})
