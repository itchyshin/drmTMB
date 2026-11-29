make_fit_1916 <- function() {
  set.seed(331127)
  n <- 80L
  dat <- data.frame(
    x = rnorm(n),
    g = factor(sample(1:4, n, TRUE)),
    y = rnorm(n)
  )
  drmTMB(
    drm_formula(y ~ x + (1 | g), sigma ~ 1),
    family = gaussian(),
    data = dat
  )
}

test_that("predict() warns once when newdata omits a random-effect grouping column (#1916)", {
  fit <- make_fit_1916()
  w <- testthat::capture_warnings(
    p <- predict(fit, newdata = data.frame(x = c(0, 1)))
  )
  expect_length(w, 1L)
  expect_match(w, "grouping column", fixed = TRUE)
  expect_match(w, "g", fixed = TRUE)
  expect_match(w, "population level", fixed = TRUE)
  # Option B: the population-level prediction is kept.
  expect_length(p, 2L)
  expect_true(all(is.finite(p)))
})

test_that("predict() does not warn when newdata carries the grouping column (#1916)", {
  fit <- make_fit_1916()
  expect_no_warning(
    predict(fit, newdata = data.frame(x = 0, g = factor("1", levels = 1:4)))
  )
  expect_no_warning(predict(fit))
})

test_that("predict(type = 'mean') also warns on missing grouping column (#1916)", {
  fit <- make_fit_1916()
  expect_warning(
    predict(fit, newdata = data.frame(x = 0), type = "mean"),
    "grouping column"
  )
})
