test_that("bivariate phylo contributions require exact fitted dpar names", {
  local_mocked_bindings(
    structured_mu_random_effect_key = function(phylo_mu, model_type) "phylo_mu",
    phylo_mu_endpoint_dpars = function(phylo_mu) phylo_mu$dpars,
    structured_mu_q = function(phylo_mu) length(phylo_mu$dpars),
    .package = "drmTMB"
  )

  phylo_mu <- list(
    dpars = c("mu1", "mu2"),
    n_re = 2L,
    observation_node_index = c(2L, 1L, 2L),
    value = matrix(c(1, 2, 3, 2, 1, 4), nrow = 3L)
  )
  object <- list(
    model = list(
      model_type = "biv_gaussian",
      structured = list(phylo_mu = phylo_mu)
    ),
    random_effects = list(phylo_mu = list(values = c(2, 3, 5, 7)))
  )

  expect_equal(
    phylo_mu_primary_contribution(object, dpar = "mu1"),
    c(3, 4, 9)
  )
  expect_equal(
    phylo_mu_primary_contribution(object, dpar = "mu2"),
    c(14, 5, 28)
  )
  expect_equal(phylo_mu_primary_contribution(object), c(3, 4, 9))
  expect_equal(
    phylo_mu_primary_contribution(object, dpar = NULL),
    c(3, 4, 9)
  )

  for (dpar in c("m", "mu", "z", "c", "bogus")) {
    expect_error(
      phylo_mu_primary_contribution(object, dpar = dpar),
      class = "drmTMB_unknown_dpar"
    )
  }

  # A single fitted endpoint makes "m" an unambiguous prefix for match.arg().
  object$model$structured$phylo_mu$dpars <- "mu1"
  expect_error(
    phylo_mu_primary_contribution(object, dpar = "m"),
    class = "drmTMB_unknown_dpar"
  )
  expect_equal(phylo_mu_primary_contribution(object), c(3, 4, 9))

  # The default follows endpoint order rather than a hard-coded name.
  object$model$structured$phylo_mu$dpars <- c("mu2", "mu1")
  expect_equal(
    phylo_mu_primary_contribution(object, dpar = NULL),
    phylo_mu_primary_contribution(object, dpar = "mu2")
  )
})

test_that("atom probability contributions require exact fitted dpar names", {
  re <- list(
    index = matrix(c(2L, 1L, 2L), ncol = 1L),
    value = matrix(c(1, 2, 3), ncol = 1L)
  )
  object <- list(
    model = list(random = list(zoi = re, coi = re)),
    random_effects = list(
      zoi = list(values = c(2, 3)),
      coi = list(values = c(5, 7))
    )
  )

  expect_equal(
    atom_probability_random_effect_contribution(object, dpar = "zoi"),
    c(3, 4, 9)
  )
  expect_equal(
    atom_probability_random_effect_contribution(object, dpar = "coi"),
    c(7, 10, 21)
  )

  for (dpar in c("m", "z", "zo", "c", "co", "bogus")) {
    expect_error(
      atom_probability_random_effect_contribution(object, dpar = dpar),
      class = "drmTMB_unknown_dpar"
    )
  }
})
