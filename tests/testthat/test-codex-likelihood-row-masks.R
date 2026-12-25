testthat::test_that("different dropped rows are detected despite tied responses", {
  dat <- data.frame(
    y = c(0, 0, 1, 0, 1, 1),
    x1 = c(NA, 2, 3, 4, 5, 6),
    x2 = c(1, NA, 3, 4, 5, 6)
  )
  make_fit <- function(predictor) {
    keep <- !is.na(dat[[predictor]])
    list(model = list(
      keep = keep,
      y = dat$y[keep],
      model_frame = list(mu = dat[keep, c("y", predictor), drop = FALSE])
    ))
  }
  a <- make_fit("x1")
  b <- make_fit("x2")
  testthat::expect_identical(a$model$y, b$model$y)
  for (fn in c("anova", "lrtest", "lrt_boundary")) {
    testthat::expect_error(
      drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, fn),
      class = "drmTMB_lrt_row_mismatch"
    )
  }
})

testthat::test_that("matching row filters ignore names and still check values", {
  a <- list(model = list(keep = c(FALSE, TRUE, TRUE, TRUE), y = c(0, 1, 0)))
  b <- a
  names(b$model$keep) <- letters[1:4]
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
  )
  b$model$y[1] <- 1
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest"),
    class = "drmTMB_lrt_row_mismatch"
  )
})

testthat::test_that("unavailable or unequal-length filters fall back to values", {
  a <- list(model = list(keep = c(FALSE, TRUE, TRUE, TRUE), y = c(0, 1, 0)))
  b <- list(model = list(y = c(1, 0, 0)))
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
  )
  b$model$keep <- rep(TRUE, 3)
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
  )
  b$model$y <- c(1, 1, 0)
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest"),
    class = "drmTMB_lrt_row_mismatch"
  )
})

testthat::test_that("no dropped rows permits reordered observations and renumbered rows", {
  dat <- data.frame(y = c(0, 1, 0, 1), x = c(5, 2, 8, 3))
  make_fit <- function(frame) {
    list(model = list(
      keep = stats::setNames(rep(TRUE, nrow(frame)), rownames(frame)),
      y = frame$y,
      model_frame = list(mu = frame)
    ))
  }
  a <- make_fit(dat)
  reordered <- dat[c(3, 1, 4, 2), , drop = FALSE]
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, make_fit(reordered), "anova")
  )
  rownames(reordered) <- NULL
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, make_fit(reordered), "anova")
  )
})

make_masked_likelihood_fit <- function(dat, predictor = "x") {
  keep <- !is.na(dat[[predictor]])
  list(model = list(
    keep = keep,
    y = dat$y[keep],
    model_frame = list(mu = dat[keep, c("y", predictor), drop = FALSE])
  ))
}

testthat::test_that("reordering preserves dropped observations despite renumbering", {
  dat <- data.frame(y = c(0, 0, 1, 0, 1, 1), x = c(NA, 2, 3, 4, 5, 6))
  a <- make_masked_likelihood_fit(dat)
  reordered <- dat[c(4, 3, 1, 6, 2, 5), , drop = FALSE]
  check <- function(frame) {
    b <- make_masked_likelihood_fit(frame)
    testthat::expect_false(identical(a$model$keep, b$model$keep))
    testthat::expect_null(
      drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
    )
  }
  check(reordered)
  rownames(reordered) <- NULL
  check(reordered)
  if (requireNamespace("tibble", quietly = TRUE)) {
    check(tibble::as_tibble(reordered))
  }
})

testthat::test_that("preserved row identities detect different drops after reordering", {
  dat <- data.frame(
    y = c(0, 0, 1, 0, 1, 1),
    x1 = c(NA, 2, 3, 4, 5, 6),
    x2 = c(1, NA, 3, 4, 5, 6)
  )
  a <- make_masked_likelihood_fit(dat, "x1")
  reordered <- dat[c(4, 3, 1, 6, 2, 5), , drop = FALSE]
  b <- make_masked_likelihood_fit(reordered, "x2")
  testthat::expect_identical(sort(a$model$y), sort(b$model$y))
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest"),
    class = "drmTMB_lrt_row_mismatch"
  )
})

testthat::test_that("custom row names identify a shared input basis despite tied responses", {
  dat <- data.frame(
    y = c(0, 0, 1, 1),
    x1 = c(NA, 2, 3, 4),
    x2 = c(1, NA, 3, 4),
    row.names = letters[1:4]
  )
  a <- make_masked_likelihood_fit(dat, "x1")
  b <- make_masked_likelihood_fit(dat, "x2")
  testthat::expect_identical(a$model$y, b$model$y)
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest"),
    class = "drmTMB_lrt_row_mismatch"
  )
  reordered <- dat[c(2, 1, 3, 4), , drop = FALSE]
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(
      a, make_masked_likelihood_fit(reordered, "x1"), "lrtest"
    )
  )
})

testthat::test_that("permuted named filters compare dropped row identities", {
  a <- list(model = list(
    keep = c(a = FALSE, b = TRUE, c = TRUE, d = TRUE), y = c(0, 1, 0)
  ))
  b <- list(model = list(
    keep = c(c = TRUE, a = FALSE, d = TRUE, b = TRUE), y = c(1, 0, 0)
  ))
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
  )
  b$model$keep <- c(c = TRUE, a = TRUE, d = TRUE, b = FALSE)
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest"),
    class = "drmTMB_lrt_row_mismatch"
  )
  names(b$model$keep) <- LETTERS[1:4]
  # Common positions agree, but unrelated names rule out positional comparison.
  b$model$y <- c(0, 0, 1)
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
  )
})

