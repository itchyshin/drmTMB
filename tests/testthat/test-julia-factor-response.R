# engine = "julia" gives the native refusal of a factor or ordered response
# before Julia starts (#1481, #1688). No test here needs Julia: drmTMB must stop
# before the mocked set-up is reached.

julia_factor_data <- function(ordered = FALSE) {
  labels <- rep(c("3", "7", "12"), 10L)
  data.frame(
    x = seq(-1, 1, length.out = 30L),
    z = rep(c(0.1, 0.4, 0.2, 0.9, 0.6), 6L),
    f = factor(labels, ordered = ordered)
  )
}

expect_same_refusal <- function(formula, family, data, class = "rlang_error") {
  messages <- vapply(c("tmb", "julia"), function(engine) {
    err <- expect_error(
      drmTMB(formula, family = family, data = data, engine = engine),
      class = class
    )
    conditionMessage(err)
  }, character(1L))
  expect_identical(messages[["julia"]], messages[["tmb"]])
}

local_no_julia <- function(env = parent.frame()) {
  local_mocked_bindings(
    drm_julia_setup = function(...) stop("Julia was started"),
    drm_julia_call_xfam = function(...) stop("Julia was called"),
    drm_julia_experimental_notice = function(...) invisible(NULL),
    .package = "drmTMB",
    .env = env
  )
}

test_that("univariate and bivariate Julia routes give the native refusal", {
  local_no_julia()
  for (ordered in c(FALSE, TRUE)) {
    d <- julia_factor_data(ordered)
    for (family in list(
      gaussian(), student(), skew_normal(), lognormal(), Gamma(link = "log"),
      tweedie(), beta_family(), poisson(), nbinom2(), truncated_nbinom2()
    )) {
      expect_same_refusal(bf(f ~ x), family, d, "drmTMB_factor_response")
    }
    # These two have their own native message.
    expect_same_refusal(bf(f ~ x), binomial(), d)
    expect_same_refusal(bf(f ~ x), zero_one_beta(), d)
    for (family in list(biv_gaussian(), biv_student(), biv_lognormal())) {
      expect_same_refusal(
        bf(mu1 = z ~ x, mu2 = f ~ x), family, d, "drmTMB_factor_response"
      )
    }
  }
  expect_error(
    drmTMB(bf(f ~ x), family = beta_binomial(), data = d, engine = "julia"),
    "two-column count response"
  )
})

test_that("an ordered response still reaches Julia for cumulative_logit()", {
  local_no_julia()
  expect_error(
    drmTMB(
      bf(f ~ x), family = cumulative_logit(),
      data = julia_factor_data(TRUE), engine = "julia"
    ),
    "Julia was started"
  )
})

test_that("mixed-family Julia models refuse a factor response on either axis", {
  local_no_julia()
  for (ordered in c(FALSE, TRUE)) {
    d <- julia_factor_data(ordered)
    expect_error(
      drmTMB(
        bf(mu1 = z ~ x, mu2 = f ~ x), family = c(gaussian(), poisson()),
        data = d, engine = "julia"
      ),
      "Poisson response values must be numeric, not a factor",
      class = "drmTMB_factor_response"
    )
    expect_error(
      drmTMB(
        bf(mu1 = f ~ x, mu2 = z ~ x), family = c(gaussian(), poisson()),
        data = d, engine = "julia"
      ),
      "Gaussian response values must be numeric, not a factor",
      class = "drmTMB_factor_response"
    )
    expect_error(
      drmTMB(
        bf(mu1 = z ~ x, mu2 = f ~ x), family = c(gaussian(), binomial()),
        data = d, engine = "julia"
      ),
      "must be explicit 0/1 data, not a factor"
    )
  }
  # Numeric responses still go on to the engine call.
  expect_error(
    drmTMB(
      bf(mu1 = z ~ x, mu2 = x ~ 1), family = c(gaussian(), poisson()),
      data = d, engine = "julia"
    ),
    "Julia was called"
  )
})
