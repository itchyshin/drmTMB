# Profile / bootstrap refits must send the family tag the fit was made with,
# not the R-side `model_type` label (#2297).

test_that("Julia refits reuse the fitted family tag", {
  skip_if_not_installed("JuliaCall")
  seen <- character()
  testthat::local_mocked_bindings(
    julia_call = function(fun, formula, family, ...) {
      seen <<- c(seen, family)
      list()
    },
    .package = "JuliaCall"
  )
  testthat::local_mocked_bindings(
    drm_julia_setup = function(...) invisible(TRUE),
    drm_julia_public_inference_term = function(object, dpar, term) term
  )
  fake <- function(model_type, tag = NULL, link = "logit") {
    list(
      model = list(model_type = model_type),
      family = list(link = link),
      bridge_payload = list(
        formula = list(), data = data.frame(x = 1), tree = "(a,b);",
        options = list(), family_tag = tag
      )
    )
  }
  target <- data.frame(dpar = "mu", term = "x", tmb_parameter = "s")
  objects <- list(
    fake("hurdle_nbinom2", "truncated_nbinom2"),
    fake("hurdle_nbinom2"),
    fake("binomial", "binomial_probit", "probit"),
    fake("binomial", link = "cloglog"),
    fake("binomial"),
    fake("gaussian")
  )
  expected <- c(
    "truncated_nbinom2", "truncated_nbinom2", "binomial_probit",
    "binomial_cloglog", "binomial", "gaussian"
  )
  for (object in objects) {
    drm_julia_call_fixef_inference(object, target, "profile", 0.9, 0L, NULL, FALSE)
  }
  expect_identical(seen, expected)
  seen <- character()
  for (object in objects) {
    drm_julia_call_inference(object, target, "profile", 0.9, 0L, NULL, FALSE)
  }
  expect_identical(seen, expected)
})
