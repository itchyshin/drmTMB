# predict(newdata=) must refuse unknown spatial() and phylo() grouping
# levels the way unknown fixed-effect factor levels are refused (#1991).
# Omitting the grouping column, and supplying a fitted level, stay
# population-level predictions (structured contribution zero).

local_spatial_sites <- function(seed = 112962, n_site = 8L, n_each = 5L) {
  set.seed(seed)
  sites <- paste0("s", seq_len(n_site))
  theta <- seq(0, pi, length.out = n_site)
  coords <- data.frame(x = cos(theta), y = sin(theta))
  rownames(coords) <- sites
  site <- rep(sites, each = n_each)
  list(
    data = data.frame(
      y = stats::rnorm(length(site)),
      x = stats::rnorm(length(site)),
      site = factor(site, levels = sites)
    ),
    coords = coords,
    sites = sites
  )
}

local_phylo_tree <- function(n_tip = 4L) {
  stopifnot(n_tip >= 2L, log2(n_tip) == floor(log2(n_tip)))
  edges <- matrix(integer(), ncol = 2L)
  edge_lengths <- numeric()
  next_node <- n_tip + 1L
  build <- function(tips) {
    if (length(tips) == 1L) {
      return(tips)
    }
    node <- next_node
    next_node <<- next_node + 1L
    mid <- length(tips) / 2L
    left <- build(tips[seq_len(mid)])
    right <- build(tips[seq.int(mid + 1L, length(tips))])
    edges <<- rbind(edges, c(node, left), c(node, right))
    edge_lengths <<- c(edge_lengths, 1, 1)
    node
  }
  build(seq_len(n_tip))
  structure(
    list(
      edge = edges,
      edge.length = edge_lengths,
      tip.label = paste0("sp_", seq_len(n_tip)),
      Nnode = n_tip - 1L
    ),
    class = "phylo"
  )
}

local_phylo_species <- function(seed = 112963, n_tip = 4L, n_each = 4L) {
  set.seed(seed)
  tree <- local_phylo_tree(n_tip)
  species <- rep(tree$tip.label, each = n_each)
  list(
    data = data.frame(
      y = stats::rnorm(length(species)),
      x = stats::rnorm(length(species)),
      species = factor(species, levels = tree$tip.label)
    ),
    tree = tree
  )
}

test_that("spatial predict refuses the issue's unknown and missing site levels", {
  sim <- local_spatial_sites()
  coords <- sim$coords
  ds <- sim$data
  fit <- drmTMB(
    bf(y ~ x + spatial(1 | site, coords = coords), sigma ~ 1),
    family = gaussian(),
    data = ds,
    control = drm_control(se = FALSE)
  )
  fit_factor <- drmTMB(
    bf(y ~ site + x, sigma ~ 1),
    family = gaussian(),
    data = ds,
    control = drm_control(se = FALSE)
  )

  # factor("sNEW", levels = fitted) is NA. Ordinary factors already refuse it.
  nd_na <- data.frame(x = 0, site = factor("sNEW", levels = levels(ds$site)))
  expect_true(is.na(nd_na$site))
  expect_error(
    predict(fit_factor, newdata = nd_na, dpar = "mu"),
    "missing value"
  )
  expect_error(
    predict(fit, newdata = nd_na, dpar = "mu"),
    "missing value"
  )
  expect_error(
    predict(fit, newdata = nd_na, dpar = "mu"),
    "site"
  )

  nd_char <- data.frame(x = 0, site = "sNEW")
  expect_error(
    predict(fit_factor, newdata = nd_char, dpar = "mu"),
    "unknown factor level"
  )
  expect_error(
    predict(fit, newdata = nd_char, dpar = "mu"),
    "unknown spatial grouping level"
  )
  spatial_unknown <- tryCatch(
    predict(fit, newdata = nd_char, dpar = "mu"),
    error = function(e) conditionMessage(e)
  )
  expect_match(spatial_unknown, "sNEW", fixed = TRUE)
  expect_match(spatial_unknown, "s1", fixed = TRUE)

  expect_error(
    predict(fit, newdata = data.frame(x = 0, site = factor("sNEW")), dpar = "mu"),
    "unknown spatial grouping level"
  )
  expect_error(
    predict(fit, newdata = nd_char, type = "link", dpar = "mu"),
    "unknown spatial grouping level"
  )
  expect_error(
    predict(fit, newdata = nd_char, type = "mean"),
    "unknown spatial grouping level"
  )

  known <- predict(
    fit,
    newdata = data.frame(x = 0, site = factor("s1", levels = levels(ds$site))),
    dpar = "mu"
  )
  omitted <- predict(fit, newdata = data.frame(x = 0), dpar = "mu")
  expect_equal(known, omitted)
  expect_length(known, 1L)
  expect_true(is.finite(known))

  # sigma ~ 1 does not use the spatial grouping column.
  sigma_unknown <- predict(fit, newdata = nd_char, dpar = "sigma")
  sigma_omitted <- predict(fit, newdata = data.frame(x = 0), dpar = "sigma")
  expect_equal(sigma_unknown, sigma_omitted)
  expect_true(is.finite(sigma_unknown))
})

