mock_xfam_loglik_fit <- function(estimator = "ML", REML = FALSE) {
  structure(
    list(
      logLik = -42.5,
      df = 4L,
      nobs = 100L,
      estimator = estimator,
      REML = REML,
      opt = list(convergence = 1L),
      converged = FALSE,
      rho_latent = 0.25,
      bridge = list(convergence_status = "not_converged")
    ),
    class = c("drmTMB_julia_xfam", "drmTMB_julia")
  )
}

testthat::test_that("cross-family logLik warns once for a non-converged fit", {
  fit <- mock_xfam_loglik_fit()
  testthat::expect_identical(convergence_status(fit), "not_converged")
  warnings <- list()
  ll <- withCallingHandlers(
    stats::logLik(fit),
    warning = function(w) {
      warnings[[length(warnings) + 1L]] <<- w
      invokeRestart("muffleWarning")
    }
  )

  testthat::expect_length(warnings, 1L)
  testthat::expect_match(conditionMessage(warnings[[1L]]), "converg", ignore.case = TRUE)
  testthat::expect_s3_class(ll, "logLik")
  testthat::expect_identical(as.numeric(ll), fit$logLik)
  testthat::expect_identical(attr(ll, "df"), fit$df)
  testthat::expect_identical(attr(ll, "nobs"), fit$nobs)
  testthat::expect_identical(attr(ll, "estimator"), "ML")
  testthat::expect_null(attr(ll, "REML"))
})

testthat::test_that("cross-family logLik preserves restricted likelihood metadata", {
  fit <- mock_xfam_loglik_fit(estimator = "REML", REML = TRUE)
  ll <- suppressWarnings(stats::logLik(fit))

  testthat::expect_identical(attr(ll, "estimator"), "REML")
  testthat::expect_identical(attr(ll, "REML"), TRUE)
  testthat::expect_identical(ll, drm_loglik_object(fit))
})

testthat::test_that("stored cross-family likelihood does not repeat convergence warnings", {
  fit <- mock_xfam_loglik_fit(estimator = "REML", REML = TRUE)
  expected <- suppressWarnings(stats::logLik(fit))

  testthat::expect_silent(stored <- drm_stored_loglik(fit))
  testthat::expect_identical(stored, expected)

  # The cross-family class alone must also take the stored-value path.
  class(fit) <- "drmTMB_julia_xfam"
  testthat::expect_silent(stored <- drm_stored_loglik(fit))
  testthat::expect_identical(stored, expected)
})

testthat::test_that("cross-family likelihood supports legacy fits without estimator metadata", {
  fit <- mock_xfam_loglik_fit()
  fit$estimator <- NULL
  fit$REML <- NULL
  ll <- suppressWarnings(stats::logLik(fit))

  testthat::expect_s3_class(ll, "logLik")
  testthat::expect_identical(as.numeric(ll), fit$logLik)
  testthat::expect_identical(attr(ll, "df"), fit$df)
  testthat::expect_identical(attr(ll, "nobs"), fit$nobs)
  testthat::expect_null(attr(ll, "estimator"))
  testthat::expect_null(attr(ll, "REML"))
  testthat::expect_silent(stored <- drm_stored_loglik(fit))
  testthat::expect_identical(stored, ll)
})
