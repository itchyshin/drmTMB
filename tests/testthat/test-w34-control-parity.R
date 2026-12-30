test_that("direct optim methods reject invalid iteration budgets before fitting", {
  invalid <- list(
    0L, -1L, 1.5, Inf, NaN, NA_integer_, .Machine$integer.max + 1,
    NULL, numeric(), c(1L, 2L), "10", TRUE
  )
  for (method in c("BFGS", "L-BFGS-B", "CG", "Nelder-Mead")) {
    for (budget in invalid) {
      expect_error(
        drm_control(optimizer_method = method, optimizer = list(maxit = budget)),
        "maxit.*positive whole number"
      )
    }
  }
})

test_that("direct optim methods preserve valid maxit overrides and defaults", {
  for (method in c("BFGS", "L-BFGS-B", "CG", "Nelder-Mead")) {
    expect_identical(drm_control(optimizer_method = method)$optimizer, list(maxit = 1000L))
    for (budget in list(1L, 25, .Machine$integer.max)) {
      options <- list(maxit = budget, trace = 0L)
      ctl <- drm_control(optimizer_method = method, optimizer = options)
      expect_identical(ctl$optimizer, options)
    }
  }
})
