w19b_sim_fit <- function(type, formula) {
  structure(
    list(model = list(model_type = type), formula = formula, missing_data = list()),
    class = c("drmTMB_julia", "drmTMB")
  )
}

test_that("Julia and native simulation have identical arguments and defaults", {
  julia <- formals(drmTMB:::simulate.drmTMB_julia)
  native <- formals(drmTMB:::simulate.drmTMB)
  expect_identical(names(julia), names(native))
  expect_true("newdata" %in% names(julia))
  expect_null(julia$newdata)
  expect_identical(julia, native)
})

test_that("Julia simulation gives the full native newdata error before dispatch", {
  rows <- data.frame(x = 1)
  native <- structure(list(), class = "drmTMB")
  message_for <- function(fit) {
    tryCatch(simulate(fit, newdata = rows), error = conditionMessage)
  }
  expected <- message_for(native)
  expect_match(expected, "simulate.*newdata.*predict_parameters")
  fixed <- w19b_sim_fit("poisson", bf(y ~ x))
  random <- w19b_sim_fit("binomial", bf(y ~ x + (1 | g)))
  unsupported <- w19b_sim_fit("gaussian", bf(y ~ x + (1 | g)))
  expect_identical(message_for(fixed), expected)
  expect_identical(message_for(random), expected)
  expect_identical(message_for(unsupported), expected)
})

test_that("fixed-effect routes forward explicit NULL with either re.form call", {
  testthat::local_mocked_bindings(
    drm_julia_binomial_sd_simulation_spec = function(object) list(),
    simulate.drmTMB = function(object, re.form, newdata, ...) {
      list(missing(re.form), missing(newdata), newdata)
    },
    .package = "drmTMB"
  )
  for (type in c("poisson", "binomial")) {
    fit <- w19b_sim_fit(type, bf(y ~ x))
    expect_identical(simulate(fit, newdata = NULL), list(TRUE, FALSE, NULL))
    expect_identical(
      suppressMessages(simulate(fit, re.form = NA, newdata = NULL)),
      list(FALSE, FALSE, NULL)
    )
  }
})

test_that("random-effect simulation accepts NULL and still rejects unknown dots", {
  testthat::local_mocked_bindings(
    drm_julia_gamma_animal_sd_simulation_spec = function(object) list(),
    drm_julia_simulate_gamma_animal_sd = function(...) "gamma draws",
    .package = "drmTMB"
  )
  fit <- w19b_sim_fit("gamma", bf(y ~ x + (1 | g)))
  expect_identical(simulate(fit, newdata = NULL), "gamma draws")
  expect_error(
    simulate(fit, newdata = data.frame(x = 1), extra = 1),
    "simulate.*newdata.*predict_parameters"
  )
  expect_error(
    suppressMessages(simulate(fit, 1, 1, NA, 3)),
    "simulate.*newdata.*predict_parameters"
  )
  expect_error(
    suppressMessages(simulate(fit, 1, 1, NA, NULL, 3)),
    "Unsupported argument.*unnamed"
  )
  expect_error(simulate(fit, extra = 1), "Unsupported argument.*extra")
  refuse <- drmTMB:::drm_julia_simulate_refuse_dots
  expect_null(refuse(newdata = NULL))
  expect_error(refuse(extra = 1), "Unsupported argument.*extra")
  expect_error(refuse(1), "Unsupported argument.*unnamed")
})
