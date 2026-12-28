testthat::test_that("marginal_parameters() preserves grouping labels when by collides with n (#2222)", {
  x <- rep(c(-1, 0, 1), each = 4)
  y <- 1 + 2 * x + c(-.2, .2, -.4, .4, -.3, .3, -.6, .6, -.5, .5, -1, 1)
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = data.frame(x = x, y = y)
  )
  testthat::expect_true(convergence_info(fit)$converged)

  grid <- data.frame(x = c(0, 1, 2, 3), n = c(40L, 70L, 40L, 70L))
  pred <- predict_parameters(fit, newdata = grid, dpar = "mu")
  testthat::expect_true("n" %in% names(pred))
  testthat::expect_identical(pred$n, grid$n)

  out <- marginal_parameters(fit, newdata = grid, dpar = "mu", by = "n")
  testthat::expect_named(
    out,
    c(
      "dpar",
      "component",
      "type",
      "newdata_n",
      "estimate",
      "n",
      "conf.status",
      "interval_source"
    )
  )
  testthat::expect_equal(nrow(out), 2L)
  testthat::expect_identical(out$newdata_n, c(40L, 70L))
  testthat::expect_identical(out$n, c(2L, 2L))
  testthat::expect_equal(
    out$estimate,
    c(
      mean(pred$estimate[c(1L, 3L)]),
      mean(pred$estimate[c(2L, 4L)])
    )
  )

  out_both <- marginal_parameters(
    fit,
    newdata = grid,
    dpar = c("mu", "sigma"),
    by = "n"
  )
  testthat::expect_equal(nrow(out_both), 4L)
  testthat::expect_identical(out_both$newdata_n, c(40L, 70L, 40L, 70L))
  testthat::expect_identical(out_both$n, rep(2L, 4L))
})

testthat::test_that("marginal_parameters() uses actual predict_parameters() names on newdata_ collisions (#2222)", {
  x <- rep(c(-1, 0, 1), each = 4)
  y <- 1 + 2 * x + c(-.2, .2, -.4, .4, -.3, .3, -.6, .6, -.5, .5, -1, 1)
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = data.frame(x = x, y = y)
  )
  testthat::expect_true(convergence_info(fit)$converged)

  grid <- data.frame(
    x = c(0, 1, 2, 3),
    n = c(40L, 70L, 40L, 70L),
    estimate = c("z", "z", "a", "a"),
    newdata_estimate = c("a", "b", "c", "d"),
    stringsAsFactors = FALSE
  )
  pred <- predict_parameters(fit, newdata = grid, dpar = "mu")
  testthat::expect_true(all(c("newdata_estimate", "newdata_estimate_1") %in% names(pred)))

  out <- marginal_parameters(
    fit,
    newdata = grid,
    dpar = "mu",
    by = c("estimate", "newdata_estimate")
  )
  testthat::expect_named(
    out,
    c(
      "dpar",
      "component",
      "type",
      "newdata_estimate",
      "newdata_estimate_1",
      "estimate",
      "n",
      "conf.status",
      "interval_source"
    )
  )
  testthat::expect_equal(nrow(out), 4L)
  testthat::expect_identical(out$newdata_estimate, grid$estimate)
  testthat::expect_identical(out$newdata_estimate_1, grid$newdata_estimate)
  testthat::expect_identical(out$n, rep(1L, 4L))
  testthat::expect_equal(out$estimate, pred$estimate)

  out_second_only <- marginal_parameters(
    fit,
    newdata = grid,
    dpar = "mu",
    by = "newdata_estimate"
  )
  testthat::expect_equal(nrow(out_second_only), 4L)
  testthat::expect_true("newdata_estimate_1" %in% names(out_second_only))
  testthat::expect_identical(out_second_only$newdata_estimate_1, grid$newdata_estimate)
  testthat::expect_identical(out_second_only$n, rep(1L, 4L))

  grid_rev <- grid[, c("x", "newdata_estimate", "estimate")]
  out_rev <- marginal_parameters(
    fit,
    newdata = grid_rev,
    dpar = "mu",
    by = c("estimate", "newdata_estimate")
  )
  testthat::expect_equal(nrow(out_rev), 4L)
  testthat::expect_named(
    out_rev,
    c(
      "dpar",
      "component",
      "type",
      "newdata_estimate_1",
      "newdata_estimate",
      "estimate",
      "n",
      "conf.status",
      "interval_source"
    )
  )
  testthat::expect_identical(out_rev$newdata_estimate_1, grid_rev$estimate)
  testthat::expect_identical(out_rev$newdata_estimate, grid_rev$newdata_estimate)
  testthat::expect_identical(out_rev$n, rep(1L, 4L))
})

