testthat::test_that(
  "plot_corpairs() guards missing estimates in eyes and keeps line intervals (#2193)",
  {
    testthat::skip_if_not_installed("ggplot2")

    pairs <- data.frame(
      level = c("residual", "group"),
      class = c("residual", "mean-slope"),
      parameter = c("rho12", "cor"),
      estimate = c(NA_real_, -0.12),
      modelled = c(FALSE, TRUE),
      conf.low = c(0.11, -0.29),
      conf.high = c(0.62, 0.02),
      conf.status = "profile",
      interval_source = "profile",
      panel = c(2L, 10L),
      stringsAsFactors = FALSE
    )

    eye_plot <- plot_corpairs(pairs, facet = "panel")
    testthat::expect_s3_class(eye_plot, "ggplot")
    testthat::expect_length(eye_plot$layers, 3L)

    eye_built <- ggplot2::ggplot_build(eye_plot)
    eye_layout <- eye_built$layout$layout
    panel_2 <- eye_layout$PANEL[eye_layout$.drmTMB_plot_facet == 2L]
    panel_10 <- eye_layout$PANEL[eye_layout$.drmTMB_plot_facet == 10L]
    testthat::expect_length(panel_2, 1L)
    testthat::expect_length(panel_10, 1L)

    ribbon_data <- eye_built$data[[2L]]
    testthat::expect_gt(nrow(ribbon_data), 0L)
    testthat::expect_identical(
      as.character(unique(ribbon_data$PANEL)),
      as.character(panel_10)
    )
    testthat::expect_identical(length(unique(ribbon_data$group)), 1L)
    testthat::expect_true(all(is.finite(ribbon_data$x)))
    testthat::expect_true(all(is.finite(ribbon_data$ymin)))
    testthat::expect_true(all(is.finite(ribbon_data$ymax)))
    testthat::expect_identical(sum(is.finite(eye_built$data[[3L]]$x)), 1L)

    line_plot <- plot_corpairs(pairs, facet = "panel", interval_style = "line")
    testthat::expect_s3_class(line_plot, "ggplot")
    testthat::expect_length(line_plot$layers, 3L)

    line_built <- ggplot2::ggplot_build(line_plot)
    line_layout <- line_built$layout$layout
    line_panel_2 <- line_layout$PANEL[line_layout$.drmTMB_plot_facet == 2L]
    line_panel_10 <- line_layout$PANEL[line_layout$.drmTMB_plot_facet == 10L]
    seg_data <- line_built$data[[2L]]
    testthat::expect_identical(nrow(seg_data), 2L)
    testthat::expect_setequal(
      as.character(seg_data$PANEL),
      as.character(c(line_panel_2, line_panel_10))
    )
    seg_2 <- seg_data[as.character(seg_data$PANEL) == as.character(line_panel_2), , drop = FALSE]
    seg_10 <- seg_data[as.character(seg_data$PANEL) == as.character(line_panel_10), , drop = FALSE]
    testthat::expect_equal(seg_2$x, 0.11)
    testthat::expect_equal(seg_2$xend, 0.62)
    testthat::expect_equal(seg_10$x, -0.29)
    testthat::expect_equal(seg_10$xend, 0.02)
  }
)

testthat::test_that(
  "plot_corpairs() omits the eye layer cleanly when all estimates are non-finite (#2193)",
  {
    testthat::skip_if_not_installed("ggplot2")

    pairs <- data.frame(
      level = c("residual", "group", "phylogenetic", "group"),
      class = c("residual", "mean-slope", "mean-mean", "scale-scale"),
      parameter = c("rho12", "cor1", "cor2", "cor3"),
      estimate = c(NA_real_, NaN, Inf, -Inf),
      modelled = c(FALSE, TRUE, FALSE, FALSE),
      conf.low = c(0.11, -0.29, -0.40, -0.20),
      conf.high = c(0.62, 0.02, 0.30, 0.50),
      conf.status = "profile",
      interval_source = "profile",
      panel = c("a", "b", "a", "b"),
      stringsAsFactors = FALSE
    )

    eye_plot <- plot_corpairs(pairs, facet = "panel")
    testthat::expect_s3_class(eye_plot, "ggplot")
    testthat::expect_length(eye_plot$layers, 2L)
    eye_built <- ggplot2::ggplot_build(eye_plot)
    testthat::expect_identical(nrow(eye_built$layout$layout), 2L)

    line_plot <- plot_corpairs(pairs, facet = "panel", interval_style = "line")
    testthat::expect_length(line_plot$layers, 3L)
    line_built <- ggplot2::ggplot_build(line_plot)
    testthat::expect_identical(nrow(line_built$data[[2L]]), 4L)
  }
)

