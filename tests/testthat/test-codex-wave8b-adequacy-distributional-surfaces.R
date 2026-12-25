test_that("quantile labels distinguish close probabilities independently of display digits", {
  old <- options(digits = 3L, OutDec = ".")
  on.exit(options(old), add = TRUE)
  labels <- drmTMB:::drm_quantile_prob_labels

  expect_identical(labels(numeric()), character())
  expect_identical(labels(c(0.025, 0.5, 0.975)), c("2.5%", "50%", "97.5%"))
  expect_identical(labels(c(0.5, 0.5)), c("50%", "50%"))

  prob <- c(0.50001, 0.5, 0.50001, 0.975)
  result <- labels(prob)
  expect_length(result, length(prob))
  expect_identical(result[1L], result[3L])
  expect_false(identical(result[1L], result[2L]))
  expect_identical(result[4L], "97.5%")
  expect_identical(anyDuplicated(result[!duplicated(prob)]), 0L)
  expect_equal(as.numeric(sub("%$", "", result)), 100 * prob, tolerance = 1e-13)

  # These differ by just one representable step at 0.5. Even 15-digit
  # percentage formatting cannot reliably distinguish them.
  adjacent <- c(0.5, 0.5 + .Machine$double.eps / 2, 0.5)
  expect_true(adjacent[1L] < adjacent[2L])
  adjacent_labels <- labels(adjacent)
  expect_identical(adjacent_labels[1L], adjacent_labels[3L])
  expect_false(identical(adjacent_labels[1L], adjacent_labels[2L]))
  expect_identical(labels(rev(prob)), rev(result))

  # Unlike the adjacent pair above, this pair actually becomes identical
  # after multiplication by 100, before any formatting takes place.
  collision <- 0.75 + c(2, 3) * (.Machine$double.eps / 2)
  expect_true(collision[1L] < collision[2L])
  expect_identical(100 * collision[1L], 100 * collision[2L])
  mixed <- c(0.025, collision, 0.975, collision[1L])
  mixed_labels <- labels(mixed)
  expect_identical(mixed_labels[c(1L, 4L)], c("2.5%", "97.5%"))
  expect_identical(mixed_labels[2L], mixed_labels[5L])
  expect_false(identical(mixed_labels[2L], mixed_labels[3L]))
  expect_identical(anyDuplicated(mixed_labels[!duplicated(mixed)]), 0L)
  expect_identical(labels(rev(mixed)), rev(mixed_labels))
})

