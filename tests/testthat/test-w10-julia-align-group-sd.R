test_that("drm_julia_align_group_sd() aligns mixed bare and prefixed labels (W10D-02-F3)", {
  f <- drmTMB:::drm_julia_align_group_sd
  v <- stats::setNames(c(1, 2), c("a", "d:b"))
  expect_identical(f(v, c("b", "a"), "d", "g"), c(2, 1))
  v2 <- stats::setNames(c(0.5, 0.7), c("d:b", "d:a"))
  expect_identical(f(v2, c("a", "b"), "d", "g"), c(0.7, 0.5))
  expect_identical(f(stats::setNames(c(0.5, 0.7), c("b", "a")), c("a", "b"), "d", "g"), c(0.7, 0.5))
  expect_error(f(stats::setNames(c(1, 2), c("a", "d:z")), c("b", "a"), "d", "g"), "do not match")
})
