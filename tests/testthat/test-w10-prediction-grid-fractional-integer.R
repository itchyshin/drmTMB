test_that("prediction_grid_cast_values() keeps fractional values for integer predictors (W10D-06-F1)", {
  f <- drmTMB:::prediction_grid_cast_values
  expect_identical(f(1.5, 1:5, "x"), 1.5)
  expect_identical(f(c(1, 2.25), 1:5, "x"), c(1, 2.25))
  expect_identical(f("2.5", 1:5, "x"), 2.5)
  expect_identical(f(c(1, 2), 1:5, "x"), c(1L, 2L))
  expect_identical(f("3", 1:5, "x"), 3L)
})

test_that("prediction_grid() evaluates a fractional value of an integer predictor (W10D-06-F1)", {
  set.seed(1)
  dat <- data.frame(x = 1:40)
  dat$y <- 1 + 0.5 * dat$x + stats::rnorm(40, sd = 0.3)
  fit <- drmTMB(bf(y ~ x), data = dat)
  g <- prediction_grid(fit, focal = "x", at = list(x = c(1.5, 2)))
  expect_equal(sort(unique(as.numeric(g$x))), c(1.5, 2))
})