test_that("centile charts preserve distinct curves and remove only exact repeats", {
  skip_if_not_installed("ggplot2")
  old <- options(digits = 7L, OutDec = ".")
  on.exit(options(old), add = TRUE)

  dat <- data.frame(x = seq(-1, 1, length.out = 32L))
  dat$y <- 0.4 + 0.7 * dat$x + 0.3 * sin(seq_len(nrow(dat)))
  fit <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x, sigma ~ 1),
    family = stats::gaussian(),
    data = dat
  )
  grid <- drmTMB:::prediction_grid(
    fit, focal = "x", margin = "mean_reference", n = 12L
  )
  prob <- c(0.75, 0.5000000001, 0.5, 0.75, 0.5)
  q <- stats::predict(fit, newdata = grid, type = "quantile", prob = prob)

  # Prediction itself must not discard or reorder duplicate requests.
  expect_identical(dim(q), c(nrow(grid), length(prob)))
  expect_identical(attr(q, "prob"), prob)
  expect_identical(attr(q, "calibrated"), FALSE)
  expect_identical(attr(q, "label"), "distributional (plug-in) interval")
  expect_null(rownames(q))
  expect_equal(q[, 1L], q[, 4L])
  expect_equal(q[, 3L], q[, 5L])
  expect_identical(colnames(q)[1L], colnames(q)[4L])
  expect_false(identical(colnames(q)[2L], colnames(q)[3L]))
  expect_true(all(q[, 2L] > q[, 3L]))

  # Names on a valid numeric vector are metadata, not cbind arguments.
  named <- c(deparse.level = 0.5, upper = 0.75, again = 0.5)
  one <- stats::predict(
    fit, newdata = grid[1L, , drop = FALSE], type = "quantile", prob = named
  )
  expect_identical(dim(one), c(1L, 3L))
  expect_identical(attr(one, "prob"), named)
  expect_identical(attr(one, "calibrated"), FALSE)
  expect_identical(colnames(one), c("50%", "75%", "50%"))
  expect_equal(as.numeric(one), as.numeric(q[1L, c(3L, 1L, 3L)]))
  scalar <- stats::predict(
    fit, newdata = grid[1L, , drop = FALSE], type = "quantile", prob = 0.5
  )
  expect_identical(dim(scalar), c(1L, 1L))
  expect_identical(colnames(scalar), "50%")
  expect_equal(as.numeric(scalar), as.numeric(q[1L, 3L]))

  collision <- 0.75 + c(2, 3) * (.Machine$double.eps / 2)
  mixed <- stats::predict(
    fit, newdata = grid, type = "quantile", prob = c(collision, 0.5, 0.975)
  )
  expect_identical(anyDuplicated(colnames(mixed)), 0L)
  expect_identical(colnames(mixed)[3:4], c("50%", "97.5%"))
  expect_equal(mixed[, "50%"], q[, 3L])

  p <- drmTMB::centile_chart(fit, covariate = "x", prob = prob, n = 12L)
  d <- p$data
  distinct <- unique(prob)
  expect_identical(nrow(d), nrow(grid) * length(distinct))
  expect_identical(unique(d$prob), distinct)
  expect_false(anyNA(d$centile))
  expect_identical(nlevels(d$centile), length(distinct))
  expect_identical(
    levels(d$centile),
    drmTMB:::drm_quantile_prob_labels(sort(distinct))
  )
  for (v in distinct) {
    rows <- d$prob == v
    expect_identical(sum(rows), nrow(grid))
    expect_equal(d$x[rows], grid$x)
    expect_equal(d$value[rows], as.numeric(q[, match(v, prob)]), tolerance = 1e-13)
    expect_identical(unique(as.integer(d$centile[rows])), match(v, sort(distinct)))
  }
  built <- ggplot2::ggplot_build(p)$data[[1L]]
  expect_length(unique(built$group), length(distinct))

  # Subsetting the prediction matrix must not drop its only column.
  single <- drmTMB::centile_chart(
    fit, covariate = "x", prob = c(0.5, 0.5, 0.5), n = 12L
  )
  expect_identical(nrow(single$data), nrow(grid))
  expect_identical(levels(single$data$centile), "50%")
  expect_equal(single$data$value, as.numeric(q[, 3L]))

  # Dimensioned numeric requests are already accepted by prediction. Their
  # individual entries, not their rows, determine distinct chart curves.
  dimensioned <- matrix(c(0.75, 0.5, 0.75, 0.5), nrow = 1L)
  qm <- stats::predict(fit, newdata = grid, type = "quantile", prob = dimensioned)
  expect_identical(dim(qm), c(nrow(grid), 4L))
  expect_identical(attr(qm, "prob"), dimensioned)
  expect_identical(colnames(qm), c("75%", "50%", "75%", "50%"))
  pm <- drmTMB::centile_chart(fit, covariate = "x", prob = dimensioned, n = 12L)
  expect_identical(nrow(pm$data), nrow(grid) * 2L)
  expect_identical(pm$data$prob, rep(c(0.75, 0.5), each = nrow(grid)))
  expect_identical(levels(pm$data$centile), c("50%", "75%"))
  expect_equal(pm$data$value, as.numeric(q[, c(1L, 3L), drop = FALSE]))

  for (bad in list(NULL, numeric(), c(0.5, NA_real_), 0, 1, Inf)) {
    expect_error(
      drmTMB::centile_chart(fit, covariate = "x", prob = bad, n = 12L),
      "prob"
    )
  }
})

wave8b_surface_data <- function() {
  d <- expand.grid(
    x = seq_len(11L),
    series = c("a", "b"),
    dpar = c("mu", "sigma"),
    stringsAsFactors = FALSE
  )
  d$type <- "response"
  d$estimate <- d$x + 0.25 * (d$series == "b")
  d$conf.low <- d$estimate - 0.1
  d$conf.high <- d$estimate + 0.1
  d$conf.status <- "wald"
  d$interval_source <- "wald"
  affected <- d$dpar == "mu" & d$series == "a"
  d$conf.low[affected & d$x == 3L] <- NA_real_
  d$interval_source[affected & d$x == 6L] <- "not_available"
  d$conf.high[affected & d$x == 9L] <- Inf
  # Neither row order nor the original interleaving of panels and series
  # should determine which x values are joined by a ribbon.
  d[order(d$x %% 3L, -d$x, d$series, d$dpar), , drop = FALSE]
}

