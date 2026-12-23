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
    "unknown level for spatial grouping column"
  )
  spatial_unknown <- tryCatch(
    predict(fit, newdata = nd_char, dpar = "mu"),
    error = function(e) conditionMessage(e)
  )
  expect_match(spatial_unknown, "sNEW", fixed = TRUE)
  expect_match(spatial_unknown, "s1", fixed = TRUE)

  expect_error(
    predict(fit, newdata = data.frame(x = 0, site = factor("sNEW")), dpar = "mu"),
    "unknown level for spatial grouping column"
  )
  expect_error(
    predict(fit, newdata = nd_char, type = "link", dpar = "mu"),
    "unknown level for spatial grouping column"
  )
  expect_error(
    predict(fit, newdata = nd_char, type = "mean"),
    "unknown level for spatial grouping column"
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
    "unknown level for spatial grouping column"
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
  expect_match(phylo_unknown, "unknown level for phylogenetic grouping column", fixed = TRUE)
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

test_that("a tree tip without data is refused", {
  sim <- local_phylo_species()
  tree <- sim$tree
  ds <- subset(sim$data, species != "sp_4")
  fit <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
    family = gaussian(),
    data = ds,
    control = drm_control(se = FALSE)
  )
  expect_error(
    predict(fit, newdata = data.frame(x = 0, species = "sp_4"), dpar = "mu"),
    class = "drmTMB_newdata_group_level"
  )
})

test_that("animal() and relmat() refuse levels outside the matrix", {
  set.seed(112965)
  ids <- paste0("a", 1:9)
  A <- 0.8 * diag(9L) + 0.2
  dimnames(A) <- list(ids, ids)
  # `a9` is in the matrix but has no data.
  ds <- data.frame(id = rep(ids[1:8], each = 5L), x = stats::rnorm(40L))
  ds$y <- stats::rnorm(40L) + rep(stats::rnorm(8L), each = 5L)
  formulas <- list(
    animal = bf(y ~ x + animal(1 | id, A = A), sigma ~ 1),
    relmat = bf(y ~ x + relmat(1 | id, K = A), sigma ~ 1)
  )
  for (type in names(formulas)) {
    fit <- drmTMB(
      formulas[[type]],
      family = gaussian(),
      data = ds,
      control = drm_control(se = FALSE)
    )
    expect_error(
      predict(fit, newdata = data.frame(x = 0, id = "NEW"), dpar = "mu"),
      paste("unknown level for", type, "grouping column")
    )
    expect_error(
      predict(fit, newdata = data.frame(x = 0, id = NA), dpar = "mu"),
      class = "drmTMB_newdata_group_level"
    )
    population <- predict(fit, newdata = data.frame(x = 0), dpar = "mu")
    for (known in c("a1", "a9")) {
      expect_equal(
        predict(fit, newdata = data.frame(x = 0, id = known), dpar = "mu"),
        population
      )
    }
  }
})

test_that("phylo_interaction() refuses an unknown level of either partner", {
  set.seed(112966)
  tree1 <- local_phylo_tree(4L)
  tree2 <- tree1
  tree2$tip.label <- paste0("p_", 1:4)
  ds <- expand.grid(
    host = tree1$tip.label,
    parasite = tree2$tip.label,
    rep = 1:3,
    stringsAsFactors = FALSE
  )
  ds$x <- stats::rnorm(nrow(ds))
  ds$y <- stats::rnorm(nrow(ds))
  fit <- suppressWarnings(drmTMB(
    bf(
      y ~ x + phylo_interaction(1 | host:parasite, tree1 = tree1, tree2 = tree2),
      sigma ~ 1
    ),
    family = gaussian(),
    data = ds,
    control = drm_control(se = FALSE)
  ))
  nd <- data.frame(x = 0, host = "sp_1", parasite = "p_1")
  expect_no_error(predict(fit, newdata = nd, dpar = "mu"))
  for (partner in c("host", "parasite")) {
    bad <- nd
    bad[[partner]] <- "NEW"
    expect_error(
      predict(fit, newdata = bad, dpar = "mu"),
      class = "drmTMB_newdata_group_level"
    )
  }
})
