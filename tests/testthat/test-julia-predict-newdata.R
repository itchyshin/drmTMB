# Population-level newdata prediction for `engine = "julia"` fits.
#
# A Julia-engine fit stores everything a fixed-effect prediction needs on the R
# side: the parsed formula (`object$formula$entries`), the fixed-effect
# coefficient blocks (`object$coefficients[[dpar]]`, on the link scale), the
# original training `data`, and the `family` (its inverse link). So
# `predict(object, newdata = ...)` builds the mean-model design matrix from
# `newdata` -- reconstructing the model terms from the training data so factor
# contrasts and column ordering match -- and returns `X %*% beta` (`type =
# "link"`) or its inverse-link image (`type = "response"`). NO Julia is touched.
#
# Group-level random effects (phylo / spatial / study) are POPULATION-LEVEL
# (held at zero): the structured marker is stripped from the right-hand side
# before the design is built. The grouping column may be left out of `newdata`;
# when it is there it must hold fitted levels (DRModels.jl#1564). These tests
# construct the fit object by hand -- only the fields `predict()` reads -- so
# they run with no JuliaCall / DRM.jl engine present.

# Hand-build a minimal `drmTMB_julia` object carrying exactly the fields
# `predict.drmTMB_julia()` consumes for a univariate fit.
make_julia_fit <- function(formula, family, data, coef_blocks, fitted) {
  structure(
    list(
      formula = formula,
      family = family,
      data = data,
      coefficients = coef_blocks,
      fitted = fitted,
      engine = "julia"
    ),
    class = "drmTMB_julia"
  )
}

test_that("predict(newdata) on a Poisson phylo Julia fit is finite, right length", {
  set.seed(20260610L)
  n <- 24L
  train <- data.frame(
    y = stats::rpois(n, lambda = 3),
    x = stats::rnorm(n),
    species = paste0("sp", seq_len(n))
  )
  beta <- c("(Intercept)" = 0.8, x = 0.5)
  fit <- make_julia_fit(
    formula = drmTMB::bf(y ~ x + phylo(1 | species, tree = tree)),
    family = stats::poisson(),
    data = train,
    coef_blocks = list(mu = beta),
    fitted = exp(beta[["(Intercept)"]] + beta[["x"]] * train$x)
  )

  nd <- data.frame(
    x = c(-1.5, 0, 1.5),
    species = c("sp1", "sp2", "sp3")
  )

  link <- predict(fit, newdata = nd, type = "link")
  resp <- predict(fit, newdata = nd, type = "response")

  expect_length(link, nrow(nd))
  expect_length(resp, nrow(nd))
  expect_true(all(is.finite(link)))
  expect_true(all(is.finite(resp)))

  # Population level: structured phylo term dropped, RE = 0, so the linear
  # predictor is exactly the fixed-effect design.
  expect_equal(link, unname(beta[["(Intercept)"]] + beta[["x"]] * nd$x))
  # Link and response are consistent through the log inverse link.
  expect_equal(resp, exp(link))
  expect_true(all(resp > 0))
})

test_that("predict(newdata) default dpar and type are mu + response", {
  train <- data.frame(y = stats::rpois(10L, 2), x = stats::rnorm(10L),
                      species = paste0("s", 1:10))
  beta <- c("(Intercept)" = 0.3, x = -0.4)
  fit <- make_julia_fit(
    formula = drmTMB::bf(y ~ x + phylo(1 | species, tree = tree)),
    family = stats::poisson(),
    data = train,
    coef_blocks = list(mu = beta),
    fitted = exp(beta[["(Intercept)"]] + beta[["x"]] * train$x)
  )
  nd <- data.frame(x = c(0, 1), species = c("s1", "s2"))

  default <- predict(fit, newdata = nd)
  explicit <- predict(fit, newdata = nd, dpar = "mu", type = "response")
  expect_equal(default, explicit)
})

