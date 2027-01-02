test_that("ranef() preserves location and scale block labels on bivariate phylogenetic fits", {
  skip_if_not_installed("ape")
  set.seed(3917)
  tree <- ape::rcoal(12)
  taxon <- factor(rep(tree$tip.label, each = 8), levels = tree$tip.label)
  i <- as.integer(taxon)
  x <- rep(seq(-1, 1, length.out = 8), length(tree$tip.label))
  L <- chol(ape::vcv.phylo(tree, corr = TRUE))
  group <- t(L) %*% matrix(stats::rnorm(48), length(tree$tip.label), 4)
  d <- data.frame(
    taxon,
    x,
    height = x + group[i, 1] + exp(0.35 * group[i, 3]) * stats::rnorm(length(i)),
    mass = -x + group[i, 2] + exp(0.35 * group[i, 4]) * stats::rnorm(length(i))
  )
  fit <- drmTMB(
    bf(
      mu1 = height ~ x + phylo(1 | location | taxon, tree = tree),
      mu2 = mass ~ x + phylo(1 | location | taxon, tree = tree),
      sigma1 = ~1 + phylo(1 | scale | taxon, tree = tree),
      sigma2 = ~1 + phylo(1 | scale | taxon, tree = tree)
    ),
    data = d,
    family = biv_gaussian(),
    control = list(eval.max = 400, iter.max = 400)
  )

  term_names <- names(ranef(fit, "phylo_mu")$terms)
  expect_length(term_names, 4L)
  expect_setequal(
    term_names,
    c(
      "mu1:phylo(1 | location | taxon)",
      "mu2:phylo(1 | location | taxon)",
      "sigma1:phylo(1 | scale | taxon)",
      "sigma2:phylo(1 | scale | taxon)"
    )
  )
  expect_true(all(grepl("location", term_names[1:2], fixed = TRUE)))
  expect_true(all(grepl("scale", term_names[3:4], fixed = TRUE)))
  expect_false(any(grepl("location", term_names[3:4], fixed = TRUE)))
})

test_that("ranef() keeps univariate phylogenetic term labels unchanged", {
  skip_if_not_installed("ape")
  set.seed(20261227)
  tree <- ape::rcoal(8)
  species <- rep(tree$tip.label, each = 5)
  d <- data.frame(
    y = stats::rnorm(length(species)),
    species = factor(species, levels = tree$tip.label)
  )
  fit <- drmTMB(
    bf(y ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1),
    data = d,
    family = gaussian(),
    control = list(eval.max = 200, iter.max = 200)
  )
  expect_named(
    ranef(fit, "phylo_mu")$terms,
    "phylo(1 | species)"
  )
})