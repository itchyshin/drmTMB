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
