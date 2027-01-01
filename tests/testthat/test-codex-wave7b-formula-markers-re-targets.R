sd_identity_member <- function(provider, level, group = "id", dpar = "mu",
                               coef = "(Intercept)", block = NA_character_) {
  list(
    provider = provider,
    level = level,
    group = group,
    dpar = dpar,
    coef = coef,
    block = block
  )
}

test_that("canonical structured SD targets round-trip from parser to resolver", {
  cases <- list(
    list(lhs = quote(sd(id, level = "animal")),
         fun = "sd_animal", level = "animal", provider = "animal"),
    list(lhs = quote(sd(id, level = "relmat")),
         fun = "sd_relmat", level = "relmat", provider = "relmat"),
    list(lhs = quote(sd(id, level = "spatial")),
         fun = "sd_spatial", level = "spatial", provider = "spatial"),
    list(lhs = quote(sd(id, level = "phylogenetic")),
         fun = "sd_phylo", level = "phylogenetic", provider = "phylo"),
    list(lhs = quote(sd(id, level = "phylogenetic_interaction")),
         fun = "sd_phylo", level = "phylogenetic_interaction",
         provider = "phylo_interaction")
  )

  members <- lapply(cases, function(case) {
    sd_identity_member(case$provider, case$level)
  })
  members <- c(members, list(sd_identity_member("ordinary", "group")))

  for (i in seq_along(cases)) {
    case <- cases[[i]]
    target <- parse_sd_lhs(case$lhs)
    expect_identical(target$fun, case$fun)
    expect_identical(target$level, case$level)
    expect_identical(drm_resolve_sd_target(target, members), members[[i]])
    expect_identical(
      drm_resolve_sd_target(target, rev(members)),
      members[[i]]
    )
  }
})

test_that("structured SD resolution preserves selectors and public parameter keys", {
  lhs <- quote(sd(id, level = "animal", dpar = "mu", coef = "x", block = "p"))
  entry <- parse_drm_formula_entry(
    as.call(list(as.name("~"), lhs, as.name("z"))), "", 1L
  )
  expect_identical(entry$dpar, "sd_animal(id)")
  target <- parse_sd_lhs(entry$lhs)
  expect_true(target$explicit)
  expect_identical(target$target_dpar, "mu")
  expect_identical(target$target_coef, "x")
  expect_identical(target$target_block, "p")

  wanted <- sd_identity_member("animal", "animal", coef = "x", block = "p")
  members <- list(
    sd_identity_member("animal", "animal", block = "p"),
    sd_identity_member("animal", "animal", coef = "x", block = "q"),
    sd_identity_member("animal", "animal", dpar = "sigma", coef = "x", block = "p"),
    sd_identity_member("ordinary", "group", coef = "x", block = "p"),
    wanted
  )
  expect_identical(drm_resolve_sd_target(target, members), wanted)
  expect_error(
    drm_resolve_sd_target(parse_sd_lhs(quote(sd(id, level = "animal"))), members),
    "Ambiguous"
  )
  expect_error(
    drm_resolve_sd_target(target, members[-length(members)]),
    "No random-effect SD target"
  )
})

test_that("canonical phylogenetic aliases retain bivariate endpoint identity", {
  first <- sd_identity_member("phylo", "phylogenetic", dpar = "mu1")
  second <- sd_identity_member("phylo", "phylogenetic", dpar = "mu2")
  members <- list(
    second,
    sd_identity_member("ordinary", "group", dpar = "mu1"),
    first,
    sd_identity_member("ordinary", "group", dpar = "mu2")
  )
  target1 <- parse_sd_lhs(quote(sd1(id, level = "phylogenetic")))
  target2 <- parse_sd_lhs(quote(sd2(id, level = "phylogenetic")))
  expect_identical(target1$fun, "sd_phylo1")
  expect_identical(target2$fun, "sd_phylo2")
  expect_identical(drm_resolve_sd_target(target1, members), first)
  expect_identical(drm_resolve_sd_target(target2, members), second)

  target1$target_dpar <- "mu2"
  expect_error(drm_resolve_sd_target(target1, members), "Conflicting SD target")
})

test_that("canonical SD function and dependence level must agree", {
  members <- list(
    sd_identity_member("animal", "animal"),
    sd_identity_member("relmat", "relmat"),
    sd_identity_member("ordinary", "group")
  )
  target <- parse_sd_lhs(quote(sd(id, level = "animal")))
  target$level <- "relmat"
  expect_error(drm_resolve_sd_target(target, members), "inconsistent structured")
  target$level <- NA_character_
  expect_error(drm_resolve_sd_target(target, members), "inconsistent structured")
  target$fun <- "sd_unknown"
  expect_error(drm_resolve_sd_target(target, members), "scalar SD target")

  ordinary <- members[[3L]]
  expect_identical(
    drm_resolve_sd_target(parse_sd_lhs(quote(sd(id))), list(ordinary)),
    ordinary
  )
  expect_error(
    drm_resolve_sd_target(
      parse_sd_lhs(quote(sd(id, level = "animal"))), list(ordinary)
    ),
    "matching structured target metadata"
  )
})

