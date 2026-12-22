# Optimizer budget bookkeeping in R/check.R.

test_that("check_optimizer_name() surfaces the optimizer label", {
  fit <- list(optimizer_used = list(optimizer = "BFGS"))
  expect_equal(drmTMB:::check_optimizer_name(fit), "BFGS")
  default <- list(control = list())
  expect_equal(drmTMB:::check_optimizer_name(default), "nlminb")
})

test_that("optimizer_budget_reached() handles non-finite counts and limits", {
  expect_false(drmTMB:::optimizer_budget_reached(NA_real_, 50))
  expect_false(drmTMB:::optimizer_budget_reached(10, NA_real_))
})
