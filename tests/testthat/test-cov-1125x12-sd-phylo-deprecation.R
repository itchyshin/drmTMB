test_that("warn_sd_phylo_legacy_deprecated maps each legacy call", {
  replacements <- c(sd_phylo = "sd", sd_phylo1 = "sd1", sd_phylo2 = "sd2")
  for (fun in names(replacements)) {
    expect_warning(
      drmTMB:::warn_sd_phylo_legacy_deprecated(fun),
      paste0(replacements[[fun]], '(group, level = "phylogenetic")'),
      fixed = TRUE
    )
  }
  expect_invisible(
    suppressWarnings(drmTMB:::warn_sd_phylo_legacy_deprecated("sd_phylo"))
  )
})

test_that("lifecycle warning is emitted for an unknown legacy name", {
  expect_warning(
    drmTMB:::warn_sd_phylo_legacy_deprecated("sd_phylo9"),
    "sd_phylo9\\(\\).*deprecated"
  )
})

test_that("print.drm_check reports row status counts", {
  ok <- drmTMB:::check_row("a", "ok", 1, "m1")
  warn <- drmTMB:::check_row("b", "warning", 2, "m2")
  x <- rbind(ok, warn)
  class(x) <- c("drm_check", "data.frame")
  expect_output(print(x), "warning")
  expect_output(print(x), "a")
})