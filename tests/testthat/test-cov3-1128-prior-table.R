# Coverage: prior-table helpers beyond parse/expand (cov3 slice).

one_row <- function(prior = "normal(0,2)", class = "fixef", coef = "x", ...) {
  data.frame(prior = prior, class = class, coef = coef, ..., stringsAsFactors = FALSE)
}

test_that("drm_parse_prior_table accepts scientific notation and optional columns", {
  parse <- drmTMB:::drm_parse_prior_table
  extra <- one_row()
  extra$note <- "unexpected"
  expect_error(parse(extra), "invalid prior table columns")
  tbl <- data.frame(
    prior = c("normal(1e-2, 2.5e0)", "ridge(0)", "gamma(0.5,2.5)"),
    class = c("fixef", "fixef", "ranef_sd"),
    coef = c("x", "x", "g"),
    dpar = c("mu", "mu", "mu"),
    group = c("", "", ""),
    stringsAsFactors = FALSE
  )
  rows <- parse(tbl)
  expect_equal(rows[[1]]$args, c(0.01, 2.5))
  expect_equal(rows[[2]]$kind, "ridge")
  expect_equal(rows[[3]]$kind, "gamma")
  expect_error(parse(one_row(prior = "normal(0,)")), "invalid prior syntax|arity")
  expect_error(
    parse(one_row(prior = "normal(1e999,2)")),
    "unrepresentable|invalid normal"
  )
})

test_that("drm_prior_table_specs maps parsed rows to drm_priors collectors", {
  specs <- drmTMB:::drm_prior_table_specs
  rows <- drmTMB:::drm_parse_prior_table(data.frame(
    prior = c("normal(0,2)", "ridge(1.5)", "gamma(0.5,2)"),
    class = c("fixef", "fixef", "ranef_sd"),
    coef = c("x", "", "site"),
    dpar = c("mu", "mu", "mu"),
    group = c("", "", "site"),
    stringsAsFactors = FALSE
  ))
  out <- specs(rows, "site")
  expect_s3_class(out, "drm_priors")
  expect_length(out, 3L)
  expect_equal(out[[1]]$kind, "normal")
  expect_equal(out[[2]]$coef, "all")
  expect_equal(out[[2]]$intercept, "exclude")
  expect_true(inherits(out[[3]], "drm_sd_prior"))
})

test_that("drm_expand_prior_table resolves coef-as-group SD selectors", {
  expand <- drmTMB:::drm_expand_prior_table
  row <- drmTMB:::drm_parse_prior_table(one_row(
    prior = "gamma(0.5,2)",
    class = "ranef_sd",
    coef = "observer",
    group = ""
  ))[[1L]]
  out <- expand(list(row), c("site", "observer"))
  expect_equal(vapply(out, `[[`, character(1), "group"), c("observer"))
  conflict <- row
  conflict$group <- "site"
  conflict$coef <- "observer"
  expect_error(expand(list(conflict), c("site", "observer")), "conflicting group")
})

test_that("drm_normalize_prior_table stages validation without expanding broad selectors", {
  d <- data.frame(y = seq_len(10), x = seq_len(10), site = factor(rep(1:5, 2)))
  f <- bf(mu = y ~ x + (1 | site), sigma = ~ 1)
  inactive <- data.frame(
    prior = "ridge(0)",
    class = "fixef",
    coef = "x",
    stringsAsFactors = FALSE
  )
  z <- drmTMB:::drm_normalize_prior_table(inactive, f, gaussian(), d)
  expect_s3_class(z, "drm_priors")
  expect_identical(attr(z, "input_table"), inactive)
  mixed <- data.frame(
    prior = c("normal(0,2)", "gamma(0.6666666666666666,2)"),
    class = c("fixef", "ranef_sd"),
    coef = c("x", "site"),
    stringsAsFactors = FALSE
  )
  m <- drmTMB:::drm_normalize_prior_table(mixed, f, gaussian(), d)
  expect_true(any(vapply(m, inherits, logical(1), "drm_sd_prior")))
})

test_that("drm_freeze_table_prior_specs replays resolved targets for update()", {
  freeze <- drmTMB:::drm_freeze_table_prior_specs
  d <- data.frame(y = seq_len(8), x = seq_len(8))
  table <- one_row()
  specs <- drmTMB:::drm_normalize_prior_table(table, bf(y ~ x, sigma ~ 1), gaussian(), d)
  resolved <- drm_resolve_priors(bf(y ~ x, sigma ~ 1), gaussian(), d, specs)
  replay <- freeze(specs, resolved)
  expect_s3_class(replay, "drm_priors")
  expect_identical(attr(replay, "input_table"), attr(specs, "input_table"))
  expect_error(
    freeze(specs, resolved),
    NA
  )
  bad_resolved <- resolved
  bad_resolved$coefficient[[1]] <- "missing"
  expect_error(freeze(specs, bad_resolved), "not resolved")
  all_named <- resolved
  all_named$coefficient <- "all"
  expect_error(freeze(specs, all_named), "literally named all")
  ridge_prior <- drm_priors(drm_prior_ridge("mu", "x", lambda = 0.5))
  ridge_resolved <- drm_resolve_priors(bf(y ~ x, sigma ~ 1), gaussian(), d, ridge_prior)
  replay_ridge <- freeze(ridge_prior, ridge_resolved)
  expect_s3_class(replay_ridge, "drm_priors")
  expect_equal(replay_ridge[[1]]$coef, "x")
})