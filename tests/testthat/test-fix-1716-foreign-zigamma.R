# Regression for drmTMB#1716: foreign zero-inflated / hurdle stats families
# (notably glmmTMB::ziGamma()) must be refused, not silently routed to plain
# Gamma(log) or another non-inflation family. The guard lives on
# drm_eval_family_arg(), the family entry point shared by drmTMB(),
# impute_model(), and drm_resolve_priors().

eval_family <- function(expr) {
  drmTMB:::drm_eval_family_arg(substitute(expr), parent.frame())
}

hand_built_zigamma <- function() {
  foreign <- stats::Gamma(link = "log")
  foreign$family <- "ziGamma"
  foreign
}

hand_built_ziformula_gamma <- function() {
  foreign <- stats::Gamma(link = "log")
  foreign$initialize <- expression({
    if (exists("ziformula") && !identical(ziformula, ~0)) NULL
  })
  foreign
}

fix_1716_data <- function() {
  set.seed(1716)
  data.frame(
    y = stats::rgamma(40, shape = 2, scale = 1),
    x = stats::rnorm(40)
  )
}

test_that("hand-built ziGamma stats family is refused with a clear error (#1716)", {
  foreign <- hand_built_zigamma()
  expect_error(
    eval_family(foreign),
    class = "drmTMB_foreign_inflation_family"
  )
})

test_that("hand-built Gamma family with ziformula initialize is refused (#1716)", {
  foreign <- hand_built_ziformula_gamma()
  expect_error(
    eval_family(foreign),
    class = "drmTMB_foreign_inflation_family"
  )
})

test_that("the family entry point refuses the silent Gamma misfit; drm_family_type is unwrapped (#1716)", {
  foreign <- hand_built_ziformula_gamma()
  expect_error(
    eval_family(foreign),
    class = "drmTMB_foreign_inflation_family"
  )
  # Path-proof for Code Reviewer item 1: drm_family_type() itself is not
  # rebound. The classifier still sees a log-link Gamma family. The guard
  # is drm_eval_family_arg(), so R/drmTMB.R stays off the C17 watchlist.
  expect_identical(drmTMB:::drm_family_type(foreign), "gamma")
})

test_that("plain Gamma(link = 'log') and drmTMB constructors are unchanged (#1716)", {
  expect_identical(drmTMB:::drm_family_type(stats::Gamma(link = "log")), "gamma")
  expect_identical(drmTMB:::drm_family_type(beta_family()), "beta")
  expect_identical(drmTMB:::drm_family_type(lognormal()), "lognormal")
  g <- stats::Gamma(link = "log")
  expect_identical(eval_family(g), g)
  expect_identical(eval_family(beta_family()), beta_family())
})

test_that("glmmTMB::ziGamma(link = 'log') is refused, not fitted as plain Gamma (#1716)", {
  skip_if_not_installed("glmmTMB")
  d <- fix_1716_data()
  expect_error(
    drmTMB(
      bf(y ~ x, sigma ~ 1),
      family = glmmTMB::ziGamma(link = "log"),
      data = d
    ),
    class = "drmTMB_foreign_inflation_family"
  )
  err <- expect_error(
    eval_family(glmmTMB::ziGamma(link = "log")),
    class = "drmTMB_foreign_inflation_family"
  )
  expect_match(conditionMessage(err), "glmmTMB::ziGamma", fixed = TRUE)
})

test_that("list and composed family routes refuse a foreign inflation family (#1716)", {
  d <- fix_1716_data()
  foreign <- hand_built_ziformula_gamma()
  expect_error(
    eval_family(list(foreign, stats::gaussian())),
    class = "drmTMB_foreign_inflation_family"
  )
  expect_error(
    eval_family(c(foreign, stats::gaussian())),
    class = "drmTMB_foreign_inflation_family"
  )
  expect_error(
    drmTMB(
      bf(y ~ x, sigma ~ 1),
      family = list(foreign, stats::gaussian()),
      data = d
    ),
    class = "drmTMB_foreign_inflation_family"
  )
  expect_error(
    biv_associate(
      bf(y ~ x, sigma ~ 1),
      bf(y ~ x),
      family = list(foreign, stats::gaussian()),
      data = d
    ),
    class = "drmTMB_foreign_inflation_family"
  )
})

test_that("impute_model refuses a foreign Gamma inflation family (#1716)", {
  foreign <- hand_built_ziformula_gamma()
  expect_error(
    impute_model(x ~ z, family = foreign),
    class = "drmTMB_foreign_inflation_family"
  )
})

test_that("zero-inflated, hurdle and truncated names are refused, zipf is not (#1716)", {
  named_family <- function(name) {
    foreign <- stats::poisson(link = "log")
    foreign$family <- name
    foreign
  }
  for (name in c("ziPoisson", "ziNB", "hurdlePoisson", "truncated_nbinom1")) {
    expect_error(
      eval_family(named_family(name)),
      class = "drmTMB_foreign_inflation_family"
    )
  }
  expect_identical(eval_family(named_family("zipf"))$family, "zipf")
  # This name has a drmTMB constructor, so it keeps its own hint.
  foreign <- named_family("truncated_nbinom2")
  expect_identical(eval_family(foreign), foreign)
  expect_error(drmTMB:::drm_family_type(foreign), "drmTMB::truncated_nbinom2")
})

test_that("a beta or NB2 axis naming ziformula still reaches the cross-family route (#1716)", {
  # glmmTMB::beta_family() names ziformula in `initialize` but is not
  # zero-inflated; it is how the Julia cross-family beta axis is built.
  beta_axis <- hand_built_ziformula_gamma()
  beta_axis$family <- "beta"
  beta_axis$link <- "logit"
  family <- eval_family(c(gaussian(), beta_axis))
  expect_identical(family, c(gaussian(), beta_axis))
  expect_true(drmTMB:::drm_julia_is_cross_family(family))

  skip_if_not_installed("glmmTMB")
  for (axis in list(glmmTMB::beta_family(), glmmTMB::nbinom2())) {
    family <- eval_family(c(gaussian(), axis))
    expect_identical(family, c(gaussian(), axis))
    expect_true(drmTMB:::drm_julia_is_cross_family(family))
    expect_no_error(eval_family(list(gaussian(), axis)))
  }
  expect_error(
    eval_family(c(gaussian(), glmmTMB::ziGamma(link = "log"))),
    class = "drmTMB_foreign_inflation_family"
  )
})