test_that("predict(newdata) inverts the Gaussian identity link", {
  train <- data.frame(y = stats::rnorm(15L), x = stats::rnorm(15L))
  beta <- c("(Intercept)" = 1.2, x = 0.7)
  fit <- make_julia_fit(
    formula = drmTMB::bf(y ~ x, sigma ~ 1),
    family = stats::gaussian(),
    data = train,
    coef_blocks = list(mu = beta, sigma = c("(Intercept)" = -0.5)),
    fitted = beta[["(Intercept)"]] + beta[["x"]] * train$x
  )
  nd <- data.frame(x = c(-2, 0, 2))

  link <- predict(fit, newdata = nd, type = "link")
  resp <- predict(fit, newdata = nd, type = "response")
  # Identity link: response == link, both equal the fixed-effect predictor.
  expect_equal(link, resp)
  expect_equal(resp, unname(beta[["(Intercept)"]] + beta[["x"]] * nd$x))
})

test_that("predict(newdata) honours factor contrasts from the training data", {
  train <- data.frame(
    y = stats::rpois(12L, 2),
    g = factor(rep(c("a", "b", "c"), each = 4L)),
    species = paste0("sp", 1:12)
  )
  # Coefficients keyed exactly as model.matrix names the dummy columns.
  beta <- c("(Intercept)" = 0.5, gb = 0.3, gc = -0.2)
  fit <- make_julia_fit(
    formula = drmTMB::bf(y ~ g + phylo(1 | species, tree = tree)),
    family = stats::poisson(),
    data = train,
    coef_blocks = list(mu = beta),
    fitted = rep(NA_real_, 12L)
  )
  # newdata with only a subset of levels still maps to the trained contrasts.
  nd <- data.frame(g = factor(c("a", "c"), levels = c("a", "b", "c")),
                  species = c("sp1", "sp2"))

  link <- predict(fit, newdata = nd, type = "link")
  expect_length(link, 2L)
  # a -> intercept; c -> intercept + gc.
  expect_equal(link, unname(c(beta[["(Intercept)"]],
                              beta[["(Intercept)"]] + beta[["gc"]])))
})

test_that("predict(newdata) supports Gaussian sigma on its log link", {
  train <- data.frame(y = stats::rnorm(8L), x = stats::rnorm(8L))
  fit <- make_julia_fit(
    formula = drmTMB::bf(y ~ x, sigma ~ x),
    family = stats::gaussian(),
    data = train,
    coef_blocks = list(mu = c("(Intercept)" = 0, x = 1),
                      sigma = c("(Intercept)" = 0, x = 0.1)),
    fitted = train$x
  )
  expect_equal(
    predict(fit, newdata = data.frame(x = 0), dpar = "sigma", type = "link"),
    0
  )
  expect_equal(
    predict(fit, newdata = data.frame(x = 0), dpar = "sigma", type = "response"),
    1
  )
})

test_that("predict(newdata) flags a design/coefficient mismatch", {
  train <- data.frame(y = stats::rpois(10L, 2), x = stats::rnorm(10L),
                      species = paste0("s", 1:10))
  fit <- make_julia_fit(
    formula = drmTMB::bf(y ~ x + phylo(1 | species, tree = tree)),
    family = stats::poisson(),
    data = train,
    coef_blocks = list(mu = c("(Intercept)" = 0.8, x = 0.5)),
    fitted = rep(NA_real_, 10L)
  )
  # newdata missing the `x` predictor cannot build the fitted design.
  expect_error(
    predict(fit, newdata = data.frame(z = c(1, 2))),
    "newdata|object 'x' not found",
    class = NULL
  )
})


