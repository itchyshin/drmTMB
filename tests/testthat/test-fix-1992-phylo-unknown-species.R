test_that("phylo(): unknown species abort before NA responses are dropped (#1992)", {
  skip_if_not_installed("ape")
  set.seed(199221)
  n <- 32L
  tree <- ape::read.tree(text = "((s1:0.1,s2:0.1):0.1,(s3:0.1,s4:0.1):0.1);")
  species <- c(
    sample(tree$tip.label, n - 4L, TRUE),
    rep("sp_extra", 4L)
  )
  eff <- stats::setNames(
    stats::rnorm(length(tree$tip.label), sd = 0.5),
    tree$tip.label
  )
  y <- stats::rnorm(n) + eff[species]
  y[species == "sp_extra"] <- NA_real_
  d <- data.frame(y = y, species = species)

  err <- expect_error(
    drmTMB(
      bf(y ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1),
      family = gaussian(),
      data = d
    ),
    class = "rlang_error"
  )
  expect_match(conditionMessage(err), "Missing tip label", fixed = FALSE)
  expect_match(conditionMessage(err), "sp_extra", fixed = TRUE)
})

test_that("phylo(): early species check uses tree tip labels, not a mistyped slot (#1992)", {
  skip_if_not_installed("ape")
  set.seed(199222)
  tree <- ape::chronos(ape::rtree(6), lambda = 1)
  species <- rep(tree$tip.label, each = 2)
  y <- stats::rnorm(length(species)) +
    rep(stats::rnorm(length(tree$tip.label), sd = 0.2), each = 2)
  d <- data.frame(y = y, species = species)

  fit <- drmTMB(
    bf(y ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1),
    family = gaussian(),
    data = d
  )

  expect_s3_class(fit, "drmTMB")
})