testthat::test_that("disjoint masks allow reordered observations but still check values", {
  dat <- data.frame(y = c(0, 1, 0, 1), x = c(NA, NA, 3, 4))
  a <- make_masked_likelihood_fit(dat)
  reordered <- dat[c(4, 3, 2, 1), , drop = FALSE]
  b <- make_masked_likelihood_fit(reordered)
  testthat::expect_false(any(a$model$keep & b$model$keep))
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
  )
  rownames(reordered) <- NULL
  b <- make_masked_likelihood_fit(reordered)
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
  )
  reordered$x[1] <- 10
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(
      a, make_masked_likelihood_fit(reordered), "lrtest"
    ),
    class = "drmTMB_lrt_row_mismatch"
  )
})

testthat::test_that("renumbered tied inputs preserve the same dropped observations", {
  dat <- data.frame(y = rep(1, 6), x = c(1, 1, 1, NA, 1, 1))
  make_fit <- function(input) {
    fit <- make_masked_likelihood_fit(input)
    fit$model$input_data <- input
    fit
  }
  a <- make_fit(dat)
  reordered <- dat[c(4, 2, 6, 1, 3, 5), , drop = FALSE]
  check <- function(input) {
    b <- make_fit(input)
    testthat::expect_false(identical(a$model$keep, b$model$keep))
    testthat::expect_null(
      drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest")
    )
  }
  check(reordered)
  rownames(reordered) <- NULL
  check(reordered)
  if (requireNamespace("tibble", quietly = TRUE)) {
    check(tibble::as_tibble(reordered))
  }
})

testthat::test_that("full inputs distinguish different drops despite tied observations", {
  dat <- data.frame(
    y = rep(1, 6),
    x = c(NA, 1, 1, 1, 1, 1),
    z = c(1, NA, 1, 1, 1, 1)
  )
  make_fit <- function(input, predictor) {
    fit <- make_masked_likelihood_fit(input, predictor)
    fit$model$input_data <- input
    fit
  }
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(
      make_fit(dat, "x"), make_fit(dat, "z"), "lrtest"
    ),
    class = "drmTMB_lrt_row_mismatch"
  )
  rownames(dat) <- paste0("r", seq_len(nrow(dat)))
  reordered <- dat[c(4, 3, 1, 6, 2, 5), , drop = FALSE]
  a <- make_fit(dat, "x")
  b <- make_fit(reordered, "z")
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(
      a, make_fit(reordered, "x"), "lrtest"
    )
  )
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest"),
    class = "drmTMB_lrt_row_mismatch"
  )
  a$model$input_data <- b$model$input_data <- NULL
  testthat::expect_error(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "lrtest"),
    class = "drmTMB_lrt_row_mismatch"
  )
})

testthat::test_that("kept row labels come only from observation-level frames", {
  keep <- c(TRUE, FALSE, TRUE)
  groups <- data.frame(x = 1:2, row.names = c("g1", "g2"))
  observations <- data.frame(y = 1:2, row.names = c("r1", "r3"))
  fit <- list(model = list(model_frame = list(
    sd_mu = groups, cor_mu = groups, mu = data.frame(y = 1:2),
    sigma2 = observations
  )))
  testthat::expect_identical(
    drmTMB:::drm_likelihood_kept_rownames(fit, keep), rownames(observations)
  )
  fit$model$model_frame$sigma2 <- NULL
  testthat::expect_null(drmTMB:::drm_likelihood_kept_rownames(fit, keep))
})

testthat::test_that("no dropped rows permits reordered tibble model frames", {
  testthat::skip_if_not_installed("tibble")
  dat <- data.frame(y = c(0, 1, 0, 1), x = c(5, 2, 8, 3))
  reordered <- tibble::as_tibble(dat[c(3, 1, 4, 2), , drop = FALSE])
  a <- list(model = list(
    keep = rep(TRUE, 4), y = dat$y, model_frame = list(mu = dat)
  ))
  b <- list(model = list(
    keep = rep(TRUE, 4), y = reordered$y, model_frame = list(mu = reordered)
  ))
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, b, "anova")
  )
})

testthat::test_that("tibbles in the same row order detect different dropped rows despite ties", {
  testthat::skip_if_not_installed("tibble")
  dat <- tibble::as_tibble(data.frame(
    y = rep(1, 6),
    x = c(NA, 1, 1, 1, 1, 1),
    z = c(1, NA, 1, 1, 1, 1)
  ))
  make_fit <- function(input, predictor) {
    fit <- make_masked_likelihood_fit(input, predictor)
    fit$model$input_data <- input
    fit
  }
  a <- make_fit(dat, "x")
  testthat::expect_identical(a$model$y, make_fit(dat, "z")$model$y)
  testthat::expect_false(identical(a$model$keep, make_fit(dat, "z")$model$keep))
  for (fn in c("anova", "lrtest", "lrt_boundary")) {
    testthat::expect_error(
      drmTMB:::drm_abort_unless_same_likelihood_rows(a, make_fit(dat, "z"), fn),
      class = "drmTMB_lrt_row_mismatch"
    )
  }
  # Same dropped rows in the same order stay comparable.
  testthat::expect_null(
    drmTMB:::drm_abort_unless_same_likelihood_rows(a, make_fit(dat, "x"), "lrtest")
  )
})
