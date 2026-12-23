# Baked build-provenance path in R/provenance.R (complements unavailable-path tests in
# test-provenance.R, which skip when a DCF is present).

test_that("drm_provenance() reads the installed bake when it holds a git SHA", {
  rec <- drm_provenance()
  skip_if(!identical(rec$source, "baked"), "installed build has no git provenance")

  expect_false(is.na(rec$git_sha))
  expect_match(rec$git_sha, "^[0-9a-f]{40}$")
  expect_true(is.logical(rec$git_dirty))
  expect_false(is.na(rec$build_time))
  expect_match(rec$build_time, "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z$")
  expect_true(is.na(rec$reason))
  expect_equal(rec$package_version, as.character(utils::packageVersion("drmTMB")))
})
