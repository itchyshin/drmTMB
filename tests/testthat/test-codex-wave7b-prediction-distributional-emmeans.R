# Regression tests for prediction-grid coercion, emmeans row recovery and
# facet-specific correlation intervals. No fitting or external runtime needed.

wave7b_grid_fit <- function() {
  dat <- data.frame(
    y = c(1, 2, 3),
    x = c(10, 20, 30),
    count = c(2L, 4L, 6L),
    habitat = factor(c("reef", "sand", "reef"), levels = c("reef", "sand"))
  )
  structure(
    list(
      data = dat,
      model = list(terms = list(mu = stats::terms(y ~ x + count + habitat)))
    ),
    class = "drmTMB"
  )
}

test_that("numeric prediction grids use factor labels rather than level codes", {
  fit <- wave7b_grid_fit()
  requested <- factor(
    c("20", "-3.5", "10"),
    levels = c("10", "20", "-3.5")
  )
  expected <- c(20, -3.5, 10)

  for (margin in c("mean_reference", "empirical")) {
    grid <- prediction_grid(
      fit,
      focal = "x",
      at = list(x = requested),
      condition = list(count = factor("6", levels = c("6", "4"))),
      margin = margin
    )
    copies <- if (margin == "empirical") nrow(fit$data) else 1L
    expect_identical(grid$x, rep(expected, each = copies))
    expect_identical(grid$count, rep(6L, length(expected) * copies))
    expect_equal(nrow(grid), length(expected) * copies)
    expect_identical(attr(grid, "prediction_grid")$margin, margin)
    expect_identical(attr(grid, "prediction_grid")$focal_terms, "x")
    expect_identical(attr(grid, "prediction_grid")$conditioned_terms, "count")
    expect_identical(levels(grid$habitat), levels(fit$data$habitat))
    if (margin == "empirical") {
      expect_identical(grid$habitat, rep(fit$data$habitat, length(expected)))
    }
  }
})

test_that("integer predictors preserve whole and fractional factor requests", {
  fit <- wave7b_grid_fit()
  whole <- factor(c("6", "2", "6"), levels = c("6", "2"))
  grid <- prediction_grid(fit, focal = "count", at = list(count = whole))
  expect_identical(grid$count, c(6L, 2L, 6L))

  fractional <- ordered(c("4.5", "-2", "1.25"), levels = c("-2", "1.25", "4.5"))
  grid <- prediction_grid(fit, focal = "count", at = list(count = fractional))
  expect_identical(grid$count, c(4.5, -2, 1.25))

  for (margin in c("mean_reference", "empirical")) {
    grid <- prediction_grid(
      fit,
      focal = "habitat",
      at = list(habitat = "sand"),
      condition = list(
        count = factor("1.5", levels = c("9", "1.5")),
        x = factor("-12.75", levels = c("-12.75", "100"))
      ),
      margin = margin
    )
    copies <- if (margin == "empirical") nrow(fit$data) else 1L
    expect_identical(grid$count, rep(1.5, copies))
    expect_identical(grid$x, rep(-12.75, copies))
    expect_identical(as.character(grid$habitat), rep("sand", copies))
  }
})

test_that("invalid numeric factor labels cannot masquerade as valid codes", {
  fit <- wave7b_grid_fit()
  invalid <- factor(c("10", "not-a-number"))
  for (term in c("x", "count")) {
    at <- stats::setNames(list(invalid), term)
    expect_error(
      suppressWarnings(prediction_grid(fit, focal = term, at = at)),
      "non-empty and non-missing"
    )
    condition <- stats::setNames(list(factor("bad")), term)
    expect_error(
      suppressWarnings(prediction_grid(fit, condition = condition)),
      "cannot be missing"
    )
  }
})

test_that("numeric coercion fix preserves ordinary and categorical requests", {
  fit <- wave7b_grid_fit()
  grid <- prediction_grid(
    fit,
    focal = c("x", "habitat"),
    at = list(
      x = c(-1.5, 3),
      habitat = factor(c("sand", "reef"), levels = c("sand", "reef"))
    ),
    condition = list(count = 2.5)
  )
  expect_identical(grid$x, c(-1.5, 3, -1.5, 3))
  expect_identical(grid$count, rep(2.5, 4L))
  expect_identical(as.character(grid$habitat), c("sand", "sand", "reef", "reef"))
  expect_identical(levels(grid$habitat), c("reef", "sand"))
})

