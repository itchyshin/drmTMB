# Issue #2302: anova() (including test = "bootstrap") and lrt_boundary() must
# refuse comparisons where random-effect grouping assignments changed between
# two fits, while still accepting equivalent group relabeling and row reordering.

grouping_rows_2302_data <- function() {
  i <- seq_len(96)
  x <- cos(i * 0.37)
  z <- sin(i * 0.81)
  g <- factor(
    rep(c("D", "G", "B", "F", "M", "C", "K", "A"), each = 12),
    levels = c("M", "A", "D", "K", "G", "F", "C", "B")
  )
  u <- rep(c(-1.1, 0.6, 0.3, -0.4, 0.9, -0.3, 0.4, -0.3), each = 12)
  y <- 0.3 + 0.7 * x + 0.07 * z + u + 0.32 * cos(i * 0.73) + 0.17 * sin(i * 0.29)
  data.frame(y = y, x = x, z = z, g = g)
}

test_that("anova() and bootstrap anova() refuse swapped Gaussian random-effect grouping rows (#2302)", {
  d <- grouping_rows_2302_data()
  form0 <- bf(y ~ x + (1 | g), sigma ~ 1)
  form1 <- bf(y ~ x + z + (1 | g), sigma ~ 1)
  reduced <- drmTMB(form0, data = d)
  d2 <- d
  d2$g[c(1L, 13L)] <- d2$g[c(13L, 1L)]
  full <- drmTMB(form1, data = d2)

  expect_error(
    anova(reduced, full),
    regexp = "grouping",
    class = "drmTMB_lrt_row_mismatch"
  )
  expect_error(
    anova(reduced, full, test = "bootstrap", nsim = 3L, seed = 126L),
    regexp = "grouping",
    class = "drmTMB_lrt_row_mismatch"
  )
  expect_error(
    lrt_boundary(full, reduced),
    regexp = "grouping",
    class = "drmTMB_lrt_row_mismatch"
  )
})

test_that("grouping mismatch is still refused with keep_data = FALSE and keep_model_frame = FALSE (#2302)", {
  d <- grouping_rows_2302_data()
  d2 <- d
  d2$g[c(1L, 13L)] <- d2$g[c(13L, 1L)]
  ctrl <- drm_control(keep_data = FALSE, keep_model_frame = FALSE)
  reduced <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = d, control = ctrl)
  full <- drmTMB(bf(y ~ x + z + (1 | g), sigma ~ 1), data = d2, control = ctrl)

  expect_null(reduced$data)
  expect_null(reduced$model$model_frame)
  expect_error(
    anova(reduced, full),
    regexp = "grouping",
    class = "drmTMB_lrt_row_mismatch"
  )
})

test_that("equivalent group relabeling and row permutation are accepted (#2302)", {
  d <- grouping_rows_2302_data()
  form0 <- bf(y ~ x + (1 | g), sigma ~ 1)
  form1 <- bf(y ~ x + z + (1 | g), sigma ~ 1)
  reduced <- drmTMB(form0, data = d)

  # Bijective relabeling of group names + reordered factor levels.
  d_relabel <- d
  levels(d_relabel$g) <- paste0("grp_", seq_along(levels(d_relabel$g)))
  d_relabel$g <- factor(d_relabel$g, levels = rev(levels(d_relabel$g)))
  full_relabel <- drmTMB(form1, data = d_relabel)
  tab_relabel <- anova(reduced, full_relabel)
  expect_true(is.finite(tab_relabel$Chisq[[2L]]))
  expect_gte(tab_relabel$Chisq[[2L]], -1e-6)

  # Row permutation combined with bijective relabeling.
  d_perm <- d_relabel[rev(seq_len(nrow(d_relabel))), , drop = FALSE]
  rownames(d_perm) <- NULL
  full_perm <- drmTMB(form1, data = d_perm)
  tab_perm <- anova(reduced, full_perm)
  expect_true(is.finite(tab_perm$Chisq[[2L]]))
  expect_equal(tab_perm$Chisq[[2L]], tab_relabel$Chisq[[2L]], tolerance = 1e-6)

  # Bootstrap anova also runs cleanly when grouping incidence matches.
  tab_boot <- anova(reduced, full_relabel, test = "bootstrap", nsim = 3L, seed = 126L)
  expect_true(is.finite(tab_boot$Chisq[[2L]]))
  expect_true(is.finite(tab_boot$`Pr(>Chisq)`[[2L]]))
})

test_that("swapped sigma random-effect grouping rows are refused (#2302)", {
  d <- grouping_rows_2302_data()
  d2 <- d
  d2$g[c(1L, 13L)] <- d2$g[c(13L, 1L)]
  reduced <- drmTMB(bf(y ~ x, sigma ~ 1 + (1 | g)), data = d)
  full <- drmTMB(bf(y ~ x + z, sigma ~ 1 + (1 | g)), data = d2)

  expect_error(
    anova(reduced, full),
    regexp = "grouping",
    class = "drmTMB_lrt_row_mismatch"
  )
})

test_that("nested models adding a new grouping factor are still accepted (#2302)", {
  d <- grouping_rows_2302_data()
  d$h <- factor(rep(paste0("h", seq_len(6)), times = 16))
  m0 <- drmTMB(bf(y ~ x, sigma ~ 1), data = d)
  m1 <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = d)
  m2 <- drmTMB(bf(y ~ x + (1 | g) + (1 | h), sigma ~ 1), data = d)

  expect_true(is.finite(anova(m0, m1)$Chisq[[2L]]))
  expect_true(is.finite(anova(m1, m2)$Chisq[[2L]]))
})