test_that("spatial sigma predict refuses an unknown site and mu does not", {
  sim <- local_spatial_sites(seed = 112964)
  coords <- sim$coords
  ds <- sim$data
  fit <- drmTMB(
    bf(y ~ x, sigma ~ spatial(1 | site, coords = coords)),
    family = gaussian(),
    data = ds,
    control = drm_control(se = FALSE)
  )
  nd <- data.frame(x = 0, site = "sNEW")
  expect_error(
    predict(fit, newdata = nd, dpar = "sigma"),
    "unknown spatial grouping level"
  )
  mu_unknown <- predict(fit, newdata = nd, dpar = "mu")
  mu_omitted <- predict(fit, newdata = data.frame(x = 0), dpar = "mu")
  expect_equal(mu_unknown, mu_omitted)

  known_sigma <- predict(
    fit,
    newdata = data.frame(x = 0, site = "s1"),
    dpar = "sigma"
  )
  omitted_sigma <- predict(fit, newdata = data.frame(x = 0), dpar = "sigma")
  expect_equal(known_sigma, omitted_sigma)
  expect_true(is.finite(known_sigma))
})

test_that("phylo predict refuses unknown species and keeps fitted-level population predictions", {
  sim <- local_phylo_species()
  tree <- sim$tree
  ds <- sim$data
  fit <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
    family = gaussian(),
    data = ds,
    control = drm_control(se = FALSE)
  )

  nd_na <- data.frame(
    x = 0,
    species = factor("sp_99", levels = levels(ds$species))
  )
  expect_true(is.na(nd_na$species))
  expect_error(
    predict(fit, newdata = nd_na, dpar = "mu"),
    "missing value"
  )
  expect_error(
    predict(fit, newdata = nd_na, dpar = "mu"),
    "species"
  )

  nd_new <- data.frame(x = 0, species = factor("sp_99"))
  phylo_unknown <- tryCatch(
    predict(fit, newdata = nd_new, dpar = "mu"),
    error = function(e) conditionMessage(e)
  )
  expect_match(phylo_unknown, "unknown phylogenetic grouping level", fixed = TRUE)
  expect_match(phylo_unknown, "sp_99", fixed = TRUE)
  expect_match(phylo_unknown, "sp_1", fixed = TRUE)

  known <- predict(
    fit,
    newdata = data.frame(x = 0, species = "sp_1"),
    dpar = "mu"
  )
  omitted <- predict(fit, newdata = data.frame(x = 0), dpar = "mu")
  expect_equal(known, omitted)
  expect_true(is.finite(known))

  stored <- predict(fit, dpar = "mu")
  expect_length(stored, nrow(ds))
  expect_true(is.finite(sum(stored)))
})
