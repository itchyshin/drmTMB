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
  expect_match(w, "grouping column `g`.", fixed = TRUE)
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

make_fit_1916_two <- function() {
  set.seed(331128)
  n <- 120L
  dat <- data.frame(
    x = rnorm(n),
    g = factor(sample(1:4, n, TRUE)),
    h = factor(sample(1:5, n, TRUE)),
    y = rnorm(n)
  )
  drmTMB(
    drm_formula(y ~ x + (1 | g), sigma ~ 1 + (1 | h)),
    family = gaussian(),
    data = dat
  )
}

test_that("predict(type = quantile) warns once and names mu and sigma groups (#1916)", {
  fit <- make_fit_1916_two()
  nd <- data.frame(x = c(0, 1))
  w <- testthat::capture_warnings(
    p <- predict(fit, newdata = nd, type = "quantile", prob = c(0.1, 0.9))
  )
  expect_length(w, 1L)
  expect_match(w, "grouping columns `g` and `h`", fixed = TRUE)
  expect_equal(dim(p), c(2L, 2L))
  expect_true(all(is.finite(p)))
  # The same single, aggregated warning when dpar selects the sigma part.
  w_sigma <- testthat::capture_warnings(
    predict(fit, newdata = nd, type = "quantile", dpar = "sigma")
  )
  expect_length(w_sigma, 1L)
  expect_match(w_sigma, "grouping columns `g` and `h`", fixed = TRUE)
})

test_that("predict(type = mean) names mu and sigma groups in one warning (#1916)", {
  fit <- make_fit_1916_two()
  w <- testthat::capture_warnings(
    predict(fit, newdata = data.frame(x = 0), type = "mean")
  )
  expect_length(w, 1L)
  expect_match(w, "grouping columns `g` and `h`", fixed = TRUE)
})

test_that("biv_gaussian quantile warning covers mu and sigma of the selected response (#1916)", {
  set.seed(331129)
  n <- 300L
  dat <- data.frame(
    x = rnorm(n),
    g = factor(sample(1:10, n, TRUE)),
    h = factor(sample(1:12, n, TRUE))
  )
  dat$y1 <- 0.3 * dat$x + rnorm(n)
  dat$y2 <- rnorm(n)
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + (1 | pm | g),
      mu2 = y2 ~ x + (1 | pm | g),
      sigma1 = ~ 1 + (1 | ps | h),
      sigma2 = ~ 1 + (1 | ps | h),
      rho12 = ~1
    ),
    family = biv_gaussian(),
    data = dat
  )
  # newdata has the mu group (g) but lacks the sigma group (h): the quantile of
  # response 1 depends on sigma1, so dpar = "mu1" must still report h, once.
  nd_no_h <- data.frame(x = c(0, 1), g = factor("1", levels = levels(dat$g)))
  for (dp in c("mu1", "sigma1", "mu2")) {
    w <- testthat::capture_warnings(
      p <- predict(fit, newdata = nd_no_h, dpar = dp, type = "quantile", prob = 0.5)
    )
    expect_length(w, 1L)
    expect_match(w, "grouping column `h`.", fixed = TRUE)
    expect_equal(dim(p), c(2L, 1L))
  }
  # Both groups missing: one warning naming both.
  w_both <- testthat::capture_warnings(
    predict(fit, newdata = data.frame(x = 0), dpar = "mu1", type = "quantile")
  )
  expect_length(w_both, 1L)
  expect_match(w_both, "grouping columns `g` and `h`", fixed = TRUE)
  # Both groups present: no warning.
  nd_full <- cbind(nd_no_h, h = factor("1", levels = levels(dat$h)))
  expect_no_warning(
    predict(fit, newdata = nd_full, dpar = "mu1", type = "quantile")
  )
  # A dpar that names no response still aborts, and newdata = NULL is silent.
  expect_error(
    predict(fit, newdata = nd_full, dpar = "rho12", type = "quantile"),
    "identify a response"
  )
  expect_no_warning(predict(fit, dpar = "mu1", type = "quantile"))
})
