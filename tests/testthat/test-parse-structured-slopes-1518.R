test_that("parse_structured_bar_term parses intercept, single-slope, and labelled multi-slope terms", {
  markers <- c("phylo", "spatial", "animal", "relmat")

  for (marker in markers) {
    res_int <- drmTMB:::parse_structured_bar_term(quote(1 | id), marker)
    expect_equal(res_int$group, "id")
    expect_equal(res_int$variables, NA_character_)
    expect_equal(res_int$coef_names, "(Intercept)")
    expect_null(res_int$covariance_label)
    expect_equal(res_int$label, paste0(marker, "(1 | id)"))

    res_slope_only <- drmTMB:::parse_structured_bar_term(quote(0 + x | id), marker)
    expect_equal(res_slope_only$group, "id")
    expect_equal(res_slope_only$variables, "x")
    expect_equal(res_slope_only$coef_names, "x")
    expect_null(res_slope_only$covariance_label)
    expect_equal(res_slope_only$label, paste0(marker, "(0 + x | id)"))

    res_int_slope <- drmTMB:::parse_structured_bar_term(quote(1 + x | id), marker)
    expect_equal(res_int_slope$group, "id")
    expect_equal(res_int_slope$variables, "x")
    expect_equal(res_int_slope$coef_names, c("(Intercept)", "x"))
    expect_null(res_int_slope$covariance_label)
    expect_equal(res_int_slope$label, paste0(marker, "(1 + x | id)"))

    res_labelled <- drmTMB:::parse_structured_bar_term(quote(1 + x + z | p | id), marker)
    expect_equal(res_labelled$group, "id")
    expect_equal(res_labelled$variables, c("x", "z"))
    expect_equal(res_labelled$coef_names, c("(Intercept)", "x", "z"))
    expect_equal(res_labelled$covariance_label, "p")
    expect_equal(res_labelled$label, paste0(marker, "(1 + x + z | p | id)"))
  }
})

test_that("parse_structured_bar_term rejects unsupported structured slope terms", {
  markers <- c("phylo", "spatial", "animal", "relmat")
  msg_reserved <- "currently reserves only intercept and one-slope structured terms."

  for (marker in markers) {
    expect_error(
      drmTMB:::parse_structured_bar_term(quote(1 + x + z | id), marker),
      msg_reserved,
      fixed = TRUE
    )
    expect_error(
      drmTMB:::parse_structured_bar_term(quote(0 + x + z | id), marker),
      msg_reserved,
      fixed = TRUE
    )
    expect_error(
      drmTMB:::parse_structured_bar_term(quote(1 + x:z | id), marker),
      msg_reserved,
      fixed = TRUE
    )
  }
})