test_that("predict(newdata) aligns factor and interaction coefficient names (user-journey snag)", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  skip_if_not(dir.exists(drm_test_drmjl_path()), "DRM.jl engine path not available")
  # The 2026-08-28 user-journey sweep: fits matched the native engine to 1e-8,
  # but predict(newdata) failed on FACTOR covariates and `x * z` interactions
  # because Julia's StatsModels names coefficients "g: b" / "x & z" where R's
  # model.matrix says "gb" / "x:z" -- the alignment intersect found nothing.
  set.seed(1)
  n <- 120
  d <- data.frame(y = rnorm(n), x = rnorm(n), z = rnorm(n),
                  g = factor(sample(letters[1:4], n, TRUE)))
  d$y <- 0.4 + 0.6 * d$x + 0.3 * (as.integer(d$g) - 2.5) + rnorm(n, 0, 0.4)

  f1 <- drmTMB(bf(y ~ x + g, sigma ~ 1), family = gaussian(), data = d,
               engine = "julia")
  nd1 <- data.frame(x = c(0, 1), g = factor(c("b", "c"), levels = levels(d$g)))
  p1 <- predict(f1, newdata = nd1)
  expect_length(p1, 2L)
  expect_true(all(is.finite(p1)))
  # Against the native engine on the same newdata: same model, same numbers.
  f1t <- drmTMB(bf(y ~ x + g, sigma ~ 1), family = gaussian(), data = d)
  expect_equal(as.numeric(p1), as.numeric(predict(f1t, newdata = nd1)),
               tolerance = 1e-5)

  f2 <- drmTMB(bf(y ~ x * z, sigma ~ 1), family = gaussian(), data = d,
               engine = "julia")
  nd2 <- data.frame(x = c(1, -1), z = c(1, 2))
  p2 <- predict(f2, newdata = nd2)
  expect_length(p2, 2L)
  f2t <- drmTMB(bf(y ~ x * z, sigma ~ 1), family = gaussian(), data = d)
  expect_equal(as.numeric(p2), as.numeric(predict(f2t, newdata = nd2)),
               tolerance = 1e-5)
})

# --- unknown and missing group levels (DRModels.jl#1564) ---------------------

group_level_error <- "drmTMB_newdata_group_level"

ordinary_group_fit <- function(g) {
  make_julia_fit(
    formula = drmTMB::bf(y ~ x + (1 | g), sigma ~ 1),
    family = stats::gaussian(),
    data = data.frame(y = c(1, 2, 0, 1), x = c(0, 1, -1, 2), g = g),
    coef_blocks = list(
      mu = c("(Intercept)" = 0.5, x = 2), sigma = c("(Intercept)" = -0.3)
    ),
    fitted = rep(0, 4L)
  )
}

test_that("predict(newdata) refuses an unknown or missing group level", {
  for (g in list(c("b", "a", "b", "a"), factor(c("b", "a", "b", "a")))) {
    fit <- ordinary_group_fit(g)
    err <- expect_error(
      predict(fit, newdata = data.frame(x = 1, g = "NEW")),
      class = group_level_error
    )
    expect_match(conditionMessage(err), "Unknown level: \"NEW\"", fixed = TRUE)
    expect_match(conditionMessage(err), "random-effect grouping column")
    expect_error(
      predict(fit, newdata = data.frame(x = c(1, 1), g = c("a", NA))),
      "missing values for random-effect grouping column",
      class = group_level_error
    )
    # A fitted level and no column at all give the same population value.
    expect_equal(predict(fit, newdata = data.frame(x = 1, g = "a")), 2.5)
    expect_equal(predict(fit, newdata = data.frame(x = 1)), 2.5)
  }
})

test_that("only observed levels count, and numeric ids are compared as ids", {
  fit <- ordinary_group_fit(factor(c("a", "b", "a", "b"), levels = c("a", "b", "c")))
  expect_error(
    predict(fit, newdata = data.frame(x = 1, g = factor("c", levels = c("a", "b", "c")))),
    class = group_level_error
  )
  fit <- ordinary_group_fit(c(1, 100000, 1, 100000))
  expect_equal(predict(fit, newdata = data.frame(x = 1, g = 100000L)), 2.5)
  expect_error(
    predict(fit, newdata = data.frame(x = 1, g = 5)),
    "Fitted levels: \"1\" and \"100000\"",
    class = group_level_error
  )
})

