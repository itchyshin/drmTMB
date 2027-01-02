test_that("Julia ordinal validation reports sparse scores before integer conversion", {
  form <- drmTMB::bf(score ~ x)
  bridge <- function(score) {
    drmTMB:::drm_julia_cumulative_logit_bridge_data(
      data.frame(score = score, x = seq_along(score)), form
    )
  }

  # K exceeds R's integer range. The missing range can still be named exactly.
  expect_error(bridge(c(1, 2^31)), "2:2147483647")
  expect_error(bridge(c(9L, 2L, 4L, 2L)), "1,[[:space:]]+3,[[:space:]]+5:8")
  expect_error(bridge(c(1, 4.5)), "finite integer")
  expect_error(bridge(c(1, Inf)), "finite integer")
  expect_error(bridge(c(1L, 3L, 3L)), "empty categor")

  # Native rounding tolerance applies even when the largest score exceeds n.
  expect_identical(bridge(c(2 + 1e-10, 1))$score, c(2L, 1L))
  expect_identical(bridge(c(3L, 1L, 2L))$score, c(3L, 1L, 2L))
})
