# #1452: a fit whose optimizer reports success (code 0) but whose stored gradient
# is still large warns at fit time, with the size and the name of the largest
# gradient component. The rule is step 1 of convergence_status().

cars_short_stop <- function(...) {
  d <- datasets::cars
  d$dist <- d$dist * 1e4
  # User start values keep the fit in the original response units (no internal
  # rescaling, #1751), where the optimizer stops short.
  drmTMB(
    bf(dist ~ speed, sigma ~ speed),
    family = gaussian(),
    data = d,
    control = drm_control(
      logsigma_clamp = c(-30, 30),
      start = list("fixef:sigma:speed" = 0),
      ...
    )
  )
}

test_that("a short stop with code 0 warns and names the gradient (#1452)", {
  w <- expect_warning(
    fit <- cars_short_stop(),
    class = "drmTMB_gradient_not_small_warning"
  )
  # It is a convergence warning too, so code that muffles those covers it.
  expect_s3_class(w, "drmTMB_convergence_warning")
  expect_identical(fit$opt$convergence, 0L)
  expect_identical(convergence_status(fit), "not_converged")
  text <- conditionMessage(w)
  expect_match(text, "not_converged", fixed = TRUE)
  expect_match(text, fit$gradient_max_component, fixed = TRUE)
  expect_match(text, format(signif(max(abs(fit$gradient)), 3)), fixed = TRUE)
  expect_match(text, "standard errors", fixed = TRUE)
})

test_that("a fit at a stationary point does not warn (#1452)", {
  expect_no_warning(
    fit <- drmTMB(
      bf(dist ~ speed, sigma ~ speed), family = gaussian(), data = datasets::cars
    )
  )
  expect_identical(convergence_status(fit), "converged")
  expect_no_warning(drm_warn_if_gradient_not_small(fit))
})

test_that("a gradient that failed or is not finite warns; a failed optimizer does not warn twice (#1452)", {
  fit <- drmTMB(bf(dist ~ speed), data = datasets::cars, family = gaussian())
  failed <- fit
  failed$fixed_gradient_error <- "gradient evaluation failed"
  expect_warning(
    drm_warn_if_gradient_not_small(failed),
    "gradient evaluation failed",
    class = "drmTMB_gradient_not_small_warning"
  )
  not_finite <- fit
  not_finite$gradient[[1L]] <- NA_real_
  expect_warning(
    drm_warn_if_gradient_not_small(not_finite),
    "not finite",
    class = "drmTMB_gradient_not_small_warning"
  )
  # drm_warn_if_not_converged() already covers a non-zero optimizer code.
  not_finite$opt$convergence <- 1L
  expect_no_warning(drm_warn_if_gradient_not_small(not_finite))
})

test_that("bootstrap replicates do not repeat the gradient warning (#1452)", {
  fit <- suppressWarnings(cars_short_stop())
  repeated <- 0L
  withCallingHandlers(
    suppressMessages(confint(fit, method = "bootstrap", R = 3, seed = 1)),
    drmTMB_gradient_not_small_warning = function(w) {
      repeated <<- repeated + 1L
      invokeRestart("muffleWarning")
    },
    warning = function(w) invokeRestart("muffleWarning")
  )
  expect_identical(repeated, 0L)
})

# Review finding 5 on PR 1781: pin the statistic itself, not only that it is
# finite. For g = (a, a) and V below, V g = (5a, 2a) and SE = (2, 1).
test_that("the Newton step is in standard errors and cut at 1e-3 (#1452)", {
  dat <- data.frame(y = c(-2, -1, 0, 0, 1, 2))
  fit <- drmTMB(bf(y ~ 1, sigma ~ 1), data = dat)
  fit$convergence_covariance <- matrix(c(4, 1, 1, 1), 2L)

  fit$gradient <- rep(0.000396, 2L)
  expect_equal(convergence_info(fit)$max_gradient, 0.00099, tolerance = 1e-12)
  expect_identical(convergence_status(fit), "converged")

  fit$gradient <- rep(0.000404, 2L)
  expect_equal(convergence_info(fit)$max_gradient, 0.00101, tolerance = 1e-12)
  expect_identical(convergence_status(fit), "not_converged")
})

