test_that("long zero-inflated count names point to the zi formula", {
  # Match DRModels.jl's test_bridge_zi.jl, including its NB2 aliases.
  for (name in c("zero_inflated_poisson", "zero_inflated_nbinom2",
                 "zero_inflated_negbinomial2", "ZERO_INFLATED_NEGATIVE_BINOMIAL_2")) {
    foreign <- stats::poisson()
    foreign$family <- name
    err <- expect_error(
      drm_eval_family_arg(quote(foreign), environment()),
      class = "drmTMB_foreign_inflation_family"
    )
    expect_match(conditionMessage(err), "zi ~", fixed = TRUE)
    expect_error(
      drm_eval_family_arg(quote(list(stats::gaussian(), foreign)), environment()),
      class = "drmTMB_foreign_inflation_family"
    )
  }
})

test_that("the long count spelling does not capture unrelated families", {
  for (name in c("zero_inflated_gaussian", "zero_inflated_poisson_extra", "zipf")) {
    expect_false(drm_foreign_zi_family_name(name))
  }
})
