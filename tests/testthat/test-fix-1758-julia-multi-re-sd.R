# engine = "julia" with an sd() formula and two or more ordinary mean terms
# used to stop inside Julia with a raw coef_labels error for Gaussian and
# Poisson (#1758). The R refusal comes before Julia starts, so no Julia is
# needed here.

multi_re_sd_data <- function() {
  set.seed(1758)
  data.frame(
    y = stats::rnorm(80),
    count = stats::rpois(80, 2),
    x = stats::rnorm(80),
    w = rep(stats::rnorm(10), each = 8),
    g = factor(rep(seq_len(10), each = 8)),
    h = factor(rep(seq_len(5), times = 16))
  )
}

multi_re_sd_error <- function(formula, family) {
  withr::local_envvar(DRM_JL_PATH = NA, DRM_JL_PHYLO_PATH = NA)
  tryCatch(
    drmTMB(formula, family = family, data = multi_re_sd_data(), engine = "julia"),
    error = function(e) e
  )
}

test_that("sd() with two ordinary mean terms is refused before Julia (#1758)", {
  cases <- list(
    list(bf(y ~ x + (1 | g) + (1 | h), sd(g) ~ w), gaussian()),
    list(bf(y ~ x + (1 | g) + (1 | h), sd(g) ~ 1, sd(h) ~ 1), gaussian()),
    list(
      bf(
        y ~ x + (1 | g) + (0 + x | g),
        sd(g, dpar = "mu", coef = "(Intercept)") ~ 1,
        sd(g, dpar = "mu", coef = "x") ~ 1
      ),
      gaussian()
    ),
    list(bf(count ~ x + (1 | g) + (1 | h), sd(g) ~ 1, sd(h) ~ 1), poisson()),
    list(
      bf(
        count ~ x + (1 | g) + (0 + x | g),
        sd(g, dpar = "mu", coef = "(Intercept)") ~ 1,
        sd(g, dpar = "mu", coef = "x") ~ 1
      ),
      poisson()
    )
  )
  for (case in cases) {
    err <- multi_re_sd_error(case[[1L]], case[[2L]])
    expect_s3_class(err, "drmTMB_julia_multi_re_sd_unsupported")
    expect_match(conditionMessage(err), 'engine = "tmb"', fixed = TRUE)
  }
})

test_that("the #1758 refusal leaves the neighbouring routes alone", {
  helper <- drmTMB:::drm_julia_refuse_multi_mean_re_sd
  expect_no_error(helper(bf(y ~ x + (1 | g), sd(g) ~ w), "gaussian"))
  expect_no_error(helper(bf(y ~ x + (1 | g), sd(g) ~ w), "poisson"))
  expect_no_error(helper(bf(y ~ x + (1 | g) + (1 | h)), "gaussian"))
  crossed <- bf(y ~ x + (1 | g) + (1 | h), sd(g) ~ 1, sd(h) ~ 1)
  expect_no_error(helper(crossed, "nbinom2"))
  expect_no_error(helper(crossed, "gamma"))
})