test_that("date and date-time grouping columns are checked by their labels", {
  days <- as.Date("2026-05-01") + c(0, 1, 0, 1)
  times <- as.POSIXct("2026-05-01 06:30:00", tz = "UTC") + c(0, 3600, 0, 3600)
  for (g in list(days, times)) {
    fit <- ordinary_group_fit(g)
    new <- data.frame(x = 1, g = g[[1L]])
    expect_equal(predict(fit, newdata = new), 2.5)
    expect_equal(predict(fit, newdata = data.frame(x = 1)), 2.5)
    expect_equal(predict(fit, newdata = fit$data), c(0.5, 2.5, -1.5, 4.5))
    expect_no_error(predict(fit, newdata = new, type = "quantile"))
    expect_no_error(predict_parameters(fit, newdata = new))
    new$g <- g[[1L]] + 7
    err <- expect_error(predict(fit, newdata = new), class = group_level_error)
    expect_match(conditionMessage(err), as.character(new$g), fixed = TRUE)
  }
})

test_that("only the grouping terms of the requested dpar are checked", {
  fit <- ordinary_group_fit(c("a", "b", "a", "b"))
  nd <- data.frame(x = 1, g = "NEW")
  expect_equal(predict(fit, newdata = nd, dpar = "sigma"), exp(-0.3))

  fit$formula <- drmTMB::bf(y ~ x, sigma ~ 1 + (1 | g))
  expect_equal(predict(fit, newdata = nd, dpar = "mu"), 2.5)
  expect_error(
    predict(fit, newdata = nd, dpar = "sigma"), class = group_level_error
  )
})

test_that("a grouping column that is also a predictor may take new values", {
  fit <- make_julia_fit(
    formula = drmTMB::bf(y ~ yr + (1 | yr), sigma ~ 1 + (1 | yr)),
    family = stats::gaussian(),
    data = data.frame(y = c(1, 2, 0, 1), yr = c(1, 2, 3, 4)),
    coef_blocks = list(
      mu = c("(Intercept)" = 0.5, yr = 2), sigma = c("(Intercept)" = -0.3)
    ),
    fitted = rep(0, 4L)
  )
  nd <- data.frame(yr = c(2.5, 9))
  expect_equal(predict(fit, newdata = nd), c(5.5, 18.5))
  # One grid serves both parameters: `mu` uses `yr` as a number.
  expect_equal(predict(fit, newdata = nd, dpar = "sigma"), rep(exp(-0.3), 2L))
  # A missing value is not a covariate value for `sigma`.
  expect_error(
    predict(fit, newdata = data.frame(yr = NA_real_), dpar = "sigma"),
    class = group_level_error
  )
})

test_that("structured grouping columns follow the same rule", {
  data <- data.frame(
    y = c(1, 2, 0, 1), x = c(0, 1, -1, 2),
    a = c("a1", "a2", "a1", "a2"), b = c("b1", "b1", "b2", "b2")
  )
  formulas <- list(
    phylogenetic = drmTMB::bf(y ~ x + phylo(1 | a, tree = tree)),
    spatial = drmTMB::bf(y ~ x + spatial(1 | a, coords = coords)),
    animal = drmTMB::bf(y ~ x + animal(1 | a, A = A)),
    relmat = drmTMB::bf(y ~ x + relmat(1 | a, K = K)),
    phylo_interaction = drmTMB::bf(
      y ~ x + phylo_interaction(1 | a:b, tree1 = tree1, tree2 = tree2)
    )
  )
  for (kind in names(formulas)) {
    fit <- make_julia_fit(
      formulas[[kind]], stats::poisson(), data,
      list(mu = c("(Intercept)" = 0.5, x = 2)), rep(1, 4L)
    )
    expect_error(
      predict(fit, newdata = data.frame(x = 1, a = "NEW")),
      paste(kind, "grouping column"),
      class = group_level_error
    )
    expect_equal(predict(fit, newdata = data.frame(x = 1, a = "a2")), exp(2.5))
    expect_equal(predict(fit, newdata = data.frame(x = 1)), exp(2.5))
  }
  # The second partner of an interaction is checked too (last fit in the loop).
  expect_error(
    predict(fit, newdata = data.frame(x = 1, a = "a1", b = "NEW")),
    class = group_level_error
  )
})

