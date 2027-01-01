# #531 — corpair() marker docs and refusal should steer users to rho12 ~ x.

test_that("corpair() help distinguishes latent RE correlation from rho12 (#531)", {
  help <- readLines(drm_pkg_path("man/corpair.Rd"), warn = FALSE)
  text <- paste(help, collapse = " ")
  expect_match(text, "rho12", fixed = TRUE)
  expect_match(text, "latent", fixed = TRUE)
})

test_that("reserved corpair() formula entries name rho12 as the residual route", {
  entry <- list(
    dpar = "corpair(id, block = \"p\", from = \"mu1\", to = \"mu2\")",
    corpair = list(group = "id")
  )
  expect_error(
    drmTMB:::reject_corpair_formula_entries(list(entry)),
    "rho12"
  )
  expect_error(
    drmTMB:::reject_corpair_formula_entries(list(entry)),
    "residual"
  )
})
test_that("corpair() help says which q=2 routes are fitted (#531)", {
  help <- readLines(drm_pkg_path("man/corpair.Rd"), warn = FALSE)
  text <- gsub("[[:space:]]+", " ", paste(help, collapse = " "))
  expect_match(text, "location-location regressions are fitted", fixed = TRUE)
  expect_no_match(text, "still requires a TMB template", fixed = TRUE)
  expect_no_match(text, "planned q=2", fixed = TRUE)
})
