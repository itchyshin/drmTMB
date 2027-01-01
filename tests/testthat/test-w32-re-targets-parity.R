w32_slope_members <- function(x, expr = quote(1 + x | id)) {
  data <- data.frame(id = rep(1:2, each = 2L), x = x)
  terms <- list(parse_random_mu_term(expr, "mu"))
  re <- build_random_mu_structure(terms, data)
  drm_ordinary_sd_target_members(terms, re, "mu")
}

test_that("ordinary SD targets reject non-finite slope values", {
  for (bad in c(NA_real_, NaN, Inf, -Inf)) {
    expect_error(w32_slope_members(c(1, 2, bad, 4)), "x.*finite")
  }
})

test_that("an all-zero random slope cannot identify its SD", {
  expect_error(w32_slope_members(c(0, -0, 0, 0)), "x.*zero")
  expect_error(w32_slope_members(rep(0, 4), quote(0 + x | id)), "x.*zero")

  x <- c(0, -.Machine$double.xmin, 0, 0)
  members <- w32_slope_members(x)
  expect_identical(members[[1L]]$design_value, rep(1, 4))
  expect_identical(members[[2L]]$design_value, x)
  expect_identical(members[[2L]]$obs_group_index0, c(0L, 0L, 1L, 1L))
})
