# A grouping column that is also a fixed-effect predictor (`y ~ yr + (1 | yr)`)
# keeps its population-level predictions at new values (#1965, #2053). The
# refusal of unknown groups stays where the column is only a grouping variable.

group_predictor_data <- function() {
  set.seed(1)
  d <- data.frame(yr = rep(2001:2010, each = 12L), x = stats::rnorm(120L))
  d$y1 <- 1 + 0.5 * d$x + 0.03 * (d$yr - 2005) +
    stats::rnorm(10L, sd = 0.4)[d$yr - 2000L] + stats::rnorm(120L)
  d$y2 <- d$x + stats::rnorm(10L, sd = 0.4)[d$yr - 2000L] + stats::rnorm(120L)
  d$f <- factor(d$yr)
  d
}

group_predictor_fit <- function(formula, ...) {
  suppressWarnings(drmTMB(
    formula, data = group_predictor_data(),
    control = drm_control(se = FALSE), ...
  ))
}

fixed_line <- function(fit, dpar, x, yr) {
  b <- fit$coefficients[[dpar]]
  unname(b[["(Intercept)"]] + b[["x"]] * x + b[["yr"]] * yr)
}

test_that("a numeric group that the fixed part uses is predicted at new values", {
  fit <- group_predictor_fit(bf(y1 ~ x + yr + (1 | yr), sigma ~ 1))
  nd <- data.frame(x = 0, yr = c(2005.5, 2012))
  expected <- fixed_line(fit, "mu", 0, nd$yr)
  expect_equal(unname(predict(fit, newdata = nd)), expected)
  expect_equal(unname(predict(fit, newdata = nd, type = "mean")), expected)
  expect_equal(
    as.numeric(predict(fit, newdata = nd, type = "quantile", prob = 0.5)),
    expected
  )

  grid <- prediction_grid(fit, focal = "x", at = list(x = c(0, 1)))
  expect_equal(grid$yr, rep(mean(2001:2010), 2L))
  pred <- predict_parameters(fit, newdata = grid)
  expect_equal(
    pred$estimate[pred$dpar == "mu"], fixed_line(fit, "mu", grid$x, grid$yr)
  )
  skip_if_not_installed("ggplot2")
  expect_s3_class(plot_parameter_surface(pred, x = "x", dpar = "mu"), "ggplot")
})

test_that("one grid serves a parameter that only groups by the column", {
  mu_uses <- group_predictor_fit(bf(y1 ~ x + yr, sigma ~ x + (1 | yr)))
  sigma_uses <- group_predictor_fit(bf(y1 ~ x + (1 | yr), sigma ~ yr))
  for (fit in list(mu_uses, sigma_uses)) {
    grid <- prediction_grid(fit, focal = "x", at = list(x = c(0, 1)))
    expect_no_error(pred <- predict_parameters(fit, newdata = grid))
    expect_true(all(is.finite(pred$estimate)))
  }
  expect_error(
    predict(mu_uses, newdata = data.frame(x = 0, yr = NA_real_), dpar = "sigma"),
    class = "drmTMB_newdata_group_level"
  )
})

test_that("bivariate and relmat() fits follow the same rule", {
  biv <- group_predictor_fit(
    bf(
      mu1 = y1 ~ x + yr + (1 | p | yr), mu2 = y2 ~ x + (1 | p | yr),
      sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1
    ),
    family = biv_gaussian()
  )
  nd <- data.frame(x = 0, yr = 2012)
  expect_equal(
    unname(predict(biv, newdata = nd, dpar = "mu1")),
    fixed_line(biv, "mu1", 0, 2012)
  )
  expect_no_error(predict_parameters(biv, newdata = nd))

  A <- 0.8 * diag(10L) + 0.2
  dimnames(A) <- list(2001:2010, 2001:2010)
  both <- group_predictor_fit(bf(y1 ~ x + yr + relmat(1 | yr, K = A), sigma ~ 1))
  expect_equal(
    unname(predict(both, newdata = nd)), fixed_line(both, "mu", 0, 2012)
  )
  only <- group_predictor_fit(bf(y1 ~ x + relmat(1 | yr, K = A), sigma ~ 1))
  expect_error(
    predict(only, newdata = nd), class = "drmTMB_newdata_group_level"
  )
})

test_that("a column that is only a grouping variable is still refused", {
  nd <- data.frame(x = 0, yr = 2012, f = "2012")
  only <- group_predictor_fit(bf(y1 ~ x + (1 | yr), sigma ~ x + (1 | yr)))
  for (dpar in c("mu", "sigma")) {
    expect_error(
      predict(only, newdata = nd, dpar = dpar),
      class = "drmTMB_newdata_group_level"
    )
  }
  # Factor levels: the fixed part of `sigma` refuses an unknown level itself,
  # and does not lift the refusal for `mu`.
  sigma_f <- group_predictor_fit(bf(y1 ~ x + (1 | f), sigma ~ f))
  expect_error(
    predict(sigma_f, newdata = nd, dpar = "mu"),
    class = "drmTMB_newdata_group_level"
  )
  expect_error(
    predict(sigma_f, newdata = nd, dpar = "sigma"), "unknown factor level"
  )
  # The rule follows the type of the column in the fit, not in `newdata`, and
  # a number that `sigma` reads only through factor() is a level too.
  expect_error(
    predict(sigma_f, newdata = data.frame(x = 0, f = 2012), dpar = "mu"),
    class = "drmTMB_newdata_group_level"
  )
  sigma_factor <- group_predictor_fit(bf(y1 ~ x + (1 | yr), sigma ~ factor(yr)))
  expect_error(
    predict(sigma_factor, newdata = nd, dpar = "mu"),
    class = "drmTMB_newdata_group_level"
  )
})
