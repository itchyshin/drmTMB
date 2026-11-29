# Coverage: table parse/expand paths in R/prior-table.R.

one_row <- function(prior = "normal(0,2)", class = "fixef", coef = "x", ...) {
  data.frame(prior = prior, class = class, coef = coef, ..., stringsAsFactors = FALSE)
}

test_that("drm_parse_prior_table validates columns and literal syntax", {
  parse <- drmTMB:::drm_parse_prior_table
  expect_error(parse(data.frame()), "prior table")
  dup <- one_row()
  names(dup) <- c("prior", "prior", "coef")
  expect_error(parse(dup), "unique columns")
  expect_error(
    parse(data.frame(prior = "normal(0,2)", class = "fixef")),
    "invalid prior table columns"
  )
  expect_error(parse(data.frame(prior = "normal(0,2)", class = "fixef")), "invalid prior table columns")
  expect_error(parse(one_row(coef = NA_character_)), "nonmissing character")
  expect_error(parse(one_row(prior = "normal(0,2)", class = "ranef_cor")), "unsupported prior class")
  expect_error(parse(one_row(prior = "bad(0,2)")), "invalid prior syntax")
  expect_error(parse(one_row(prior = "ridge(0,1)")), "wrong prior arity|invalid ridge")
  expect_error(parse(one_row(prior = "normal(0,0)")), "invalid normal prior")
  expect_error(parse(one_row(prior = "gamma(1,0.5)", class = "ranef_sd", coef = "g")), "invalid Gamma prior")
  expect_error(parse(one_row(prior = "normal(0,2)", class = "fixef", coef = "all")), "invalid fixed selector")
  rows <- parse(one_row())
  expect_equal(rows[[1]]$kind, "normal")
  expect_equal(rows[[1]]$args, c(0, 2))
})

test_that("drm_expand_prior_table expands SD selectors and rejects conflicts", {
  expand <- drmTMB:::drm_expand_prior_table
  rows <- drmTMB:::drm_parse_prior_table(one_row(
    prior = "gamma(0.5,2)", class = "ranef_sd", coef = "", group = ""
  ))
  out <- expand(rows, c("site", "observer"))
  expect_length(out, 2L)
  expect_equal(vapply(out, `[[`, character(1), "group"), c("site", "observer"))
  expect_error(expand(rows, c("site", "site")), "ambiguous random-intercept groups")
  bad_dpar <- rows
  bad_dpar[[1]]$dpar <- "sigma"
  expect_error(expand(bad_dpar, "site"), "SD priors require dpar=mu")
  intercept <- rows
  intercept[[1]]$coef <- "(Intercept)"
  expect_error(expand(intercept, c("site")), "group for \\(Intercept\\)")
  expect_error(expand(rows, character()), "matched no random intercept")
  unknown <- drmTMB:::drm_parse_prior_table(one_row(
    prior = "gamma(0.5,2)", class = "ranef_sd", coef = "missing", group = ""
  ))
  expect_error(expand(unknown, "site"), "unknown random-intercept group")
  site_only <- drmTMB:::drm_parse_prior_table(one_row(
    prior = "gamma(0.5,2)", class = "ranef_sd", coef = "", group = "site"
  ))
  overlap <- c(site_only, site_only)
  expect_error(expand(overlap, c("site", "observer")), "overlapping SD prior target")
})