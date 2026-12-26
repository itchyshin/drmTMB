test_that("both formula accessors select mu or mu1 with its response", {
  uni <- bf(y ~ x, sigma ~ z)
  bi <- bf(mu1 = y1 ~ x1, mu2 = y2 ~ x2)
  for (extract in list(stats::formula, stats::as.formula)) {
    expect_equal(extract(uni), y ~ x, ignore_formula_env = TRUE)
    expect_equal(extract(bi), y1 ~ x1, ignore_formula_env = TRUE)
  }

  dat <- data.frame(y = 4:6, x = 1:3)
  expect_identical(stats::model.frame(formula(uni), data = dat)$x, dat$x)
})

test_that("both accessors resolve local variables where bf was called", {
  build <- function() {
    x <- 1:3
    y <- 4:6
    bf(y ~ x)
  }
  form <- build()
  for (out in list(formula(form), stats::as.formula(form))) {
    expect_identical(environment(out), form$env)
    frame <- stats::model.frame(out)
    expect_identical(frame$x, 1:3)
    expect_identical(frame$y, 4:6)
  }
})

test_that("an explicit environment changes lookup only for the returned formula", {
  form <- bf(y ~ x)
  original <- form$env
  custom_env <- list2env(list(x = 7:9, y = 10:12), parent = baseenv())
  out <- formula(form, env = custom_env)
  expect_identical(environment(out), custom_env)
  expect_identical(stats::model.frame(out)$x, 7:9)
  expect_identical(environment(stats::as.formula(form, env = custom_env)), custom_env)
  expect_identical(environment(formula(form, env = baseenv())), baseenv())
  expect_identical(environment(formula(form)), original)
})

test_that("formula rejects explicit non-environments including NULL", {
  form <- bf(y ~ x)
  for (bad in list(NULL, 1L, "global", list())) {
    expect_error(formula(form, env = bad), "env.*must be an environment",
                 class = "rlang_error")
  }
})

test_that("the primary location accessor rejects invalid objects and entries", {
  expect_error(drm_formula_primary_location_entry(y ~ x),
               "must inherit from class.*drm_formula", class = "rlang_error")
  form <- bf(y ~ x)
  for (bad in list(NULL, list(), "mu", 1L)) {
    form$entries <- bad
    expect_error(formula(form), "entries.*must be a non-empty list",
                 class = "rlang_error")
  }
})

test_that("every entry needs a scalar character dpar even after a valid mu", {
  form <- bf(y ~ x)
  invalid <- list(NULL, "mu", list(), list(dpar = NULL), list(dpar = 1L),
                  list(dpar = character()), list(dpar = c("mu", "mu1")),
                  list(dpar = NA_character_), list(dpar = ""),
                  list(dpar = matrix("mu")))
  for (bad in invalid) {
    form$entries[2L] <- list(bad)
    expect_error(formula(form), "Entry 2 must have a .*dpar",
                 class = "rlang_error")
  }
})

test_that("valid entries without mu or mu1 keep the location error", {
  form <- bf(y ~ x, sigma ~ z)
  form$entries <- form$entries[2L]
  expect_error(formula(form), "No location formula found", class = "rlang_error")
})
