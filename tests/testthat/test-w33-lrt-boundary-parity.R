test_that("lrt_boundary counts regular restrictions in both reference distributions", {
  # Stored likelihoods suffice. No Julia runtime or optimizer is needed.
  fit <- function(df, ll) {
    structure(list(df = df, logLik = ll, nobs = 40L), class = "drmTMB_julia")
  }
  reduced <- fit(2L, -12)
  full <- fit(5L, -10)
  tails <- stats::pchisq(4, df = 1:3, lower.tail = FALSE)

  expect_warning(one <- lrt_boundary(full, reduced, q = 1L),
                 "identifiable", class = "drmTMB_lrt_boundary_df_mismatch")
  expect_equal(one$pvalue, (tails[2] + tails[3]) / 2)
  expect_equal(one$pvalue_naive, tails[3])
  expect_output(print(one), "naive chisq_3")

  expect_warning(two <- lrt_boundary(full, reduced, q = 2L),
                 "identifiable", class = "drmTMB_lrt_boundary_df_mismatch")
  expect_equal(two$pvalue, (tails[1] + 2 * tails[2] + tails[3]) / 4)
  expect_equal(two$pvalue_naive, tails[3])

  expect_no_warning(lrt_boundary(fit(3L, -10), reduced, q = 1L))

  # A regular restriction removes the point mass at zero.
  for (q in 1:2) {
    for (ll in c(-12, -13)) {
      expect_warning(result <- lrt_boundary(fit(5L, ll), reduced, q = q),
                     class = "drmTMB_lrt_boundary_df_mismatch")
      expect_equal(result$statistic, 2 * (ll + 12))
      expect_equal(result$pvalue, 1)
      expect_equal(result$pvalue_naive, 1)
    }
  }
})
