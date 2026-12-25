testthat::test_that("scientific ID canonicalization rejects distinct colliding labels", {
  ids <- c("1e3", "1000")
  testthat::expect_error(
    drmTMB:::drm_id_labels(ids),
    "Distinct ID labels"
  )
  testthat::expect_error(
    drmTMB:::drm_id_labels(factor(c(ids, ids))),
    "Distinct ID labels"
  )
  testthat::expect_error(
    drmTMB:::drm_id_labels(c("1e3", "1.0E+03")),
    "Distinct ID labels"
  )
  testthat::expect_identical(
    drmTMB:::drm_id_labels(c("1e3", "1e3", "other", NA_character_)),
    c("1000", "1000", "other", NA_character_)
  )
  testthat::expect_identical(
    drmTMB:::drm_id_labels(c(1000, 1000)),
    c("1000", "1000")
  )
})

testthat::test_that("relatedness matrices cannot silently merge ambiguous individuals", {
  ids <- c("1e3", "1000")
  mat <- diag(2)
  dimnames(mat) <- list(ids, ids)
  for (type in c("precision", "covariance")) {
    testthat::expect_error(
      drmTMB:::drm_known_relatedness_precision(mat, "1e3", matrix_type = type),
      "Distinct ID labels"
    )
  }
  labels <- c("1000", "other")
  dimnames(mat) <- list(labels, labels)
  testthat::expect_error(
    drmTMB:::drm_known_relatedness_precision(mat, ids),
    "Distinct ID labels"
  )
  result <- drmTMB:::drm_known_relatedness_precision(
    mat, c("1e3", "other", "1e3"), matrix_type = "covariance"
  )
  testthat::expect_identical(result$species_levels, labels)
  testthat::expect_identical(result$observation_species_index, c(1L, 2L, 1L))
})

testthat::test_that("pedigree IDs reject collisions but allow unambiguous parent aliases", {
  ped <- data.frame(
    id = c("1e3", "1000", "child"),
    dam = c(NA, NA, "1e3"),
    sire = c(NA, NA, "1000")
  )
  testthat::expect_error(
    drmTMB:::drm_standardize_pedigree(ped),
    "Distinct ID labels"
  )
  ped$id <- c("1000", "other", "child")
  ped$sire <- c(NA, NA, "other")
  result <- drmTMB:::drm_standardize_pedigree(ped)
  testthat::expect_identical(result$dam[[3L]], "1000")
  testthat::expect_identical(result$sire[[3L]], "other")
})

testthat::test_that("unobserved zero-length edges are removed before precision construction", {
  tree <- structure(list(
    edge = matrix(c(5L, 6L, 6L, 1L, 6L, 2L, 5L, 3L, 5L, 4L),
                  ncol = 2L, byrow = TRUE),
    edge.length = c(1, 1, 1, 2, 0),
    tip.label = c("a", "b", "c", "unused"),
    Nnode = 2L
  ), class = "phylo")
  species <- c("c", "a", "b", "a")
  for (correlation in c(TRUE, FALSE)) {
    result <- suppressMessages(drmTMB:::drm_phylo_augmented_precision(
      tree, species, correlation = correlation
    ))
    covariance <- suppressMessages(drmTMB:::drm_phylo_tip_covariance(
      tree, species, correlation = correlation
    ))
    testthat::expect_identical(result$tip_label, c("a", "b", "c"))
    testthat::expect_identical(result$species_levels, unique(species))
    testthat::expect_identical(result$observation_species_index, c(1L, 2L, 3L, 2L))
    testthat::expect_equal(nrow(result$precision), 4L)
    full <- solve(as.matrix(result$precision))
    idx <- result$species_node_index
    testthat::expect_equal(
      unname(full[idx, idx, drop = FALSE]), unname(covariance)
    )
    testthat::expect_equal(
      result$log_det_precision,
      as.numeric(determinant(as.matrix(result$precision), logarithm = TRUE)$modulus)
    )
  }
})

testthat::test_that("pruning retains shared ancestral depth and supports a single observed tip", {
  tree <- structure(list(
    edge = matrix(c(4L, 5L, 5L, 1L, 5L, 2L, 4L, 3L),
                  ncol = 2L, byrow = TRUE),
    edge.length = c(1, 1, 1, 0),
    tip.label = c("a", "b", "unused"),
    Nnode = 2L
  ), class = "phylo")
  result <- suppressMessages(drmTMB:::drm_phylo_augmented_precision(tree, c("b", "a")))
  idx <- result$species_node_index
  marginal <- solve(as.matrix(result$precision))[idx, idx, drop = FALSE]
  testthat::expect_equal(unname(marginal), matrix(c(1, 0.5, 0.5, 1), 2L))
  one <- suppressMessages(drmTMB:::drm_phylo_augmented_precision(
    tree, c("a", "a"), correlation = FALSE
  ))
  testthat::expect_identical(one$tip_label, "a")
  testthat::expect_identical(one$observation_species_index, c(1L, 1L))
  testthat::expect_equal(
    unname(solve(as.matrix(one$precision))[one$species_node_index, one$species_node_index]),
    2
  )
})

testthat::test_that("pruning removes unused internal subtrees and renumbers retained nodes", {
  tree <- structure(list(
    edge = matrix(c(6L, 7L, 7L, 1L, 7L, 3L, 6L, 8L, 8L, 2L, 8L, 4L, 6L, 5L),
                  ncol = 2L, byrow = TRUE),
    edge.length = c(0, 0, 0, 1, 1, 1, 2),
    tip.label = c("unused1", "a", "unused2", "b", "c"),
    Nnode = 3L
  ), class = "phylo")
  species <- factor(c("c", "b", "a", "b"), levels = c("a", "b", "c", "unused1"))
  result <- suppressMessages(drmTMB:::drm_phylo_augmented_precision(
    tree, species, correlation = FALSE
  ))
  testthat::expect_identical(result$tip_label, c("a", "b", "c"))
  testthat::expect_identical(result$species_levels, c("c", "b", "a"))
  testthat::expect_identical(result$observation_species_index, c(1L, 2L, 3L, 2L))
  testthat::expect_equal(nrow(result$precision), 4L)
  idx <- result$species_node_index
  marginal <- solve(as.matrix(result$precision))[idx, idx, drop = FALSE]
  expected <- matrix(c(2, 0, 0, 0, 2, 1, 0, 1, 2), nrow = 3L)
  testthat::expect_equal(unname(marginal), expected)
  covariance <- suppressMessages(drmTMB:::drm_phylo_tip_covariance(
    tree, species, correlation = FALSE
  ))
  testthat::expect_equal(unname(covariance), expected)
})

testthat::test_that("observed zero-length terminal edges still fail sparse precision", {
  tree <- structure(list(
    edge = matrix(c(4L, 5L, 5L, 1L, 5L, 2L, 4L, 3L),
                  ncol = 2L, byrow = TRUE),
    edge.length = c(1, 0, 0, 1),
    tip.label = c("a", "b", "unused"),
    Nnode = 2L
  ), class = "phylo")
  testthat::expect_error(
    suppressMessages(drmTMB:::drm_phylo_augmented_precision(tree, c("a", "b"))),
    "branch lengths must be positive"
  )
  testthat::expect_error(
    drmTMB:::drm_phylo_augmented_precision(tree, c("a", "missing")),
    "Missing tip label"
  )
})
