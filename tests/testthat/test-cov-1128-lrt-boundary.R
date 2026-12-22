# Coverage top-up: print.drm_lrt_boundary and remaining chibar edge cases.

test_that("print.drm_lrt_boundary describes q = 1 and q = 2 with a negative statistic", {
  negative <- list(
    statistic = -0.5,
    q = 1L,
    pvalue = 0.5,
    pvalue_naive = 1,
    df = 1
  )
  class(negative) <- "drm_lrt_boundary"
  text_neg <- paste(capture.output(print(negative)), collapse = "\n")
  expect_match(text_neg, "chi-bar-square", fixed = TRUE)
  expect_match(text_neg, "1 boundary variance component", fixed = TRUE)
  expect_match(text_neg, "negative statistic", fixed = TRUE)

  two <- list(
    statistic = 2.4,
    q = 2L,
    pvalue = chibar_pvalue(2.4, 2),
    pvalue_naive = stats::pchisq(2.4, 2, lower.tail = FALSE),
    df = 2
  )
  class(two) <- "drm_lrt_boundary"
  text_two <- paste(capture.output(print(two)), collapse = "\n")
  expect_match(text_two, "2 boundary variance components", fixed = TRUE)
  expect_match(text_two, "p-value (naive chisq_2)", fixed = TRUE)
  expect_s3_class(print(two), "drm_lrt_boundary")
})

test_that("chibar_pvalue propagates NA through the mixture branches", {
  expect_true(is.na(chibar_pvalue(NA_real_, 1)))
  expect_true(is.na(chibar_pvalue(NA_real_, 2)))
})