test_that("ribbon gaps follow x within each series and facet, not input order", {
  skip_if_not_installed("ggplot2")
  d <- wave8b_surface_data()
  p <- drmTMB::plot_parameter_surface(
    d, x = "x", colour = "series", group = "series"
  )
  expect_true(inherits(p$layers[[1L]]$geom, "GeomRibbon"))
  band <- p$layers[[1L]]$data
  expect_identical(nrow(band), nrow(d) - 3L)
  expect_true(all(is.finite(band$conf.low)))
  expect_true(all(is.finite(band$conf.high)))
  expect_true(all(band$interval_source == "wald"))

  affected <- band[band$dpar == "mu" & band$series == "a", , drop = FALSE]
  affected <- affected[order(affected$x), , drop = FALSE]
  expect_identical(affected$x, c(1L, 2L, 4L, 5L, 7L, 8L, 10L, 11L))
  ids <- affected$.drmTMB_plot_group
  expect_identical(match(ids, unique(ids)), rep(seq_len(4L), each = 2L))

  for (parameter in c("mu", "sigma")) {
    for (series in c("a", "b")) {
      if (parameter == "mu" && series == "a") next
      rows <- band$dpar == parameter & band$series == series
      expect_identical(sum(rows), 11L)
      expect_length(unique(band$.drmTMB_plot_group[rows]), 1L)
    }
  }

  # Check the actual geom groups, not only the preprocessing helper.
  built <- ggplot2::ggplot_build(p)$data
  ribbon <- built[[1L]]
  ribbon_groups <- interaction(ribbon$PANEL, ribbon$group, drop = TRUE)
  expect_identical(
    sort(unname(lengths(split(ribbon$x, ribbon_groups)))),
    c(rep(2L, 4L), rep(11L, 3L))
  )
  line <- built[[2L]]
  line_groups <- interaction(line$PANEL, line$group, drop = TRUE)
  expect_identical(unname(lengths(split(line$x, line_groups))), rep(11L, 4L))
  expect_identical(nrow(built[[3L]]), nrow(d))
  expect_identical(p$data$.drmTMB_plot_group, p$data$series)
})

test_that("consecutive and boundary gaps do not join separate ribbon runs", {
  skip_if_not_installed("ggplot2")
  d <- wave8b_surface_data()
  d <- d[d$dpar == "sigma" & d$series == "b", , drop = FALSE]
  d$conf.status[d$x %in% c(1L, 5L, 6L, 11L)] <- NA_character_
  p <- drmTMB::plot_parameter_surface(d, x = "x", facet = NULL)
  built <- ggplot2::ggplot_build(p)$data
  ribbon <- built[[1L]]
  runs <- lapply(split(ribbon$x, ribbon$group), sort)
  runs <- runs[order(vapply(runs, min, numeric(1)))]
  expect_equal(unname(runs), list(2:4, 7:10))
  expect_length(unique(built[[2L]]$group), 1L)
  expect_equal(sort(built[[2L]]$x), seq_len(11L))
  expect_identical(nrow(built[[3L]]), 11L)
})

