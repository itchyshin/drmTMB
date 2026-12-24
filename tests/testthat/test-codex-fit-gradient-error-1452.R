test_that("drm_fit_gradient records gradient evaluation errors", {
  obj <- list(gr = function(par) stop("gradient evaluation failed"))
  opt <- list(par = c(beta = 1))

  result <- drm_fit_gradient(obj, opt)

  expect_null(result$gradient)
  expect_identical(result$max_component, NA_character_)
  expect_identical(result$error, "gradient evaluation failed")
})

test_that("gradient evaluation errors are distinct from non-finite gradients", {
  obj <- list(gr = function(par) c(NA_real_, Inf))
  opt <- list(par = c(beta = 1, sigma = 2))

  result <- drm_fit_gradient(obj, opt)

  expect_identical(result$gradient, c(NA_real_, Inf))
  expect_identical(result$max_component, NA_character_)
  expect_null(result[["error"]])
})

test_that("successful gradient evaluation does not record an error", {
  obj <- list(gr = function(par) c(0.01, -0.25))
  opt <- list(par = c(beta = 1, sigma = 2))

  result <- drm_fit_gradient(obj, opt)

  expect_identical(result$gradient, c(beta = 0.01, sigma = -0.25))
  expect_null(result[["error"]])
})

test_that("recorded gradient errors survive removal or retention of TMB objects", {
  expected <- check_row(
    "fixed_gradient",
    "warning",
    NA_character_,
    "Could not evaluate TMB gradient: gradient evaluation failed"
  )
  for (obj in list(NULL, list(gr = function(par) 0))) {
    fit <- structure(
      list(
        obj = obj,
        opt = list(par = c(beta = 1)),
        fixed_gradient_error = "gradient evaluation failed"
      ),
      class = "drmTMB"
    )

    expect_identical(check_fixed_gradient(fit, 1e-3), expected)
    expect_identical(convergence_status(fit), "not_converged")
  }
})

test_that("legacy fits without a recorded gradient error retain the missing-object note", {
  legacy <- list(obj = NULL)
  current <- list(obj = NULL, fixed_gradient_error = NULL)

  expect_identical(
    check_fixed_gradient(legacy, 1e-3),
    check_fixed_gradient(current, 1e-3)
  )
})
