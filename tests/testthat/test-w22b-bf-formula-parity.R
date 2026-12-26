test_that("both constructors reject empty and missing arguments by position", {
  expect_error(bf(), "requires at least one formula")
  expect_error(drm_formula(, sigma ~ z), "argument 1 is missing")
  expect_error(bf(y ~ x, , sigma ~ z), "argument 2 is missing")
  expect_error(drm_formula(y ~ x, ), "argument 2 is missing")
  expect_error(bf(y ~ x, sigma = ), "argument 2 is missing")
})

test_that("duplicate explicit names are rejected even for location formulas", {
  expect_error(drm_formula(sigma = ~ x, sigma = ~ z), "Duplicate parameter.*sigma")
  expect_error(bf(y ~ x, sigma = ~ x, sigma = ~ z), "at most one formula")
  expect_error(bf(mu = y ~ x, sigma ~ 1, mu = z ~ x), "Duplicate parameter.*mu")

  # Mixed syntax still goes through the parser's parameter check.
  expect_error(bf(y ~ x, sigma ~ x, sigma = ~ z), "at most one formula")
  expect_identical(bf(y1 ~ x, y2 ~ z)$names, c("", ""))
})

test_that("bf preserves literal calls, formula symbols and caller scope", {
  scale_formula <- ~ z
  f <- bf(y ~ x, sigma = scale_formula)
  expect_identical(bf, drm_formula)
  expect_s3_class(f, "drm_formula")
  expect_identical(f$env, environment())
  expect_identical(f$calls, list(quote(y ~ x), sigma = quote(~ z)))
  expect_identical(f$names, c("", "sigma"))
  expect_s3_class(f$entries, "drm_formula_entries")
  expect_identical(f$entries[[1L]]$dpar, "mu")
  expect_identical(f$entries[[1L]]$response, "y")
  expect_identical(f$entries[[2L]]$dpar, "sigma")
  expect_true(is.na(f$entries[[2L]]$response))

  bad <- 1
  expect_error(drm_formula(bad), "must be a formula")
  expect_error(bf(y + x), "inputs must be formulas")
})

test_that("formula environments are taken from the object when available", {
  fallback <- new.env()
  scope <- new.env()
  plain <- stats::as.formula("y ~ x", env = scope)
  f <- drm_formula(plain)
  expect_identical(drm_formula_env(f, fallback), environment())
  expect_identical(drm_formula_env(list(env = scope), fallback), scope)
  expect_identical(drm_formula_env(plain, fallback), scope)

  attr(plain, ".Environment") <- NULL
  f$env <- NULL
  for (input in list(f, plain, list(env = 1), list(), NULL, 1, "y ~ x",
                     quote(y ~ x), quote(y))) {
    expect_identical(drm_formula_env(input, fallback), fallback)
  }
})

test_that("printing preserves valid labels and skips absent or NA names", {
  f <- bf(mu = y ~ x, sigma = ~ z)
  printed <- function(x) {
    lines <- capture.output(result <- withVisible(print(x)))
    expect_false(result$visible)
    expect_identical(result$value, x)
    paste(lines, collapse = "\n")
  }

  full <- printed(f)
  expect_match(full, "<drm_formula>", fixed = TRUE)
  expect_match(full, "mu = y ~ x", fixed = TRUE)
  expect_match(full, "sigma = ~z", fixed = TRUE)

  f$names <- "mu"
  short <- printed(f)
  expect_match(short, "mu = y ~ x", fixed = TRUE)
  expect_match(short, "~z", fixed = TRUE)
  expect_false(grepl("sigma =|NA =", short))

  f$names <- c("mu", NA_character_)
  expect_identical(printed(f), short)
  f$names <- NULL
  bare <- printed(f)
  expect_match(bare, "y ~ x", fixed = TRUE)
  expect_match(bare, "~z", fixed = TRUE)
  expect_false(grepl("=", bare, fixed = TRUE))
})