wave7b_matrix_source <- function() {
  dat <- data.frame(
    y = c(2, 4, 6, 8),
    z = c(0.5, 1.5, 2.5, 3.5),
    site = factor(c("a", "b", "a", "c"), levels = c("c", "b", "a")),
    row.names = c("r1", "r2", "r3", "r4")
  )
  dat$X <- I(matrix(
    c(11, 12, 13, 14, 101, 102, 103, 104),
    nrow = 4L,
    dimnames = list(row.names(dat), c("first", "second"))
  ))
  dat
}

test_that("emmeans recovery preserves complete matrix rows in retained order", {
  source <- wave7b_matrix_source()
  trms <- stats::terms(y ~ I(X[, 2]) + I(z^2) + site)
  original <- stats::model.frame(trms, data = source)
  idx <- c(4L, 1L, 3L)
  frame <- original[idx, , drop = FALSE]
  expect_false("X" %in% names(frame))
  expect_false("z" %in% names(frame))

  completed <- drm_emmeans_complete_model_frame(
    list(data = source), frame, trms
  )
  expect_identical(row.names(completed), row.names(frame))
  expect_true(is.matrix(completed$X))
  expect_identical(dim(completed$X), c(3L, 2L))
  expect_identical(colnames(completed$X), c("first", "second"))
  expect_identical(rownames(completed$X), row.names(frame))
  expect_equal(as.numeric(completed$X[, 1L]), c(14, 11, 13))
  expect_equal(as.numeric(completed$X[, 2L]), c(104, 101, 103))
  expect_identical(completed$z, source$z[idx])
  expect_identical(completed$site, frame$site)
  expect_identical(completed[names(frame)], frame[names(frame)])

  rebuilt <- stats::model.frame(trms, data = completed)
  expect_equal(as.numeric(rebuilt[[2L]]), as.numeric(frame[[2L]]))
  expect_equal(as.numeric(rebuilt[[3L]]), as.numeric(frame[[3L]]))
})

test_that("emmeans recovery keeps both dimensions for one retained model row", {
  source <- wave7b_matrix_source()
  trms <- stats::terms(y ~ I(X[, 2]))
  frame <- stats::model.frame(trms, data = source)[2L, , drop = FALSE]
  completed <- drm_emmeans_complete_model_frame(
    list(data = source), frame, trms
  )

  expect_identical(nrow(completed), 1L)
  expect_identical(row.names(completed), "r2")
  expect_true(is.matrix(completed$X))
  expect_identical(dim(completed$X), c(1L, 2L))
  expect_identical(colnames(completed$X), c("first", "second"))
  expect_equal(as.numeric(completed$X), c(12, 102))
  rebuilt <- stats::model.frame(trms, data = completed)
  expect_equal(as.numeric(rebuilt[[2L]]), 102)
})

test_that("emmeans recovery retains ordinary column classes and alignment guards", {
  source <- wave7b_matrix_source()
  trms <- stats::terms(y ~ I(z^2) + site)
  frame <- source[c(3L, 2L), "y", drop = FALSE]
  completed <- drm_emmeans_complete_model_frame(
    list(data = source), frame, trms
  )
  expect_identical(completed$z, source$z[c(3L, 2L)])
  expect_identical(completed$site, source$site[c(3L, 2L)])
  expect_identical(levels(completed$site), levels(source$site))
  expect_identical(
    drm_emmeans_complete_model_frame(list(), completed, trms),
    completed
  )

  misaligned <- frame
  row.names(misaligned) <- c("unknown", "r2")
  expect_error(
    drm_emmeans_complete_model_frame(list(data = source), misaligned, trms),
    "could not align retained model rows"
  )
  expect_error(
    drm_emmeans_complete_model_frame(list(data = source["y"]), frame, trms),
    "could not recover all model variables"
  )
})

wave7b_pairs <- function() {
  data.frame(
    level = c("group", "residual", "group", "phylo"),
    class = c("slope", "residual", "mean", "structured"),
    parameter = c("cor(a,b)", "rho12", "cor(a,c)", "cor(x,y)"),
    panel = factor(
      c("A[1]", "B+2", "A[1]", "C.only"),
      levels = c("B+2", "A[1]", "C.only")
    ),
    estimate = c(0.2, -0.4, 0.6, 0.1),
    modelled = rep(FALSE, 4L),
    conf.low = c(0.05, -0.6, 0.4, NA_real_),
    conf.high = c(0.35, -0.2, 0.8, NA_real_),
    conf.status = c("wald", "profile", "bootstrap", "not_requested"),
    interval_source = c("wald", "profile", "bootstrap", "not_available"),
    stringsAsFactors = FALSE
  )
}