testthat::test_that(
  "plot_corpairs() keeps each eye in its own facet panel with and without colour (#2193)",
  {
    testthat::skip_if_not_installed("ggplot2")

    pairs <- data.frame(
      level = c("residual", "group", "phylogenetic"),
      class = c("residual", "mean-slope", "mean-mean"),
      parameter = c("rho12", "cor1", "cor2"),
      estimate = c(0.25, 0.45, -0.20),
      modelled = c(FALSE, FALSE, FALSE),
      conf.low = c(NA_real_, 0.10, -0.55),
      conf.high = c(NA_real_, 0.72, 0.12),
      conf.status = c("not_requested", "profile", "profile"),
      interval_source = c("not_available", "profile", "profile"),
      panel = factor(
        c("residual", "group", "phylogenetic"),
        levels = c("phylogenetic", "residual", "group")
      ),
      stringsAsFactors = FALSE
    )

    for (colour_arg in list("level", NULL)) {
      out <- plot_corpairs(pairs, colour = colour_arg, facet = "panel")
      built <- ggplot2::ggplot_build(out)
      layout <- built$layout$layout
      ribbon <- built$data[[2L]]

      panel_residual <- layout$PANEL[layout$.drmTMB_plot_facet == "residual"]
      panel_group <- layout$PANEL[layout$.drmTMB_plot_facet == "group"]
      panel_phylo <- layout$PANEL[layout$.drmTMB_plot_facet == "phylogenetic"]

      testthat::expect_false(
        as.character(panel_residual) %in% as.character(ribbon$PANEL)
      )
      testthat::expect_setequal(
        as.character(unique(ribbon$PANEL)),
        as.character(c(panel_group, panel_phylo))
      )
      ribbon_group <- ribbon[
        as.character(ribbon$PANEL) == as.character(panel_group),
        ,
        drop = FALSE
      ]
      ribbon_phylo <- ribbon[
        as.character(ribbon$PANEL) == as.character(panel_phylo),
        ,
        drop = FALSE
      ]
      testthat::expect_identical(length(unique(ribbon_group$group)), 1L)
      testthat::expect_identical(length(unique(ribbon_phylo$group)), 1L)
      testthat::expect_equal(mean(range(ribbon_group$ymin, ribbon_group$ymax)), 2, tolerance = 1e-6)
      testthat::expect_equal(mean(range(ribbon_phylo$ymin, ribbon_phylo$ymax)), 1, tolerance = 1e-6)
    }
  }
)

testthat::test_that(
  "plot_corpairs_eye_data() filters non-finite rows and preserves facet column (#2193)",
  {
    raw <- data.frame(
      level = c("residual", "group", "phylogenetic"),
      class = c("residual", "mean-slope", "mean-mean"),
      parameter = c("rho12", "cor1", "cor2"),
      estimate = c(NA_real_, -0.12, Inf),
      modelled = c(FALSE, TRUE, FALSE),
      conf.low = c(0.11, -0.29, -0.40),
      conf.high = c(0.62, 0.02, 0.30),
      conf.status = "profile",
      interval_source = "profile",
      panel = c(2L, 10L, 20L),
      stringsAsFactors = FALSE
    )

    faceted <- drmTMB:::add_plot_corpairs_columns(
      raw,
      colour = "level",
      facet = "panel",
      label = NULL
    )
    eye <- drmTMB:::plot_corpairs_eye_data(faceted, n = 21L)
    testthat::expect_identical(nrow(eye), 21L)
    testthat::expect_true(".drmTMB_plot_facet" %in% names(eye))
    testthat::expect_identical(unique(eye$.drmTMB_plot_facet), 10L)
    testthat::expect_identical(unique(eye$.drmTMB_eye_group), 2L)

    unfaceted <- drmTMB:::add_plot_corpairs_columns(
      raw,
      colour = NULL,
      facet = NULL,
      label = NULL
    )
    eye_plain <- drmTMB:::plot_corpairs_eye_data(unfaceted, n = 21L)
    testthat::expect_identical(nrow(eye_plain), 21L)
    testthat::expect_false(".drmTMB_plot_facet" %in% names(eye_plain))

    no_finite <- faceted[c(1L, 3L), , drop = FALSE]
    testthat::expect_identical(
      drmTMB:::plot_corpairs_eye_data(no_finite),
      data.frame()
    )
  }
)
