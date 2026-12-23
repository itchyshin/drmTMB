# The ultrametric check is relative to the tree height, with no floor at 1, so
# a very short tree with unequal tips is refused in either tip order (#2066).

two_tip_tree <- function(lengths, labels = c("sp1", "sp2")) {
  structure(
    list(
      edge = matrix(c(3L, 3L, 1L, 2L), ncol = 2L),
      edge.length = lengths,
      tip.label = labels,
      Nnode = 1L
    ),
    class = "phylo"
  )
}

test_that("a short non-ultrametric tree is refused in both tip orders (#2066)", {
  for (tree in list(
    two_tip_tree(c(1e-12, 1e-8)),
    two_tip_tree(c(1e-8, 1e-12), c("sp2", "sp1"))
  )) {
    expect_error(
      drmTMB:::drm_phylo_tip_covariance(tree),
      "must be ultrametric"
    )
    # The raw branch-length scale does not need an ultrametric tree.
    expect_no_error(drmTMB:::drm_phylo_tip_covariance(tree, correlation = FALSE))
  }
})

test_that("a short ultrametric tree is still accepted (#2066)", {
  for (height in c(1e-12, 1e-8, 1, 400)) {
    tree <- two_tip_tree(c(height, height * (1 + 1e-10)))
    covariance <- drmTMB:::drm_phylo_tip_covariance(tree)
    expect_equal(unname(diag(covariance)), c(1, 1), tolerance = 1e-8)
  }
})
