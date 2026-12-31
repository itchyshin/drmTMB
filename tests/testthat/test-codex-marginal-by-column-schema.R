testthat::test_that("marginal by names use the complete prediction column schema", {
  nd <- data.frame(
    x = 1:4,
    newdata_estimate = c("a", "a", "b", "b"),
    estimate = c("first", "second", "first", "second"),
    stringsAsFactors = FALSE
  )
  cols <- drmTMB:::predict_parameters_newdata_columns(nd, 1L)
  testthat::expect_identical(
    names(cols), c("x", "newdata_estimate", "newdata_estimate_1")
  )
  info <- drmTMB:::marginal_parameters_by_columns(nd, "estimate")
  testthat::expect_identical(info$output, "newdata_estimate_1")
  pred <- data.frame(
    dpar = "mu", component = "location", type = "response",
    estimate = c(1, 10, 3, 20), cols, stringsAsFactors = FALSE
  )
  out <- drmTMB:::marginalise_parameter_predictions(pred, info$output)
  testthat::expect_identical(out$newdata_estimate_1, c("first", "second"))
  testthat::expect_equal(out$estimate, c(2, 15))
  testthat::expect_identical(out$n, c(2L, 2L))
})

testthat::test_that("interval names are reserved even without prediction intervals", {
  nd <- data.frame(
    conf.low = 1:2, x = 3:4, std.error = 5:6,
    conf.high = 7:8, conf.level = 9:10
  )
  by <- c("conf.level", "conf.low", "std.error", "conf.high", "x")
  info <- drmTMB:::marginal_parameters_by_columns(nd, by)
  cols <- drmTMB:::predict_parameters_newdata_columns(nd, 1L)
  testthat::expect_identical(info$input, by)
  testthat::expect_identical(info$output, c(
    "newdata_conf.level", "newdata_conf.low", "newdata_std.error",
    "newdata_conf.high", "x"
  ))
  testthat::expect_identical(unname(as.list(cols[info$output])), unname(as.list(nd[by])))
})

testthat::test_that("missing and literal NA labels remain separate in first-seen order", {
  pred <- data.frame(
    dpar = "mu", component = "location", type = "response",
    label = c(NA_character_, "NA", "other", NA_character_, "NA"),
    estimate = c(2, 10, 7, 4, 20), stringsAsFactors = FALSE
  )
  out <- drmTMB:::marginalise_parameter_predictions(pred, "label")
  testthat::expect_identical(out$label, c(NA_character_, "NA", "other"))
  testthat::expect_identical(out$n, c(2L, 2L, 1L))
  testthat::expect_equal(out$estimate, c(3, 15, 7))
})

testthat::test_that("fractional timestamps and joint keys retain exact values and order", {
  instant <- as.POSIXct("2020-01-01 00:00:00", tz = "UTC")
  pred <- data.frame(
    dpar = "mu", component = "location", type = "link",
    site = c("b", "a", "b", "b", "a"),
    time = instant + c(0.75, 0.25, 0.25, 0.75, 0.25),
    estimate = c(2, 10, 7, 4, 20), stringsAsFactors = FALSE
  )
  out <- drmTMB:::marginalise_parameter_predictions(pred, c("site", "time"))
  testthat::expect_identical(out$site, c("b", "a", "b"))
  testthat::expect_s3_class(out$time, "POSIXct")
  testthat::expect_identical(as.numeric(out$time), as.numeric(pred$time[1:3]))
  testthat::expect_identical(out$n, c(2L, 2L, 1L))
  testthat::expect_equal(out$estimate, c(3, 15, 7))
})

testthat::test_that("matrix grouping columns retain complete rows and dimensions", {
  pred <- data.frame(
    dpar = "mu", component = "location", type = "response",
    key = I(matrix(c(1, 1, 1, 2, 3, 2), ncol = 2)),
    estimate = c(1, 10, 3), stringsAsFactors = FALSE
  )
  out <- drmTMB:::marginalise_parameter_predictions(pred, "key")
  testthat::expect_identical(dim(out$key), c(2L, 2L))
  testthat::expect_equal(as.numeric(out$key), c(1, 1, 2, 3))
  testthat::expect_identical(out$n, c(2L, 1L))
  testthat::expect_equal(out$estimate, c(2, 10))
})

testthat::test_that("explicit NA factor levels remain distinct from missing codes", {
  key <- factor(c(NA_character_, "a", NA_character_, "a"), exclude = NULL)
  is.na(key)[2L] <- TRUE
  pred <- data.frame(
    dpar = "mu", component = "location", type = "response",
    key = key, estimate = c(1, 10, 3, 20), stringsAsFactors = FALSE
  )
  out <- drmTMB:::marginalise_parameter_predictions(pred, "key")
  testthat::expect_true(is.factor(out$key))
  testthat::expect_identical(levels(out$key), levels(key))
  testthat::expect_identical(as.integer(out$key), as.integer(key[c(1L, 2L, 4L)]))
  testthat::expect_identical(out$n, c(2L, 1L, 1L))
  testthat::expect_equal(out$estimate, c(2, 10, 20))
})

testthat::test_that("embedded separators cannot collide across grouping columns", {
  pred <- data.frame(
    dpar = "mu", component = "location", type = "response",
    a = c("x\ry", "x", "x\ry"), b = c("z", "y\rz", "z"),
    estimate = c(1, 10, 3), stringsAsFactors = FALSE
  )
  out <- drmTMB:::marginalise_parameter_predictions(pred, c("a", "b"))
  testthat::expect_identical(out$a, c("x\ry", "x"))
  testthat::expect_identical(out$b, c("z", "y\rz"))
  testthat::expect_equal(out$estimate, c(2, 10))
})

testthat::test_that("a by column called n keeps both the labels and the row counts", {
  pred <- data.frame(
    dpar = "mu", component = "location", type = "response",
    n = c(10, 10, 20), estimate = c(1, 3, 7), stringsAsFactors = FALSE
  )
  out <- drmTMB:::marginalise_parameter_predictions(pred, "n")
  testthat::expect_identical(out$n, c(2L, 1L))
  testthat::expect_identical(out$newdata_n, c(10, 20))
  testthat::expect_equal(out$estimate, c(2, 7))

  pred$newdata_n <- c("a", "a", "b")
  out <- drmTMB:::marginalise_parameter_predictions(pred, c("n", "newdata_n"))
  testthat::expect_identical(out$n, c(2L, 1L))
  testthat::expect_identical(out$newdata_n_1, c(10, 20))
  testthat::expect_identical(out$newdata_n, c("a", "b"))
})
