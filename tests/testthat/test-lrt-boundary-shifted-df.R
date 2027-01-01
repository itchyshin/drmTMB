# Regression tests for lrt_boundary() when q != df (refs DRModels.jl#2138, #1461).

test_that("lrt_boundary() refuses q > df", {
  set.seed(1461L)
  n <- 40L
  dat <- data.frame(
    y = rnorm(n),
    g = factor(rep(letters[1:4], each = 10L))
  )
  full <- drmTMB(bf(y ~ 1 + (1 | g), sigma ~ 1), family = gaussian(), data = dat)
  reduced <- drmTMB(bf(y ~ 1, sigma ~ 1), family = gaussian(), data = dat)
  expect_identical(full$df - reduced$df, 1L)

  expect_error(
    lrt_boundary(full, reduced, q = 2),
    "1 <= q <= df"
  )
})

test_that("lrt_boundary() shifts chi-bar mixture and naive df when df > q", {
  set.seed(1643L)
  n <- 40L
  g <- factor(rep(letters[1:4], each = 10L))
  x <- rnorm(n)
  y <- 0.2 + 0.3 * x + rnorm(n)
  dat <- data.frame(y = y, x = x, g = g)

  full <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(), data = dat)
  reduced <- drmTMB(bf(y ~ 1, sigma ~ 1), family = gaussian(), data = dat)
  df_diff <- full$df - reduced$df
  expect_identical(df_diff, 2L)

  t <- expect_no_warning(lrt_boundary(full, reduced, q = 1))
  r <- df_diff - t$q
  expect_identical(r, 1L)
  s <- max(t$statistic, 0)
  expected <- 0.5 * stats::pchisq(s, df = r, lower.tail = FALSE) +
    0.5 * stats::pchisq(s, df = r + 1, lower.tail = FALSE)
  expect_gt(s, 0)
  expect_gt(expected, chibar_pvalue(t$statistic, 1))
  expect_equal(t$pvalue, expected, tolerance = 1e-12)
  expect_equal(
    t$pvalue_naive,
    stats::pchisq(s, df = df_diff, lower.tail = FALSE),
    tolerance = 1e-12
  )
  expect_lte(t$pvalue, t$pvalue_naive)
  expect_identical(t$q, 1L)
  expect_equal(t$df, 2)

  printed <- paste(capture.output(print(t)), collapse = "
")
  expect_match(printed, "naive chisq_2")
})

test_that("drm_chibar_shifted_pvalue() matches DRModels.jl for q = 1, 2 and r >= 0", {
  s <- 3.0
  expected2 <- 0.25 * stats::pchisq(s, df = 1, lower.tail = FALSE) +
    0.5 * stats::pchisq(s, df = 2, lower.tail = FALSE) +
    0.25 * stats::pchisq(s, df = 3, lower.tail = FALSE)
  expect_equal(
    drmTMB:::drm_chibar_shifted_pvalue(s, 2L, 1L),
    expected2,
    tolerance = 1e-15
  )
  expect_gt(expected2, chibar_pvalue(s, 2L))

  # r = 0 matches chibar_pvalue(), including the atom at non-positive stats.
  expect_equal(drmTMB:::drm_chibar_shifted_pvalue(4.0, 1L, 0L), chibar_pvalue(4.0, 1L))
  expect_equal(drmTMB:::drm_chibar_shifted_pvalue(4.0, 2L, 0L), chibar_pvalue(4.0, 2L))
  expect_equal(drmTMB:::drm_chibar_shifted_pvalue(-2.0, 1L, 0L), 0.5)
  expect_equal(drmTMB:::drm_chibar_shifted_pvalue(0.0, 2L, 0L), 0.75)

  # r > 0 has no atom at 0: non-positive statistics have upper-tail probability 1.
  expect_equal(drmTMB:::drm_chibar_shifted_pvalue(-2.0, 1L, 1L), 1.0)
  expect_equal(drmTMB:::drm_chibar_shifted_pvalue(0.0, 2L, 1L), 1.0)
})