test_that("labelled bivariate blocks, quantiles and tables follow the rule", {
  biv <- make_julia_fit(
    formula = drmTMB::bf(
      mu1 = y1 ~ x + (1 | p | g), mu2 = y2 ~ x + (1 | p | g),
      sigma1 = ~1, sigma2 = ~1, rho12 = ~1
    ),
    family = drmTMB::biv_gaussian(),
    data = data.frame(y1 = 1:4, y2 = 4:1, x = 1:4, g = c("a", "b", "a", "b")),
    coef_blocks = list(
      mu1 = c("(Intercept)" = 0.5, x = 2), mu2 = c("(Intercept)" = 0, x = 1),
      sigma1 = c("(Intercept)" = 0), sigma2 = c("(Intercept)" = 0),
      rho12 = c("(Intercept)" = 0)
    ),
    fitted = NULL
  )
  nd <- data.frame(x = 1, g = "NEW")
  for (dpar in c("mu1", "mu2")) {
    expect_error(predict(biv, newdata = nd, dpar = dpar), class = group_level_error)
  }
  expect_equal(predict(biv, newdata = nd, dpar = "sigma1"), 1)

  fit <- ordinary_group_fit(c("a", "b", "a", "b"))
  expect_error(
    predict(fit, newdata = nd, type = "quantile"), class = group_level_error
  )
  expect_error(
    predict_parameters(fit, newdata = nd), class = group_level_error
  )
})

test_that("an sd(g) fit can be predicted for a new group by leaving g out", {
  fit <- make_julia_fit(
    formula = drmTMB::bf(y ~ x + (1 | g), sigma ~ 1, sd(g) ~ z),
    family = stats::gaussian(),
    data = data.frame(
      y = c(1, 2, 0, 1), x = c(0, 1, -1, 2), z = c(-1, 1, -1, 1),
      g = c("a", "b", "a", "b")
    ),
    coef_blocks = list(
      mu = c("(Intercept)" = 0.5, x = 2), sigma = c("(Intercept)" = -0.3),
      sd = c("(Intercept)" = 0.1, z = 0.4)
    ),
    fitted = rep(0, 4L)
  )
  # Rows without a group are separate groups, so `z` may differ between them.
  nd <- data.frame(x = c(1, 1, 0), z = c(0, 1, 0))
  sd_link <- c(0.1, 0.5, 0.1)
  expect_equal(
    unname(predict(fit, newdata = nd, dpar = "sd(g)", type = "link")), sd_link
  )
  expect_equal(
    unname(predict(fit, newdata = nd, dpar = "sd(g)")), exp(sd_link)
  )
  table <- predict_parameters(fit, newdata = nd)
  expect_equal(
    table$estimate[table$dpar == "sd(g)"], exp(sd_link)
  )
  expect_equal(table$estimate[table$dpar == "mu"], c(2.5, 2.5, 0.5))
  # The SD predictor itself is still needed.
  expect_error(
    predict(fit, newdata = nd["x"], dpar = "sd(g)"),
    "missing required predictor"
  )

  # The SD depends only on its predictors, so a new label is still accepted
  # there; the default table also asks for `mu`, which refuses it.
  nd$g <- c("NEW1", "NEW2", "NEW3")
  expect_equal(
    unname(predict(fit, newdata = nd, dpar = "sd(g)")), exp(sd_link)
  )
  expect_error(predict_parameters(fit, newdata = nd), class = group_level_error)
})