test_that("date ribbons split without facets while discrete intervals remain bars", {
  skip_if_not_installed("ggplot2")
  d <- wave8b_surface_data()
  d <- d[d$dpar == "mu", , drop = FALSE]
  d$day <- as.Date("2026-01-01") + d$x
  p <- drmTMB::plot_parameter_surface(
    d, x = "day", colour = "series", facet = NULL
  )
  band <- p$layers[[1L]]$data
  expect_true(inherits(p$layers[[1L]]$geom, "GeomRibbon"))
  expect_length(unique(band$.drmTMB_plot_group[band$series == "a"]), 4L)
  expect_length(unique(band$.drmTMB_plot_group[band$series == "b"]), 1L)
  expect_length(unique(p$data$.drmTMB_plot_group), 2L)

  d$category <- factor(d$x, levels = seq_len(11L))
  bars <- drmTMB::plot_parameter_surface(
    d, x = "category", group = "series", facet = NULL
  )
  expect_true(inherits(bars$layers[[1L]]$geom, "GeomErrorbar"))
  bar_data <- bars$layers[[1L]]$data
  expect_identical(nrow(bar_data), nrow(d) - 3L)
  expect_identical(bar_data$.drmTMB_plot_group, bar_data$series)

  complete <- d[d$series == "b", , drop = FALSE]
  full <- drmTMB::plot_parameter_surface(complete, x = "day", facet = NULL)
  expect_identical(
    full$layers[[1L]]$data$.drmTMB_plot_group,
    full$data$.drmTMB_plot_group
  )
  complete$conf.low <- NA_real_
  none <- drmTMB::plot_parameter_surface(complete, x = "day", facet = NULL)
  expect_length(none$layers, 2L)
  expect_true(inherits(none$layers[[1L]]$geom, "GeomLine"))
  expect_identical(nrow(none$data), nrow(complete))
})

test_that("worm trends adapt to the number of retained primary ranks", {
  skip_if_not_installed("ggplot2")
  # Supply the post-mask, post-nonfinite-filter table directly. No fitting or
  # randomization is needed to exercise ggplot2's actual smoothing computation.
  testthat::local_mocked_bindings(
    drm_quantile_residual_qq_data = function(object, ...) object,
    .package = "drmTMB"
  )

  for (n in 0:5) {
    x <- stats::qnorm(stats::ppoints(n))
    degree <- max(0L, min(3L, n - 1L))
    d <- data.frame(
      sim = rep(1L, n), rank = seq_len(n), theoretical = x,
      sample = x + x^degree, deviation = x^degree
    )
    p <- drmTMB::worm_plot(d)
    expect_warning(built <- ggplot2::ggplot_build(p), NA)
    points <- built$data[[2L]]
    trend <- built$data[[3L]]
    expect_identical(nrow(points), n)
    if (n > 0L) {
      expect_equal(points$y, d$deviation)
    }
    if (n < 2L) {
      expect_identical(nrow(trend), 0L)
    } else {
      expect_true(nrow(trend) > 1L)
      expect_true(all(is.finite(trend$y)))
      expect_equal(trend$y, trend$x^degree, tolerance = 1e-8)
    }
  }
})

test_that("a worm envelope does not inflate the primary trend's available degree", {
  skip_if_not_installed("ggplot2")
  testthat::local_mocked_bindings(
    drm_quantile_residual_qq_data = function(object, ...) object,
    .package = "drmTMB"
  )
  x <- stats::qnorm(stats::ppoints(5L))
  d <- data.frame(
    sim = rep(1:2, each = 5L),
    rank = rep(seq_len(5L), 2L),
    theoretical = rep(x, 2L),
    deviation = c(x^2, x^3)
  )
  d$sample <- d$theoretical + d$deviation
  # The first realization has only three finite retained ranks, whereas the
  # envelope includes all five ranks through the second realization.
  d <- d[d$sim == 2L | d$rank %in% 2:4, , drop = FALSE]
  p <- drmTMB::worm_plot(d, nsim = 2L)
  expect_identical(nrow(p$data), 3L)
  expect_warning(built <- ggplot2::ggplot_build(p), NA)
  trend <- built$data[[length(built$data)]]
  expect_true(nrow(trend) > 1L)
  expect_equal(trend$y, trend$x^2, tolerance = 1e-8)
  expect_equal(range(trend$x), range(x[2:4]), tolerance = 1e-10)

  # No surviving primary ranks must not promote another realization to the
  # primary smoother or discard the independently available envelope.
  empty <- drmTMB::worm_plot(d[d$sim == 2L, , drop = FALSE], nsim = 2L)
  expect_identical(nrow(empty$data), 0L)
  expect_warning(empty_built <- ggplot2::ggplot_build(empty), NA)
  expect_identical(nrow(empty_built$data[[1L]]), 5L)
  expect_identical(nrow(empty_built$data[[length(empty_built$data)]]), 0L)
})
