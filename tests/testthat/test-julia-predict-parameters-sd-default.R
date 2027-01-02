# Static (no Julia): the default parameter selection of a Julia-engine fit.
# Two or more SD formulas are stored under private `sdtarget_<hex>` blocks,
# which predict() cannot resolve (#2300).

test_that("default Julia-engine dpars use public selectors for several SD formulas", {
  formula <- bf(y ~ x + (1 | h) + (1 | g), sd(g) ~ z, sd(h) ~ w)
  block <- function(lhs) {
    drm_julia_sd_target_block(parse_sd_lhs(lhs), disambiguate = TRUE)
  }
  keys <- c("mu", block(quote(sd(h))), block(quote(sd(g))))
  expect_true(all(startsWith(keys[-1L], "sdtarget_")))
  fit <- list(
    formula = formula,
    coefficients = stats::setNames(list(1, 2, 3), keys)
  )

  expect_setequal(
    drm_julia_predict_parameters_dpars(fit),
    c("mu", "sd(g)", "sd(h)")
  )
})
