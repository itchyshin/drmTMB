# ?zero_one_beta and vignettes/proportion-beta-binomial.Rmd must point users
# who want an ordered-beta model on [0, 1] proportions to external alternatives
# and explain briefly how ordered beta differs from zero_one_beta() (#1465).
# man/zero_one_beta.Rd is checked against the roxygen block in R/family.R by
# test-man-roxygen-sync.R.

test_that("?zero_one_beta points to external ordered-beta alternatives (#1465)", {
  rd <- test_path("..", "..", "man", "zero_one_beta.Rd")
  skip_if_not(file.exists(rd), "man/ is unavailable in an installed-package check.")
  text <- gsub("\\s+", " ", paste(readLines(rd, warn = FALSE), collapse = " "))
  expect_true(grepl("no ordered-beta family", text, fixed = TRUE))
  expect_true(grepl("glmmTMB::ordbeta()", text, fixed = TRUE))
  expect_true(grepl("brms::ordbeta()", text, fixed = TRUE))
  expect_true(grepl("Kubinec 2023", text, fixed = TRUE))
  expect_true(grepl("different model from", text, fixed = TRUE))
  expect_true(grepl("two ordered cutpoints", text, fixed = TRUE))
})

test_that("proportion-beta-binomial vignette points to external ordered-beta alternatives (#1465)", {
  vig <- test_path("..", "..", "vignettes", "proportion-beta-binomial.Rmd")
  skip_if_not(file.exists(vig), "vignettes/ is unavailable in an installed-package check.")
  text <- gsub("\\s+", " ", paste(readLines(vig, warn = FALSE), collapse = " "))
  expect_true(grepl("no ordered-beta family", text, fixed = TRUE))
  expect_true(grepl("glmmTMB::ordbeta()", text, fixed = TRUE))
  expect_true(grepl("brms::ordbeta()", text, fixed = TRUE))
  expect_true(grepl("Kubinec 2023", text, fixed = TRUE))
  expect_true(grepl("different model from", text, fixed = TRUE))
  expect_true(grepl("two ordered cutpoints", text, fixed = TRUE))
})

test_that("zero_one_beta() constructor keeps its four-dpar contract", {
  fam <- zero_one_beta()
  expect_s3_class(fam, "drm_family")
  expect_identical(fam$name, "zero_one_beta")
  expect_identical(fam$dpars, c("mu", "sigma", "zoi", "coi"))
  expect_identical(
    fam$links,
    c(mu = "logit", sigma = "log", zoi = "logit", coi = "logit")
  )
})
