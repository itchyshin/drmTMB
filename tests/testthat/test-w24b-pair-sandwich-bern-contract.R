w24b_bb_stub <- function(status = "interior") {
  structure(
    list(
      components = list(pair_class = "bernoulli_bernoulli"),
      status = status
    ),
    class = "drm_pair_association"
  )
}

test_that("Bernoulli sandwich requires the association class and literal pair", {
  sandwich <- drmTMB:::drm_pair_bernoulli_bernoulli_sandwich
  stub <- w24b_bb_stub()
  expect_error(sandwich(NULL, NULL, unclass(stub)), "literal Bernoulli")
  stub$components$pair_class <- "gaussian_bernoulli"
  expect_error(sandwich(NULL, NULL, stub), "literal Bernoulli")
})

test_that("unresolved Bernoulli statuses stop before margin validation", {
  sandwich <- drmTMB:::drm_pair_bernoulli_bernoulli_sandwich
  statuses <- list(
    NULL, character(0), NA_character_, c("interior", "interior"),
    "failed", factor("interior")
  )
  for (status in statuses) {
    expect_identical(
      sandwich(NULL, NULL, w24b_bb_stub(status)),
      list(status = "unavailable", reason = "association_unresolved")
    )
  }
})

test_that("Bernoulli sandwich identifies each malformed control field", {
  sandwich <- drmTMB:::drm_pair_bernoulli_bernoulli_sandwich
  stub <- w24b_bb_stub()
  expect_error(sandwich(NULL, NULL, stub, 1), "control.*list")
  defaults <- drmTMB:::drm_pair_sandwich_control()
  for (field in names(defaults)) {
    for (bad in list(NULL, numeric(), -1, NA_real_, Inf, "1", TRUE, c(1, 2), matrix(1))) {
      control <- defaults
      control[[field]] <- bad
      expect_error(sandwich(NULL, NULL, stub, control), field)
    }
  }
  for (field in c("step", "rcond_min")) {
    control <- defaults
    control[[field]] <- 0
    expect_error(sandwich(NULL, NULL, stub, control), field)
  }
})

test_that("Bernoulli sandwich distinguishes empty designs and non-finite predictors", {
  # Include every joint outcome, with more concordant than discordant pairs.
  counts <- c(6L, 4L, 4L, 6L)
  data <- data.frame(
    y_l = rep(c(0L, 0L, 1L, 1L), counts),
    y_r = rep(c(0L, 1L, 0L, 1L), counts)
  )
  left <- drmTMB(bf(mu = y_l ~ 1), binomial(), data)
  right <- drmTMB(bf(mu = y_r ~ 1), binomial(), data)
  pair <- associate_pairs(left, right, kernel = latent_normal(), association = ~1)
  sandwich <- drmTMB:::drm_pair_bernoulli_bernoulli_sandwich
  expect_identical(sandwich(left, right, pair)$status, "ok")
  near <- pair
  near$status <- "near_boundary"
  expect_identical(sandwich(left, right, near)$status, "ok")

  empty <- pair
  empty$association_design$matrix <- pair$association_design$matrix[0, , drop = FALSE]
  control <- drmTMB:::drm_pair_sandwich_control()
  control$derivative_relative_tolerance <- 0
  control$derivative_absolute_tolerance <- 0
  control$symmetry_tolerance <- 0
  expect_identical(
    sandwich(left, right, empty, control),
    list(status = "unavailable", reason = "empty_design")
  )
  expect_identical(
    sandwich(left, right, empty),
    list(status = "unavailable", reason = "empty_design")
  )

  unavailable <- list(status = "unavailable", reason = "non_finite_linear_predictor")
  for (bad in c(NA_real_, NaN, Inf, -Inf)) {
    bad_left <- left
    bad_left$coefficients$mu[] <- bad
    expect_identical(sandwich(bad_left, right, pair), unavailable)

    bad_right <- right
    bad_right$coefficients$mu[] <- bad
    expect_identical(sandwich(left, bad_right, pair), unavailable)

    bad_pair <- pair
    bad_pair$association_coefficients[] <- bad
    expect_identical(sandwich(left, right, bad_pair), unavailable)
  }
})
