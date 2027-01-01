test_that("temporal() records an intercept-only AR1 declaration", {
  form <- drm_formula(
    y ~ treatment + temporal(1 | id, time = occasion, structure = "ar1")
  )

  term <- form$entries[[1L]]$structured[[1L]]
  expect_equal(
    term[c("type", "dpar", "group", "time", "structure", "coef_names")],
    list(
      type = "temporal",
      dpar = "mu",
      group = "id",
      time = "occasion",
      structure = "ar1",
      coef_names = "(Intercept)"
    )
  )
  expect_null(term$covariance_label)
})

test_that("temporal() rejects unsupported declarations at parse time", {
  expect_error(
    drm_formula(y ~ temporal(1 + x | id, time = occasion, structure = "ar1")),
    "intercept-only"
  )
  expect_error(
    drm_formula(y ~ temporal(1 | block | id, time = occasion, structure = "ar1")),
    "covariance-block"
  )
  expect_error(
    drm_formula(y ~ temporal(1 | id, structure = "ar1")),
    "time"
  )
  expect_s3_class(
    drm_formula(y ~ temporal(1 | id, time = occasion, structure = "ou")),
    "drm_formula"
  )
})

test_that("temporal() defaults structure to ar1 when omitted (#2183)", {
  default_form <- bf(y ~ x + temporal(1 | id, time = occasion), sigma ~ 1)
  explicit_form <- bf(
    y ~ x + temporal(1 | id, time = occasion, structure = "ar1"),
    sigma ~ 1
  )

  expect_identical(
    default_form$entries[[1L]]$structured,
    explicit_form$entries[[1L]]$structured
  )
  expect_identical(
    default_form$entries[[1L]]$structured[[1L]]$structure,
    formals(temporal)$structure
  )
  expect_identical(
    default_form$entries[[1L]]$structured[[1L]]$structure,
    "ar1"
  )
})

test_that("temporal() rejects missing time, repeated args, and invalid structure (#2183)", {
  expect_error(
    bf(y ~ x + temporal(1 | id), sigma ~ 1),
    "time"
  )
  expect_error(
    bf(y ~ x + temporal(1 | id, structure = "ar1"), sigma ~ 1),
    "time"
  )
  expect_error(
    bf(y ~ x + temporal(1 | id, time = occasion, time = occasion2), sigma ~ 1),
    "time"
  )
  expect_error(
    bf(y ~ x + temporal(1 | id, time = occasion, extra = "ar1"), sigma ~ 1),
    "time"
  )
  expect_error(
    bf(
      y ~ x + temporal(1 | id, time = occasion, structure = "ar1", structure = "ou"),
      sigma ~ 1
    ),
    "cannot be repeated"
  )
  expect_error(
    bf(y ~ x + temporal(1 | id, time = occasion, structure = "arma"), sigma ~ 1),
    "must be"
  )
  expect_error(
    bf(y ~ x + temporal(1 | id, time = occasion, structure = ar1), sigma ~ 1),
    "must be"
  )
  expect_error(
    bf(y ~ x + temporal(1 | id, time = occasion, structure = NULL), sigma ~ 1),
    "must be"
  )
  expect_error(
    bf(y ~ x + temporal(1 | id, time = occasion, structure = NA_character_), sigma ~ 1),
    "must be"
  )
})
