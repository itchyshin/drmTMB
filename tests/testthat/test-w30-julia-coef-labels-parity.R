test_that("Julia coefficient labels must be strings even when their spelling matches", {
  check_mu <- function(labels) {
    drmTMB:::drm_julia_bridge_check_coef_labels(
      "mu_1", list(coef_labels = list(mu = labels))
    )
  }

  expect_null(check_mu("1"))
  expect_null(check_mu(list("1")))
  expect_error(check_mu(1L), "Invalid coefficient labels for mu")
  expect_error(check_mu(list(1L)), "Invalid coefficient labels for mu")
})

test_that("the Julia bridge checks each element of a list of labels", {
  check_mu <- function(labels) {
    drmTMB:::drm_julia_bridge_check_coef_labels(
      c("mu_x", "mu_TRUE"), list(coef_labels = list(mu = labels))
    )
  }

  expect_null(check_mu(c("x", "TRUE")))
  expect_null(check_mu(list("x", "TRUE")))
  expect_error(check_mu(list("x", TRUE)), "Invalid coefficient labels for mu")
})
