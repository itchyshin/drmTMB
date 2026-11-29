test_that("near-name foreign families get a drmTMB constructor hint (#1718)", {
  hand_stats_family <- function(fname, link = "logit") {
    f <- stats::binomial()
    f$family <- fname
    f$link <- link
    f
  }
  cases <- list(
    betabinomial = "beta_binomial",
    skewnormal = "skew_normal"
  )
  for (fname in names(cases)) {
    drm_fun <- cases[[fname]]
    err <- tryCatch(
      drmTMB:::drm_family_type(hand_stats_family(fname)),
      error = function(cnd) conditionMessage(cnd)
    )
    expect_match(err, paste0("drmTMB::", drm_fun, "\\(\\)"))
    expect_false(grepl("Currently supported families", err, fixed = TRUE))
  }
})