# tests/testthat/test-julia-student-sd-fitted-1757.R
# Pure R bridge fixtures: no Julia executable or fitted model is required.

julia_student_fixture_1757 <- function(random = TRUE, sd_model = TRUE) {
  entries <- list(
    list(
      dpar = "mu",
      response = "y",
      lhs = quote(y),
      rhs = if (random) quote(1 + x + (1 | g)) else quote(1 + x),
      structured = list()
    )
  )
  if (random && sd_model) {
    entries[[2L]] <- list(
      dpar = "sd(g)",
      lhs = quote(sd(g)),
      rhs = quote(zg),
      structured = list()
    )
  }
  data <- data.frame(
    y = c(3, 4, -1, 0),
    x = c(0, 1, 0, 1),
    g = factor(c("a", "a", "b", "b")),
    zg = c(-1, -1, 1, 1)
  )
  population <- c(1, 2, 1, 2)
  structure(
    list(
      formula = list(entries = entries),
      data = data,
      family = student(),
      fitted = population,
      residuals = data$y - population,
      conditional_re = NULL
    ),
    class = "drmTMB_julia"
  )
}

test_that("Student-t Julia fitted and residuals refuse missing ordinary modes (#1757)", {
  local_mocked_bindings(
    drm_julia_predict_model_object = function(object) {
      list(model = list(model_type = "student"))
    },
    .package = "drmTMB"
  )
  for (sd_model in c(TRUE, FALSE)) {
    fit <- julia_student_fixture_1757(sd_model = sd_model)
    expect_error(
      stats::fitted(fit),
      regexp = "tmb",
      class = "drmTMB_julia_missing_conditional_re"
    )
    expect_error(
      stats::residuals(fit),
      regexp = "tmb",
      class = "drmTMB_julia_missing_conditional_re"
    )
  }
})

test_that("fixed-only Student-t Julia fits retain their bridge values (#1757)", {
  local_mocked_bindings(
    drm_julia_predict_model_object = function(object) {
      list(model = list(model_type = "student"))
    },
    .package = "drmTMB"
  )
  fit <- julia_student_fixture_1757(random = FALSE)
  expect_identical(stats::fitted(fit), fit$fitted)
  expect_identical(stats::residuals(fit), fit$residuals)
})

test_that("Student-t Julia fits use supported conditional predictions (#1757)", {
  local_mocked_bindings(
    drm_julia_predict_model_object = function(object) {
      list(model = list(model_type = "student"))
    },
    .package = "drmTMB"
  )
  fit <- julia_student_fixture_1757()
  fit$conditional_re <- list(modes = c(a = 2, b = -2))
  conditional <- c(3, 4, -1, 0)
  local_mocked_bindings(
    drm_julia_student_conditional_fitted = function(object) {
      stopifnot(identical(object$conditional_re$modes, c(a = 2, b = -2)))
      conditional
    },
    .package = "drmTMB"
  )
  expect_identical(stats::fitted(fit), conditional)
  expect_identical(stats::residuals(fit), fit$data$y - conditional)
})

test_that("Student-t Julia fits refuse empty conditional modes (#1757)", {
  local_mocked_bindings(
    drm_julia_predict_model_object = function(object) {
      list(model = list(model_type = "student"))
    },
    drm_julia_student_conditional_fitted = function(object) {
      object$fitted
    },
    .package = "drmTMB"
  )
  fit <- julia_student_fixture_1757()
  fit$conditional_re <- list()
  expect_error(
    stats::fitted(fit),
    class = "drmTMB_julia_missing_conditional_re"
  )
  expect_error(
    stats::residuals(fit),
    class = "drmTMB_julia_missing_conditional_re"
  )
})

test_that("Student-t Julia fits reject unusable conditional predictions (#1757)", {
  local_mocked_bindings(
    drm_julia_predict_model_object = function(object) {
      list(model = list(model_type = "student"))
    },
    drm_julia_student_conditional_fitted = function(object) {
      object$mock_prediction
    },
    .package = "drmTMB"
  )
  fit <- julia_student_fixture_1757()
  fit$conditional_re <- list(modes = c(a = 2, b = -2))
  for (bad in list(NULL, numeric(), rep(NA_real_, 4L), c(1, 2),
                   rep("invalid", 4L), matrix(1, 4L, 1L))) {
    fit$mock_prediction <- bad
    expect_error(
      stats::fitted(fit),
      class = "drmTMB_julia_missing_conditional_re"
    )
    expect_error(
      stats::residuals(fit),
      class = "drmTMB_julia_missing_conditional_re"
    )
  }
})

test_that("Student-t Julia fits refuse unrebuildable conditional modes (#1757)", {
  local_mocked_bindings(
    drm_julia_predict_model_object = function(object) {
      list(model = list(model_type = "student"))
    },
    .package = "drmTMB"
  )
  fit <- julia_student_fixture_1757()
  fit$conditional_re <- list(invalid = TRUE)
  local_mocked_bindings(
    drm_julia_student_conditional_fitted = function(object) {
      stop("Cannot rebuild conditional modes")
    },
    .package = "drmTMB"
  )
  expect_error(
    stats::fitted(fit),
    class = "drmTMB_julia_missing_conditional_re"
  )
  expect_error(
    stats::residuals(fit),
    class = "drmTMB_julia_missing_conditional_re"
  )
})
