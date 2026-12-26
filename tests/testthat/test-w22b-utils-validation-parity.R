test_that("name suggestions filter missing and empty choices before matching", {
  suggest <- drmTMB:::drm_suggest_closest_name
  choices <- c(NA_character_, "mu2", "", "mu1", "mu2", NA_character_)
  expect_identical(suggest("mu", choices), c("mu2", "mu1"))
  expect_identical(suggest("MU3", choices, cutoff = 1L), c("mu2", "mu1"))
  expect_identical(suggest("MU1", factor(choices), cutoff = 0), "mu1")
  expect_identical(suggest("2", c(NA_integer_, 2L, 2L)), "2")
  expect_null(suggest("a", c("", NA_character_)))
  expect_null(suggest("mu", NULL))
  expect_null(suggest("MU3", choices, cutoff = 0))
})

test_that("invalid cutoffs quietly disable both matching routes", {
  suggest <- drmTMB:::drm_suggest_closest_name
  for (cutoff in list(NULL, numeric(), c(1, 2), TRUE, "2", NA_real_,
                      NaN, Inf, -Inf, -1)) {
    expect_silent(expect_null(suggest("sig", "sigma", cutoff)))
    expect_silent(expect_null(suggest("sima", "sigma", cutoff)))
  }
})

test_that("the count guard accepts only positive whole counts in integer range", {
  count <- drmTMB:::drm_abort_unless_positive_finite_whole
  expect_identical(count(1), 1L)
  expect_identical(count(2L), 2L)
  expect_identical(count(.Machine$integer.max), .Machine$integer.max)
  for (bad in list(0, -1, 1.5, NA, NA_real_, Inf, NaN, numeric(), c(1, 2),
                   .Machine$integer.max + 1, TRUE, "2")) {
    expect_error(count(bad), "bad.*one positive whole number")
  }
  expect_error(count(0, arg = "draws"), "draws.*one positive whole number")
})

test_that("classed values cannot become counts through Julia coercion", {
  for (bad in list(
    as.Date("1970-01-03"),
    as.POSIXct("1970-01-01 00:00:02", tz = "UTC"),
    as.difftime(2, units = "secs"),
    structure(2L, class = "custom_count"),
    structure(TRUE, class = "custom_flag"),
    structure("2", class = "custom_text"),
    factor("2")
  )) {
    expect_error(drmTMB:::drm_abort_unless_positive_finite_whole(bad),
                 "bad.*one positive whole number")
    expect_error(drmTMB:::drm_julia_nsim(bad), "nsim.*one positive whole number")
  }
})

test_that("Julia nsim preserves scalar coercion and reports invalid counts", {
  nsim <- drmTMB:::drm_julia_nsim
  expect_identical(nsim(TRUE), 1L)
  expect_identical(nsim("2"), 2L)
  expect_identical(nsim(3), 3L)
  for (bad in list("", "   ", NA, NA_character_, FALSE, "0", "-1", "1.5",
                   c("1", "2"), "Inf", "NaN", "invalid")) {
    expect_silent(expect_error(nsim(bad), "nsim.*one positive whole number"))
  }
})

test_that("fitted names require exact matches and report only valid choices", {
  resolve <- drmTMB:::drm_resolve_fitted_dpar_name
  choices <- c(NA_character_, "", "mu", "sigma", "sigma")
  expect_identical(resolve("mu", choices), "mu")
  for (bad in list(NA_character_, "", "NA", c("mu", "sigma"))) {
    expect_error(resolve(bad, choices), class = "drmTMB_unknown_dpar")
  }
  err <- expect_error(resolve("sig", choices), class = "drmTMB_unknown_dpar")
  expect_match(conditionMessage(err), "Did you mean.*sigma")
  expect_false(grepl("NA", conditionMessage(err), fixed = TRUE))
  empty <- expect_error(
    drmTMB:::drm_abort_unknown_fitted_dpar("mu", c("", NA_character_)),
    class = "drmTMB_unknown_dpar"
  )
  expect_false(grepl("NA|Did you mean", conditionMessage(empty)))
})
