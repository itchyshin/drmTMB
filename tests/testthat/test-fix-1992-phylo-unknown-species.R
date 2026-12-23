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

test_that("phylo(): an unknown species only on a dropped incomplete row does not abort (#1992)", {
  skip_if_not_installed("ape")
  set.seed(199223)
  tree <- ape::read.tree(text = "((s1:0.1,s2:0.1):0.1,(s3:0.1,s4:0.1):0.1);")
  species <- c(rep(tree$tip.label, each = 4L), "sp_extra")
  n <- length(species)
  x <- stats::rnorm(n)
  x[[n]] <- NA_real_
  d <- data.frame(y = stats::rnorm(n), x = x, species = species)

  fit <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
    family = gaussian(),
    data = d
  )

  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, n - 1L)
})

test_that("phylo(): an unknown species removed by subset() does not abort (#1992)", {
  skip_if_not_installed("ape")
  set.seed(199224)
  tree <- ape::read.tree(text = "((s1:0.1,s2:0.1):0.1,(s3:0.1,s4:0.1):0.1);")
  species <- c(rep(tree$tip.label, each = 4L), "sp_extra")
  d <- data.frame(
    y = stats::rnorm(length(species)),
    species = factor(species, levels = c(tree$tip.label, "sp_extra"))
  )
  kept <- subset(d, species != "sp_extra")
  expect_true("sp_extra" %in% levels(kept$species))

  fit <- drmTMB(
    bf(y ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1),
    family = gaussian(),
    data = kept
  )

  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, nrow(kept))
})