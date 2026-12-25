# #1535, ruling of 23 December 2026: an nbinom2 fit at the Poisson limit stays
# "boundary" with is_converged() FALSE, and the sigma coefficients named in
# boundary_params have no standard error and no Wald limits.

nb2_limit_intercept_fit <- function() {
  # Underdispersed counts: the variance is below the mean.
  set.seed(1535)
  dat <- data.frame(y = stats::rbinom(200, 10, 0.5), x = stats::rnorm(200))
  suppressWarnings(
    drmTMB(bf(y ~ x, sigma ~ 1), family = nbinom2(), data = dat)
  )
}

test_that("sigma ~ 1 at the Poisson limit has no SE and no Wald limits (#1535)", {
  fit <- nb2_limit_intercept_fit()
  expect_identical(convergence_status(fit), "boundary")
  expect_false(is_converged(fit))

  # The curvature is still stored; it is not reported as a standard error.
  at_sigma <- which(names(fit$opt$par) == "beta_sigma")
  expect_true(is.finite(fit$sdr$cov.fixed[at_sigma, at_sigma]))

  V <- vcov(fit)
  expect_true(all(is.na(V["sigma:(Intercept)", ])))
  expect_true(all(is.na(V[, "sigma:(Intercept)"])))
  expect_false(any(is.nan(V)))
  expect_true(is.na(vcov(fit, dpar = "sigma")))

  sm <- summary(fit)
  se <- stats::setNames(sm$coefficients$std_error, rownames(sm$coefficients))
  expect_true(is.na(se[["sigma:(Intercept)"]]))
  expect_true(all(is.na(sm$parameters$std_error[sm$parameters$parm == "sigma"])))

  # check_drm() says why the standard error is missing.
  check <- check_drm(fit)
  check <- check[check$check == "standard_errors_finite", ]
  expect_identical(as.character(check$status), "note")
  expect_match(check$message, "Poisson limit", fixed = TRUE)

  # The location standard errors are those of the Poisson fit.
  pois <- drmTMB(bf(y ~ x), family = poisson(), data = fit$data)
  expect_equal(
    unname(se[c("mu:(Intercept)", "mu:x")]),
    unname(sqrt(diag(vcov(pois)))),
    tolerance = 1e-4
  )

  expect_warning(
    ci <- stats::confint(fit, method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  row <- ci[ci$parm == "fixef:sigma:(Intercept)", ]
  expect_true(is.na(row$lower) && is.na(row$upper))
  expect_identical(row$conf.status, "wald_at_boundary")
  # The response-scale sigma is read from the same coefficient.
  row <- ci[ci$parm == "sigma", ]
  expect_true(is.na(row$lower) && is.na(row$upper))
  expect_identical(row$conf.status, "wald_unavailable")
  mu <- ci[startsWith(ci$parm, "fixef:mu:"), ]
  expect_true(all(is.finite(c(mu$lower, mu$upper))))
  expect_true(all(mu$conf.status == "wald"))

  pred <- predict_parameters(
    fit, newdata = data.frame(x = 0), dpar = c("mu", "sigma"), conf.int = TRUE
  )
  sigma_row <- pred[pred$dpar == "sigma", ]
  expect_true(all(is.na(unlist(sigma_row[c("std.error", "conf.low", "conf.high")]))))
  expect_true(is.finite(pred$std.error[pred$dpar == "mu"]))
})

test_that("a fit that stopped early at the limit is not sent to an empty table (#1535)", {
  # Unlimited, this fit takes 34 iterations; log sigma passes -8 after 24.
  dat <- nb2_limit_intercept_fit()$data
  fit <- suppressWarnings(
    drmTMB(
      bf(y ~ x, sigma ~ 1), family = nbinom2(), data = dat,
      control = drm_control(optimizer = list(iter.max = 28), newton_polish = FALSE)
    )
  )
  expect_identical(convergence_status(fit), "not_converged")
  expect_lt(coef(fit)$sigma[[1L]], -8)
  expect_identical(nrow(convergence_info(fit)$boundary_params), 0L)
  expect_true(is.na(vcov(fit, dpar = "sigma")))

  expect_warning(
    ci <- stats::confint(fit, method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  row <- ci[ci$parm == "fixef:sigma:(Intercept)", ]
  expect_true(is.na(row$lower) && is.na(row$upper))
  wrn <- tryCatch(
    stats::confint(fit, method = "wald"),
    drmTMB_wald_boundary_warning = function(w) {
      gsub("\\s+", " ", conditionMessage(w))
    }
  )
  expect_match(wrn, "?convergence_status", fixed = TRUE)
  expect_no_match(wrn, "boundary_params", fixed = TRUE)
})

test_that("only the sigma coefficients at the limit lose their SE (#1535)", {
  d <- datasets::InsectSprays
  fit <- suppressWarnings(
    drmTMB(bf(count ~ spray, sigma ~ spray), family = nbinom2(), data = d)
  )
  expect_identical(convergence_info(fit)$boundary_params$name, "sigma:sprayE")
  sm <- summary(fit)$coefficients
  expect_identical(rownames(sm)[is.na(sm$std_error)], "sigma:sprayE")

  ci <- suppressWarnings(stats::confint(fit, method = "wald"))
  no_limits <- is.na(ci$lower) & is.na(ci$upper)
  expect_identical(ci$parm[no_limits], "fixef:sigma:sprayE")
  expect_true(all(is.finite(c(ci$lower[!no_limits], ci$upper[!no_limits]))))

  # sigma is still determined for the other five sprays.
  sprays <- data.frame(spray = factor(levels(d$spray)))
  pred <- predict_parameters(
    fit, newdata = sprays, dpar = "sigma", conf.int = TRUE
  )
  expect_identical(is.na(pred$std.error), levels(d$spray) == "E")
  expect_identical(is.na(pred$conf.low), levels(d$spray) == "E")

  # Sum contrasts name every sigma coefficient; the prediction does not depend
  # on the coding.
  contrasts(d$spray) <- stats::contr.sum(6)
  fit_sum <- suppressWarnings(
    drmTMB(bf(count ~ spray, sigma ~ spray), family = nbinom2(), data = d)
  )
  sm_sum <- summary(fit_sum)$coefficients
  expect_true(all(is.na(sm_sum$std_error[startsWith(rownames(sm_sum), "sigma:")])))
  expect_true(all(is.finite(sm_sum$std_error[startsWith(rownames(sm_sum), "mu:")])))
  pred_sum <- predict_parameters(
    fit_sum, newdata = sprays, dpar = "sigma", conf.int = TRUE
  )
  expect_equal(pred_sum$std.error, pred$std.error, tolerance = 1e-4)
})

test_that("an overdispersed nbinom2 fit keeps every SE and limit (#1535 guard)", {
  set.seed(1535)
  x <- stats::rnorm(200)
  y <- stats::rnbinom(200, mu = exp(0.5 + 0.3 * x), size = 2)
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = nbinom2(), data = data.frame(y, x))
  expect_equal(unname(vcov(fit)), unname(fit$sdr$cov.fixed))
  expect_true(all(is.finite(summary(fit)$coefficients$std_error)))
  ci <- stats::confint(fit, method = "wald")
  expect_true(all(is.finite(c(ci$lower, ci$upper))))
})