testthat::test_that("marginal_parameters() resolves n + newdata_n and interval-reserved by collisions (#2222)", {
  x <- rep(c(-1, 0, 1), each = 4)
  y <- 1 + 2 * x + c(-.2, .2, -.4, .4, -.3, .3, -.6, .6, -.5, .5, -1, 1)
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = data.frame(x = x, y = y)
  )
  testthat::expect_true(convergence_info(fit)$converged)

  grid <- data.frame(
    x = c(0, 1, 2, 3),
    n = c(40L, 70L, 40L, 70L),
    newdata_n = c("a", "b", "c", "d"),
    std.error = c("lo", "hi", "lo", "hi"),
    stringsAsFactors = FALSE
  )

  out_pair <- marginal_parameters(
    fit,
    newdata = grid,
    dpar = "mu",
    by = c("n", "newdata_n")
  )
  testthat::expect_named(
    out_pair,
    c(
      "dpar",
      "component",
      "type",
      "newdata_n",
      "newdata_n_1",
      "estimate",
      "n",
      "conf.status",
      "interval_source"
    )
  )
  testthat::expect_equal(nrow(out_pair), 4L)
  testthat::expect_identical(out_pair$newdata_n, grid$n)
  testthat::expect_identical(out_pair$newdata_n_1, grid$newdata_n)
  testthat::expect_identical(out_pair$n, rep(1L, 4L))

  out_rev <- marginal_parameters(
    fit,
    newdata = grid,
    dpar = "mu",
    by = c("newdata_n", "n")
  )
  testthat::expect_equal(nrow(out_rev), 4L)
  testthat::expect_identical(out_rev$newdata_n, grid$newdata_n)
  testthat::expect_identical(out_rev$newdata_n_1, grid$n)
  testthat::expect_identical(out_rev$n, rep(1L, 4L))

  out_only_newdata_n <- marginal_parameters(
    fit,
    newdata = grid,
    dpar = "mu",
    by = "newdata_n"
  )
  testthat::expect_equal(nrow(out_only_newdata_n), 4L)
  testthat::expect_identical(out_only_newdata_n$newdata_n, grid$newdata_n)
  testthat::expect_identical(out_only_newdata_n$n, rep(1L, 4L))

  out_se <- marginal_parameters(
    fit,
    newdata = grid,
    dpar = "mu",
    by = "std.error"
  )
  testthat::expect_named(
    out_se,
    c(
      "dpar",
      "component",
      "type",
      "newdata_std.error",
      "estimate",
      "n",
      "conf.status",
      "interval_source"
    )
  )
  testthat::expect_identical(out_se$newdata_std.error, c("lo", "hi"))
  testthat::expect_identical(out_se$n, c(2L, 2L))
})

testthat::test_that("marginal_parameters internal helpers preserve colliding grouping columns (#2222)", {
  by_cols <- drmTMB:::marginal_parameters_by_columns
  marginalise <- drmTMB:::marginalise_parameter_predictions

  testthat::expect_identical(
    by_cols(data.frame(n = 1:2), "n"),
    list(input = "n", output = "newdata_n")
  )
  testthat::expect_identical(
    by_cols(data.frame(n = 1:2, newdata_n = c("a", "b")), c("n", "newdata_n")),
    list(input = c("n", "newdata_n"), output = c("newdata_n", "newdata_n_1"))
  )
  testthat::expect_identical(
    by_cols(
      data.frame(estimate = c("z", "a"), newdata_estimate = c("a", "b")),
      c("estimate", "newdata_estimate")
    ),
    list(
      input = c("estimate", "newdata_estimate"),
      output = c("newdata_estimate", "newdata_estimate_1")
    )
  )
  testthat::expect_identical(
    by_cols(data.frame(std.error = 1:2), "std.error"),
    list(input = "std.error", output = "newdata_std.error")
  )

  pred <- data.frame(
    dpar = rep("mu", 4L),
    component = rep("location", 4L),
    type = rep("response", 4L),
    estimate = c(1, 3, 5, 7),
    n = c(40L, 70L, 40L, 70L),
    stringsAsFactors = FALSE
  )
  out <- marginalise(pred, by = "n")
  testthat::expect_named(
    out,
    c(
      "dpar",
      "component",
      "type",
      "newdata_n",
      "estimate",
      "n",
      "conf.status",
      "interval_source"
    )
  )
  testthat::expect_identical(out$newdata_n, c(40L, 70L))
  testthat::expect_identical(out$n, c(2L, 2L))
  testthat::expect_equal(out$estimate, c(3, 5))
})