test_that("skipping Wald standard errors keeps the short-stop warning (#1452)", {
  full <- suppressWarnings(cars_short_stop())
  warnings <- list()
  slim <- withCallingHandlers(
    cars_short_stop(se = FALSE, keep_tmb_object = FALSE),
    drmTMB_gradient_not_small_warning = function(w) {
      warnings[[length(warnings) + 1L]] <<- conditionMessage(w)
      invokeRestart("muffleWarning")
    }
  )
  expect_length(warnings, 1L)
  if (length(warnings)) expect_match(warnings[[1L]], slim$gradient_max_component, fixed = TRUE)
  expect_identical(slim$opt$convergence, 0L)
  expect_identical(slim$opt$par, full$opt$par)
  expect_identical(slim$opt$objective, full$opt$objective)
  expect_identical(slim$gradient, full$gradient)
  expect_null(slim[["sdr"]])
  expect_null(slim[["obj"]])
  expect_null(slim[["convergence_covariance"]])
  expect_true(is.na(convergence_info(slim)$pd_hessian))
  expect_identical(convergence_status(slim), "not_converged")
  expect_false(is_converged(slim))
  expect_equal(convergence_info(slim)$max_gradient, convergence_info(full)$max_gradient)
  restored <- unserialize(serialize(slim, NULL))
  expect_identical(convergence_status(restored), "not_converged")
})

test_that("the diagnostic preserves the optimum and does not provide Wald inference", {
  f <- bf(dist ~ speed, sigma ~ speed)
  fit <- drmTMB(f, data = datasets::cars, control = drm_control(se = FALSE))
  full <- drmTMB(f, data = datasets::cars)
  expect_identical(fit$opt$par, full$opt$par)
  expect_identical(fit$opt$objective, full$opt$objective)
  expect_identical(fit$obj$env$last.par, fit$tmb_state$last.par)
  expect_identical(fit$obj$env$last.par.best, fit$tmb_state$last.par.best)
  expect_identical(fit$uncertainty$status, "skipped")
  expect_null(fit[["sdr"]])
  expect_null(fit[["convergence_covariance"]])
  expect_true(is_converged(fit))
  expect_false(is_converged(fit, include_hessian = TRUE))
  expect_equal(convergence_info(fit)$max_gradient, convergence_info(full)$max_gradient)
  expect_true(is.finite(convergence_info(fit)$max_gradient))
})

test_that("the skipped-SE diagnostic does not mix coordinate systems or fit types", {
  f <- bf(dist ~ speed, sigma ~ speed)
  d <- datasets::cars
  d$dist <- d$dist * 1e4
  rescaled <- drmTMB(f, data = d, control = drm_control(se = FALSE))
  expect_false(is.null(rescaled$model$rescale_y))
  expect_null(rescaled[["convergence_step_se"]])
  conditioned <- drmTMB(f, data = datasets::cars,
    control = drm_control(se = FALSE, condition_mu_fe = TRUE))
  expect_false(is.null(conditioned$model$condition_mu_fe))
  expect_null(conditioned[["convergence_step_se"]])
  mixed <- drmTMB(
    bf(weight ~ Time + (1 | Chick)), data = datasets::ChickWeight,
    control = drm_control(se = FALSE)
  )
  expect_null(mixed[["convergence_step_se"]])
  counts <- drmTMB(bf(dist ~ speed), data = datasets::cars,
    family = poisson(), control = drm_control(se = FALSE))
  expect_null(counts[["convergence_step_se"]])
})

test_that("the diagnostic leaves retained missing responses alone", {
  d <- datasets::cars
  d$dist[[12L]] <- NA_real_
  kept <- drmTMB(
    bf(dist ~ speed, sigma ~ speed), data = d,
    missing = miss_control(response = "include"),
    control = drm_control(se = FALSE)
  )
  expect_identical(kept$missing_data$counts$missing_response, 1L)
  expect_null(kept[["convergence_step_se"]])
})
