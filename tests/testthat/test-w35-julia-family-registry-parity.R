check_registry_metadata <- function() {
  # Exercise the checkout under Rscript and the namespace under R CMD check.
  path <- "R/julia-family-registry.R"
  if (!file.exists(path)) path <- file.path("../..", path)
  if (file.exists(path)) {
    source(path, local = TRUE)
    lookup <- drm_julia_family_predictor_dpars
  } else {
    lookup <- drmTMB:::drm_julia_family_predictor_dpars
  }

  tweedie <- structure("tweedie", label = "Biomass")
  student <- structure(c(tag = "biv_student"), comment = "paired")
  poisson <- structure("poisson", label = "Counts")
  stopifnot(
    identical(lookup(tweedie), c("mu", "sigma")),
    identical(lookup(student), c("mu1", "mu2")),
    identical(lookup(poisson), "*"),
    is.null(lookup(structure("tweedie ", label = "Biomass"))),
    is.null(lookup(matrix("tweedie"))),
    is.null(lookup(c("tweedie", "poisson"))),
    is.null(lookup(factor("tweedie")))
  )
  TRUE
}

if (requireNamespace("testthat", quietly = TRUE)) {
  testthat::test_that("family metadata preserves Julia predictor restrictions", {
    testthat::expect_true(check_registry_metadata())
  })
} else {
  check_registry_metadata()
}