test_that("each Confidence Eye retains exactly its source facet and colour", {
  pairs <- wave7b_pairs()
  annotated <- add_plot_corpairs_columns(
    pairs, colour = "level", facet = "panel", label = NULL
  )
  supported <- plot_corpairs_interval_data(annotated)
  expect_identical(nrow(supported), 3L)
  eyes <- plot_corpairs_eye_data(supported, n = 9L)

  expect_identical(nrow(eyes), 27L)
  expect_true(".drmTMB_plot_facet" %in% names(eyes))
  expect_identical(
    eyes$.drmTMB_plot_facet,
    rep(supported$.drmTMB_plot_facet, each = 9L)
  )
  expect_identical(levels(eyes$.drmTMB_plot_facet), levels(pairs$panel))
  expect_identical(
    eyes$.drmTMB_plot_colour,
    rep(supported$.drmTMB_plot_colour, each = 9L)
  )
  expect_identical(
    eyes$.drmTMB_eye_group,
    rep(supported$.drmTMB_pair_y, each = 9L)
  )
  expect_false(any(eyes$.drmTMB_plot_facet == "C.only"))
})

test_that("facet membership is independent of colour and preserves missing facets", {
  pairs <- wave7b_pairs()[1:2, , drop = FALSE]
  pairs$panel <- c("literal.*[x]", NA_character_)
  annotated <- add_plot_corpairs_columns(
    pairs, colour = NULL, facet = "panel", label = NULL
  )
  eyes <- plot_corpairs_eye_data(annotated, n = 5L)
  expect_identical(eyes$.drmTMB_plot_facet, rep(pairs$panel, each = 5L))
  expect_false(".drmTMB_plot_colour" %in% names(eyes))

  plain <- add_plot_corpairs_columns(
    pairs, colour = NULL, facet = NULL, label = NULL
  )
  plain_eyes <- plot_corpairs_eye_data(plain, n = 5L)
  expect_false(".drmTMB_plot_facet" %in% names(plain_eyes))
  expect_identical(plain_eyes$.drmTMB_eye_x, eyes$.drmTMB_eye_x)
  expect_identical(plain_eyes$.drmTMB_eye_ymin, eyes$.drmTMB_eye_ymin)
  expect_identical(plain_eyes$.drmTMB_eye_ymax, eyes$.drmTMB_eye_ymax)
})

test_that("built correlation eye and line layers agree on panel membership", {
  skip_if_not_installed("ggplot2")
  pairs <- wave7b_pairs()

  for (colour in list(NULL, "level")) {
    eye_plot <- plot_corpairs(
      pairs, facet = "panel", colour = colour, interval_style = "eye"
    )
    line_plot <- plot_corpairs(
      pairs, facet = "panel", colour = colour, interval_style = "line"
    )
    eye_build <- ggplot2::ggplot_build(eye_plot)
    line_build <- ggplot2::ggplot_build(line_plot)
    ribbons <- eye_build$data[[2L]]
    segments <- line_build$data[[2L]]
    points <- eye_build$data[[3L]]
    layout <- eye_build$layout$layout

    expect_identical(nrow(layout), 3L)
    expect_identical(nrow(points), 4L)
    expect_identical(nrow(segments), 3L)
    expect_identical(nrow(ribbons), 3L * 160L)

    for (i in seq_len(nrow(layout))) {
      panel_id <- as.character(layout$PANEL[i])
      facet_value <- as.character(layout$.drmTMB_plot_facet[i])
      in_panel <- as.character(pairs$panel) == facet_value
      supported <- in_panel & is.finite(pairs$conf.low) & is.finite(pairs$conf.high)
      eye_rows <- as.character(ribbons$PANEL) == panel_id
      line_rows <- as.character(segments$PANEL) == panel_id
      point_rows <- as.character(points$PANEL) == panel_id

      expect_equal(sum(point_rows), sum(in_panel))
      expect_equal(sum(line_rows), sum(supported))
      expect_equal(sum(eye_rows), 160L * sum(supported))
      expect_equal(length(unique(ribbons$group[eye_rows])), sum(supported))
      if (any(eye_rows)) {
        centres <- (ribbons$ymin[eye_rows] + ribbons$ymax[eye_rows]) / 2
        expect_equal(
          sort(unique(round(centres, 10L))),
          sort(as.numeric(segments$y[line_rows]))
        )
      }
    }
  }
})
