testthat::test_that("predict rejects unseen and missing structured grouping labels", {
  fit <- structure(
    list(model = list(structured = list(phylo_mu = list(
      has = TRUE,
      type = "spatial",
      group = "site",
      group_levels = c("s1", "s2")
    )))),
    class = "drmTMB"
  )
  for (site in list("sNEW", factor("sNEW"))) {
    nd <- data.frame(x = 0, site = site)
    testthat::expect_error(
      stats::predict(fit, newdata = nd, dpar = "mu"),
      "site.*sNEW"
    )
  }
  nd <- data.frame(x = 0, site = factor("sNEW", levels = c("s1", "s2")))
  testthat::expect_true(is.na(nd$site))
  testthat::expect_error(
    stats::predict(fit, newdata = nd, dpar = "mu"),
    "site.*NA"
  )
  nd$site <- NA_character_
  testthat::expect_error(
    stats::predict(fit, newdata = nd, type = "mean"),
    "site.*NA"
  )
})

testthat::test_that("structured validation checks values, not unused factor levels", {
  validate <- drmTMB:::drm_validate_predict_structured_groups
  fit <- list(model = list(structured = list(phylo_mu = list(
    has = TRUE,
    type = "phylo",
    group = "species",
    group_levels = c("a", "b")
  ))))
  testthat::expect_null(validate(fit, data.frame(x = 0)))
  testthat::expect_null(validate(fit, data.frame(species = c("b", "a"))))
  nd <- data.frame(species = factor("a", levels = c("unused", "b", "a")))
  testthat::expect_null(validate(fit, nd))
  testthat::expect_error(
    validate(fit, data.frame(species = c("a", "new_species", NA_character_))),
    "species.*new_species.*NA"
  )
  testthat::expect_null(validate(fit, data.frame(species = character())))
})

testthat::test_that("structured validation handles alternate metadata and multiple effects", {
  validate <- drmTMB:::drm_validate_predict_structured_groups
  fit <- list(model = list(structured = list(
    phylo_mu = list(has = FALSE, group = "ignored", group_levels = "a"),
    phylo_mu2 = list(
      has = TRUE, type = "relmat", group_col = "id", levels = c("a", "b")
    )
  )))
  testthat::expect_null(validate(fit, data.frame(id = "b", ignored = NA)))
  testthat::expect_error(validate(fit, data.frame(id = "unknown_id")), "id.*unknown_id")
  testthat::expect_null(validate(list(model = list()), data.frame(id = NA)))
})
