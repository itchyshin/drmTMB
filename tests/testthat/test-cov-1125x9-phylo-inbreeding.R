# Pedigree inbreeding helpers in R/phylo-utils.R (not phylo tree guards in 1124d).

mini_pedigree <- function() {
  data.frame(
    id = c("base1", "base2", "offspring"),
    sire = c(NA_character_, NA_character_, "base1"),
    dam = c(NA_character_, NA_character_, "base2")
  )
}

# Full-sib mating: "inbred" has inbreeding coefficient 0.25.
full_sib_pedigree <- function() {
  data.frame(
    id = c("base1", "base2", "sib1", "sib2", "inbred"),
    sire = c(NA_character_, NA_character_, "base1", "base1", "sib1"),
    dam = c(NA_character_, NA_character_, "base2", "base2", "sib2")
  )
}

test_that("drm_pedigree_inbreeding_parent_index() orders ancestors before descendants", {
  ped <- mini_pedigree()
  idx <- drmTMB:::drm_pedigree_inbreeding_parent_index(ped)
  expect_named(idx, c("ids", "sire", "dam"))
  expect_identical(idx$ids, ped$id)
  expect_equal(idx$sire[3], 1L)
  expect_equal(idx$dam[3], 2L)
  bad <- data.frame(id = "child", sire = "child", dam = NA_character_)
  expect_error(
    drmTMB:::drm_pedigree_inbreeding_parent_index(bad),
    "ancestors to descendants"
  )
})

test_that("Meuwissen-Luo inbreeding agrees between R and compiled walks", {
  ped <- full_sib_pedigree()
  F_r <- drmTMB:::drm_pedigree_inbreeding_meuwissen_luo_r(ped)
  F_c <- drmTMB:::drm_pedigree_inbreeding_meuwissen_luo(ped)
  expect_named(F_r, ped$id)
  expect_named(F_c, ped$id)
  expect_equal(F_r, F_c, tolerance = 1e-10)
  expect_equal(unname(F_r), c(0, 0, 0, 0, 0.25))
  expect_equal(unname(F_c), c(0, 0, 0, 0, 0.25))
})

test_that("drm_pedigree_additive_relationship() matches inbreeding diagonal adjustment", {
  ped <- full_sib_pedigree()
  A <- drmTMB:::drm_pedigree_additive_relationship(ped)
  expect_equal(rownames(A), ped$id)
  expect_equal(A, t(A), tolerance = 1e-12)
  expect_true(all(diag(A) >= 1))
  expect_equal(A["sib1", "sib1"], 1)
  expect_equal(A["inbred", "inbred"], 1.25)
})