test_that("phylo tolerance must be finite, positive and scalar", {
  invalid <- list(
    quote(Inf), quote(-Inf), quote(1 / 0), quote(NaN),
    quote(NA_real_), quote(0), quote(-1), quote(c(1, 2)),
    quote(numeric(0)), quote("0.001")
  )
  for (value in invalid) {
    expr <- substitute(
      phylo(1 | species, tree = tree, tolerance = VALUE),
      list(VALUE = value)
    )
    expect_error(
      parse_structured_marker_call(expr, "phylo", "mu"),
      "single positive number"
    )
  }

  default <- parse_structured_marker_call(
    quote(phylo(1 | species, tree = tree)), "phylo", "mu"
  )
  expect_identical(default$tolerance, sqrt(.Machine$double.eps))
  explicit <- parse_structured_marker_call(
    quote(phylo(1 | species, tolerance = 1 / 10000, tree = tree)),
    "phylo", "mu"
  )
  expect_equal(explicit$tolerance, 1e-4)
  expect_identical(explicit$tree, "tree")
  expect_identical(explicit$group, "species")
})

test_that("duplicate phylo tolerances cannot recursively select a subexpression", {
  # With tree first, the duplicate positions are c(2, 3). Recursive [[
  # indexing used to extract the third element of c(0, 1), namely 1.
  expressions <- list(
    quote(phylo(1 | species, tree = tree,
                tolerance = c(0, 1), tolerance = 1e-4)),
    quote(phylo(1 | species, tree = tree,
                tolerance = 1e-4, tolerance = 1e-5)),
    quote(phylo(1 | species, tolerance = 1e-4,
                tolerance = 1e-4, tree = tree))
  )
  for (expr in expressions) {
    expect_error(
      parse_structured_marker_call(expr, "phylo", "mu"),
      "cannot be repeated"
    )
    expect_error(collect_structured_effects(expr, "mu"), "cannot be repeated")
  }
})

test_that("spatial requires exactly one occurrence of one structure argument", {
  invalid <- list(
    quote(spatial(1 | site, coords = a, coords = b)),
    quote(spatial(1 | site, mesh = a, mesh = b)),
    quote(spatial(1 | site, coords = a, coords = a)),
    quote(spatial(1 | site, coords = a, mesh = b)),
    quote(spatial(1 | site)),
    quote(spatial(1 | site, coords = a, extra = b))
  )
  for (expr in invalid) {
    expect_error(
      parse_structured_marker_call(expr, "spatial", "mu"),
      "requires exactly one"
    )
  }

  coords <- parse_structured_marker_call(
    quote(spatial(1 | site, coords = xy)), "spatial", "mu"
  )
  expect_identical(coords$structure, "coords")
  expect_identical(coords$object, "xy")
  mesh <- parse_structured_marker_call(
    quote(spatial(mesh = fixed_mesh, term = 0 + x | site)), "spatial", "mu"
  )
  expect_identical(mesh$structure, "mesh")
  expect_identical(mesh$object, "fixed_mesh")
  expect_identical(mesh$coef_names, "x")
})

test_that("double-bar expansion gives repeated slopes one variance component", {
  data <- data.frame(id = c(1L, 1L, 2L), x = c(1, 2, 3), z = c(4, 5, 6))
  expanded <- expand_double_bar_term(quote((1 + x + x || id)), data)
  expect_identical(expanded, list(quote((1 | id)), quote((0 + x | id))))
  expect_identical(
    expanded,
    expand_double_bar_term(quote((1 + x || id)), data)
  )

  slopes_only <- expand_double_bar_term(quote((0 + x + x || id)), data)
  expect_identical(slopes_only, list(quote((0 + x | id))))
  ordered <- expand_double_bar_term(quote((z + x + z + x || id)), data)
  expect_identical(
    ordered,
    list(quote((1 | id)), quote((0 + z | id)), quote((0 + x | id)))
  )
})

test_that("slope deduplication preserves last-wins intercept algebra", {
  data <- data.frame(id = 1L, x = 2)
  keep <- expand_double_bar_term(quote((0 + x + 1 + x || id)), data)
  drop <- expand_double_bar_term(quote((1 + x + 0 + x || id)), data)
  expect_identical(keep, list(quote((1 | id)), quote((0 + x | id))))
  expect_identical(drop, list(quote((0 + x | id))))
  expect_error(
    expand_double_bar_term(quote((0 + 0 || id)), data),
    "requires at least one random term"
  )
})

test_that("double-bar deduplication is local and retains slope validation", {
  data <- data.frame(id = c(1L, 2L), other = c(2L, 1L), x = c(2, 3))
  actual <- desugar_double_bars_in_call(
    quote(y ~ x + (1 + x + x || id) + (0 + x + x || other)), data
  )
  expected <- desugar_double_bars_in_call(
    quote(y ~ x + (1 + x || id) + (0 + x || other)), data
  )
  expect_identical(actual, expected)

  data$x <- factor(data$x)
  expect_error(
    expand_double_bar_term(quote((1 + x + x || id)), data),
    "categorical random slopes"
  )
  expect_error(
    expand_double_bar_term(quote((1 + log(x) + log(x) || id)), data),
    "simple numeric slopes"
  )
})
