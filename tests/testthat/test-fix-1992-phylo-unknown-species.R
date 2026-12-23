test_that("phylo(): a species not in the tree on NA-response rows is named in a warning (#1992)", {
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

  form <- bf(y ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1)
  not_in_tree <- "drmTMB_phylo_species_not_in_tree_warning"
  warned <- NULL
  fit <- withCallingHandlers(
    drmTMB(form, family = gaussian(), data = d),
    drmTMB_phylo_species_not_in_tree_warning = function(w) {
      warned <<- c(warned, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_length(warned, 1L)
  expect_match(warned, "sp_extra", fixed = TRUE)
  expect_equal(fit$nobs, n - 4L)
  # The dropped rows do not change the fit.
  expect_no_warning(
    known <- drmTMB(form, family = gaussian(), data = d[!is.na(d$y), ]),
    class = not_in_tree
  )
  expect_equal(fit$opt$par, known$opt$par)

  # A species in the tree with a missing response gives no warning.
  d_known <- d
  d_known$species[species == "sp_extra"] <- "s1"
  expect_no_warning(
    drmTMB(form, family = gaussian(), data = d_known),
    class = not_in_tree
  )

  # The same species still stops the fit when one of its rows is used.
  d$y[[n]] <- 0
  err <- expect_error(
    suppressWarnings(drmTMB(form, family = gaussian(), data = d)),
    class = "rlang_error"
  )
  expect_match(conditionMessage(err), "Missing tip label", fixed = FALSE)
  expect_match(conditionMessage(err), "sp_extra", fixed = TRUE)
})

test_that("phylo(): the warning covers transformed responses and sigma terms (#1992)", {
  skip_if_not_installed("ape")
  set.seed(199225)
  tree <- ape::read.tree(text = "((s1:0.1,s2:0.1):0.1,(s3:0.1,s4:0.1):0.1);")
  species <- c(rep(tree$tip.label, each = 8L), "sp_extra")
  d <- data.frame(y = exp(stats::rnorm(length(species))), species = species)
  d$y[[nrow(d)]] <- NA_real_
  not_in_tree <- "drmTMB_phylo_species_not_in_tree_warning"

  expect_warning(
    drmTMB(
      bf(log(y) ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1),
      family = gaussian(),
      data = d,
      control = drm_control(se = FALSE)
    ),
    "sp_extra",
    class = not_in_tree
  ) |>
    suppressWarnings()
  expect_warning(
    drmTMB(
      bf(y ~ 1, sigma ~ 1 + phylo(1 | species, tree = tree)),
      family = gaussian(),
      data = d,
      control = drm_control(se = FALSE)
    ),
    "sp_extra",
    class = not_in_tree
  ) |>
    suppressWarnings()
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