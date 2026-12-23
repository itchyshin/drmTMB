# Regression for drmTMB#1706: stats-family objects that share a name with a
# drmTMB constructor must not fall through to the generic supported-families message.

test_that("hand-built stats family objects name drmTMB::constructor", {
  foreign <- stats::binomial()
  foreign$family <- "nbinom2"
  foreign$link <- "log"
  err <- tryCatch(
    drmTMB:::drm_family_type(foreign),
    error = function(cnd) conditionMessage(cnd)
  )
  expect_match(err, "not a.*drmTMB.*family")
  expect_match(err, "drmTMB::nbinom2\\(\\)")
  expect_false(grepl("Currently supported families", err, fixed = TRUE))
})

test_that("a user-built family is not attributed to an attached package", {
  foreign <- stats::binomial()
  foreign$family <- "beta"
  foreign$variance <- eval(quote(function(mu) mu), new.env(parent = globalenv()))
  foreign$dev.resids <- foreign$variance
  err <- tryCatch(
    drmTMB:::drm_family_type(foreign),
    error = function(cnd) conditionMessage(cnd)
  )
  expect_match(err, "a stats")
  expect_match(err, "drmTMB::beta_family\\(\\)")
  expect_false(grepl("::beta_family.*which is not", err))
})

test_that("glmmTMB family constructors are rejected with a drmTMB:: hint", {
  skip_if_not_installed("glmmTMB")
  clashes <- list(
    nbinom2 = "nbinom2",
    truncated_nbinom2 = "truncated_nbinom2",
    tweedie = "tweedie",
    beta_family = "beta_family",
    lognormal = "lognormal"
  )
  dat <- data.frame(y = c(0.2, 0.4, 0.6, 0.8))
  for (fn in names(clashes)) {
    drm_fun <- clashes[[fn]]
    family <- getFromNamespace(fn, "glmmTMB")()
    err <- tryCatch(
      drmTMB(bf(y ~ 1), family = family, data = dat),
      error = function(cnd) conditionMessage(cnd)
    )
    expect_match(err, "not a.*drmTMB.*family")
    expect_match(err, paste0("drmTMB::", drm_fun, "\\(\\)"))
    expect_match(err, paste0("glmmTMB::", drm_fun, "\\(\\)"))
    expect_false(grepl("Currently supported families", err, fixed = TRUE))
  }
})
