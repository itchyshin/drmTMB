# Regression guard for biv_q4_phylo_reml claim_boundary citation (Refs #544).

test_that("biv_q4_phylo_reml cites drm_apply_estimator_spec() rather than stale R/drmTMB.R:1122-1152", {
  registry <- drmTMB:::drm_julia_capability_comparison()
  row <- registry[registry$capability_id == "biv_q4_phylo_reml", , drop = FALSE]

  expect_identical(nrow(row), 1L)
  expect_false(grepl("R/drmTMB.R:1122-1152", row$claim_boundary, fixed = TRUE))
  expect_true(grepl("drm_apply_estimator_spec()", row$claim_boundary, fixed = TRUE))

  inst_path <- system.file("extdata", "julia-capabilities.tsv", package = "drmTMB")
  if (!nzchar(inst_path)) {
    inst_path <- testthat::test_path("..", "..", "inst", "extdata", "julia-capabilities.tsv")
  }
  expect_true(nzchar(inst_path) && file.exists(inst_path))
  inst_tbl <- utils::read.delim(
    inst_path,
    stringsAsFactors = FALSE,
    check.names = FALSE,
    quote = "",
    encoding = "UTF-8"
  )
  inst_row <- inst_tbl[inst_tbl$capability_id == "biv_q4_phylo_reml", , drop = FALSE]
  expect_identical(nrow(inst_row), 1L)
  expect_false(grepl("R/drmTMB.R:1122-1152", inst_row$claim_boundary, fixed = TRUE))
  expect_true(grepl("drm_apply_estimator_spec()", inst_row$claim_boundary, fixed = TRUE))
})
