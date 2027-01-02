new_corpairs_biv_data <- function(
  n = 220,
  beta_rho12 = c(0.15, 0.35),
  seed = 20260574
) {
  set.seed(seed)
  x <- stats::rnorm(n)
  z1 <- stats::rnorm(n)
  z2 <- stats::rnorm(n)
  w <- stats::rnorm(n)
  mu1 <- 0.25 + 0.5 * x
  mu2 <- -0.1 - 0.35 * x
  sigma1 <- exp(-0.25 + 0.2 * z1)
  sigma2 <- exp(0.05 - 0.15 * z2)
  eta_rho12 <- beta_rho12[[1L]] + beta_rho12[[2L]] * w
  rho12 <- 0.999999 * tanh(eta_rho12)
  e1 <- stats::rnorm(n)
  e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(n)
  data.frame(
    y1 = mu1 + sigma1 * e1,
    y2 = mu2 + sigma2 * e2,
    x = x,
    z1 = z1,
    z2 = z2,
    w = w
  )
}

new_corpairs_group_data <- function(n_id = 24, n_each = 6, seed = 20260575) {
  set.seed(seed)
  n <- n_id * n_each
  ID <- factor(rep(seq_len(n_id), each = n_each))
  x <- stats::rnorm(n)
  z0 <- stats::rnorm(n_id)
  z1 <- stats::rnorm(n_id)
  sd0 <- 0.5
  sd1 <- 0.35
  rho <- 0.45
  u0 <- sd0 * z0
  u1 <- sd1 * (rho * z0 + sqrt(1 - rho^2) * z1)
  y <- 0.2 + 0.65 * x + u0[ID] + u1[ID] * x + stats::rnorm(n, sd = 0.45)
  data.frame(y = y, x = x, ID = ID)
}

corpairs_balanced_ultrametric_tree <- function(n_tip = 8L) {
  stopifnot(n_tip >= 2L, log2(n_tip) == floor(log2(n_tip)))
  edges <- matrix(integer(), ncol = 2L)
  edge_lengths <- numeric()
  next_node <- n_tip + 1L

  build <- function(tips) {
    if (length(tips) == 1L) {
      return(tips)
    }
    node <- next_node
    next_node <<- next_node + 1L
    mid <- length(tips) / 2L
    left <- build(tips[seq_len(mid)])
    right <- build(tips[seq.int(mid + 1L, length(tips))])
    edges <<- rbind(edges, c(node, left), c(node, right))
    edge_lengths <<- c(edge_lengths, 1, 1)
    node
  }

  build(seq_len(n_tip))
  structure(
    list(
      edge = edges,
      edge.length = edge_lengths,
      tip.label = paste0("sp_", seq_len(n_tip)),
      Nnode = n_tip - 1L
    ),
    class = "phylo"
  )
}

new_corpairs_biv_phylo_data <- function(
  seed = 20260581,
  n_tip = 8L,
  n_each = 5L,
  rho_phylo = 0.30,
  rho12 = -0.15
) {
  set.seed(seed)
  tree <- corpairs_balanced_ultrametric_tree(n_tip)
  A <- drmTMB:::drm_phylo_tip_covariance(tree)
  z1 <- stats::rnorm(n_tip)
  z2 <- rho_phylo * z1 + sqrt(1 - rho_phylo^2) * stats::rnorm(n_tip)
  phylo1 <- as.vector(t(chol(A)) %*% z1) * 0.50
  phylo2 <- as.vector(t(chol(A)) %*% z2) * 0.42
  names(phylo1) <- tree$tip.label
  names(phylo2) <- tree$tip.label

  species <- rep(tree$tip.label, each = n_each)
  x <- stats::rnorm(length(species))
  e1 <- stats::rnorm(length(species))
  e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(length(species))
  list(
    data = data.frame(
      y1 = 0.25 + 0.35 * x + phylo1[species] + 0.25 * e1,
      y2 = -0.15 - 0.25 * x + phylo2[species] + 0.30 * e2,
      x = x,
      species = species
    ),
    tree = tree
  )
}

test_that("corpairs summarizes predictor-dependent residual rho12", {
  dat <- new_corpairs_biv_data()
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x,
      mu2 = y2 ~ x,
      sigma1 = ~z1,
      sigma2 = ~z2,
      rho12 = ~w
    ),
    family = c(gaussian(), gaussian()),
    data = dat
  )

  pairs <- corpairs(fit)
  pairs_ci <- corpairs(fit, conf.int = TRUE)

  expect_equal(nrow(pairs), 1L)
  expect_equal(pairs$level, "residual")
  expect_equal(pairs$class, "residual")
  expect_equal(pairs$parameter, "rho12")
  expect_equal(pairs$from_response, "y1")
  expect_equal(pairs$to_response, "y2")
  expect_equal(pairs$n_values, nrow(dat))
  expect_equal(pairs$estimate, mean(rho12(fit)), tolerance = 1e-12)
  expect_equal(
    pairs$link_estimate,
    mean(rho12(fit, type = "link")),
    tolerance = 1e-12
  )
  expect_lt(pairs$min, pairs$max)
  expect_equal(pairs$modelled, TRUE)
  expect_equal(pairs$conf.status, "not_requested")
  expect_equal(pairs$interval_source, "not_available")
  expect_equal(nrow(corpairs(fit, level = "group")), 0L)
  expect_equal(pairs_ci$conf.status, "derived_interval_unavailable")
  expect_equal(pairs_ci$interval_source, "not_available")
  expect_true(is.na(pairs_ci$profile_target))
  expect_true(is.na(pairs_ci$conf.low))

  fit_no_frame <- fit
  fit_no_frame$model$model_frame <- NULL
  pairs_no_frame <- corpairs(fit_no_frame)
  expect_equal(pairs_no_frame$from_response, "y1")
  expect_equal(pairs_no_frame$to_response, "y2")
})

test_that("corpairs keeps response labels for mvbind bivariate shorthand", {
  dat <- new_corpairs_biv_data(
    n = 160,
    beta_rho12 = c(0.2, -0.15),
    seed = 20260577
  )
  fit <- drmTMB(
    bf(
      mvbind(y1, y2) ~ x,
      sigma1 = ~z1,
      sigma2 = ~z2,
      rho12 = ~w
    ),
    family = c(gaussian(), gaussian()),
    data = dat
  )

  pairs <- corpairs(fit)

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(pairs), 1L)
  expect_equal(pairs$level, "residual")
  expect_equal(pairs$from_response, "y1")
  expect_equal(pairs$to_response, "y2")
  expect_equal(pairs$parameter, "rho12")
  expect_equal(pairs$estimate, mean(rho12(fit)), tolerance = 1e-12)
})

test_that("corpairs reports ordinary group-level correlation labels", {
  dat <- new_corpairs_group_data()
  fit <- drmTMB(
    bf(y ~ x + (1 + x | p | ID)),
    family = gaussian(),
    data = dat
  )

  pairs <- corpairs(fit)
  cor_estimate <- unname(fit$corpars$mu[["cor((Intercept),x | p | ID)"]])

  expect_equal(nrow(pairs), 1L)
  expect_equal(pairs$level, "group")
  expect_equal(pairs$group, "ID")
  expect_equal(pairs$block, "p")
  expect_equal(pairs$from_dpar, "mu")
  expect_equal(pairs$to_dpar, "mu")
  expect_equal(pairs$from_coef, "(Intercept)")
  expect_equal(pairs$to_coef, "x")
  expect_equal(pairs$class, "mean-slope")
  expect_equal(pairs$from_response, "y")
  expect_equal(pairs$to_response, "y")
  expect_equal(pairs$parameter, "cor((Intercept),x | p | ID)")
  expect_equal(pairs$estimate, cor_estimate, tolerance = 1e-12)
  expect_equal(
    pairs$link_estimate,
    atanh(cor_estimate / 0.999999),
    tolerance = 1e-12
  )
  expect_false(grepl("rho12", pairs$parameter, fixed = TRUE))
  expect_equal(corpairs(fit, class = "mean-slope"), pairs)

  fit_registry <- fit
  names(fit_registry$corpars$mu) <- "cor(bad,bad | wrong | wrong)"
  registry_pairs <- corpairs(fit_registry)
  expect_equal(registry_pairs$group, "ID")
  expect_equal(registry_pairs$block, "p")
  expect_equal(registry_pairs$from_coef, "(Intercept)")
  expect_equal(registry_pairs$to_coef, "x")
  expect_equal(registry_pairs$parameter, "cor((Intercept),x | p | ID)")
  expect_equal(registry_pairs$estimate, cor_estimate, tolerance = 1e-12)

  fit_compat <- fit
  fit_compat$model$random$covariance_blocks <- NULL
  expect_equal(corpairs(fit_compat), pairs)

  fit_no_frame <- fit
  fit_no_frame$model$model_frame <- NULL
  pairs_no_frame <- corpairs(fit_no_frame)
  expect_equal(pairs_no_frame$from_response, "y")
  expect_equal(pairs_no_frame$to_response, "y")
})

test_that("corpairs reports fitted bivariate phylogenetic mean correlation", {
  sim <- new_corpairs_biv_phylo_data()
  dat <- sim$data
  tree <- sim$tree
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | species, tree = tree),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1
    ),
    family = biv_gaussian(),
    data = dat,
    control = list(eval.max = 300, iter.max = 300)
  )

  pairs <- corpairs(fit)
  phylo_pair <- pairs[pairs$level == "phylogenetic", , drop = FALSE]
  row.names(phylo_pair) <- NULL
  residual_pair <- pairs[pairs$level == "residual", , drop = FALSE]
  phylo_link <- atanh(unname(fit$corpars$phylo) / 0.999999)

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(pairs), 2L)
  expect_equal(nrow(phylo_pair), 1L)
  expect_equal(nrow(residual_pair), 1L)
  expect_equal(phylo_pair$group, "species")
  expect_equal(phylo_pair$block, "phylo")
  expect_equal(phylo_pair$from_dpar, "mu1")
  expect_equal(phylo_pair$to_dpar, "mu2")
  expect_equal(phylo_pair$from_coef, "(Intercept)")
  expect_equal(phylo_pair$to_coef, "(Intercept)")
  expect_equal(phylo_pair$from_response, "y1")
  expect_equal(phylo_pair$to_response, "y2")
  expect_equal(phylo_pair$class, "mean-mean")
  expect_equal(phylo_pair$parameter, names(fit$corpars$phylo))
  expect_equal(
    phylo_pair$estimate,
    unname(fit$corpars$phylo),
    tolerance = 1e-12
  )
  expect_equal(phylo_pair$min, phylo_pair$estimate)
  expect_equal(phylo_pair$max, phylo_pair$estimate)
  expect_equal(phylo_pair$n_values, 1L)
  expect_equal(phylo_pair$link_estimate, phylo_link, tolerance = 1e-12)
  expect_equal(phylo_pair$link_min, phylo_link, tolerance = 1e-12)
  expect_equal(phylo_pair$link_max, phylo_link, tolerance = 1e-12)
  expect_false(phylo_pair$modelled)
  expect_equal(corpairs(fit, level = "phylogenetic"), phylo_pair)
  expect_equal(corpairs(fit, group = "species"), phylo_pair)
  expect_equal(corpairs(fit, block = "phylo"), phylo_pair)
  expect_equal(corpairs(fit, class = "mean-mean"), phylo_pair)
  expect_equal(nrow(corpairs(fit, level = "group")), 0L)

  fit_no_frame <- fit
  fit_no_frame$model$model_frame <- NULL
  pairs_no_frame <- corpairs(fit_no_frame, level = "phylogenetic")
  expect_equal(pairs_no_frame$from_response, "y1")
  expect_equal(pairs_no_frame$to_response, "y2")
})

new_corpairs_heterogeneous_group_data <- function(
  n_id = 40,
  n_each = 6,
  beta_cor = c(0, 3),
  seed = 2026070301
) {
  set.seed(seed)
  id <- factor(rep(seq_len(n_id), each = n_each))
  n <- length(id)
  x <- stats::rnorm(n)
  ecology_id <- stats::rnorm(n_id)
  ecology <- ecology_id[id]
  # Large slope so group correlations span strongly negative to strongly
  # positive, with a near-zero arithmetic mean.
  rho_group <- 0.999999 * tanh(beta_cor[[1L]] + beta_cor[[2L]] * ecology_id)
  u1 <- stats::rnorm(n_id)
  u2 <- rho_group * u1 + sqrt(1 - rho_group^2) * stats::rnorm(n_id)
  e1 <- stats::rnorm(n)
  e2 <- 0.05 * e1 + sqrt(1 - 0.05^2) * stats::rnorm(n)
  dat <- data.frame(id = id, x = x, ecology = ecology)
  dat$y1 <- 0.2 + 0.45 * x + 0.6 * u1[id] + 0.35 * e1
  dat$y2 <- -0.15 - 0.35 * x + 0.7 * u2[id] + 0.42 * e2
  list(data = dat, rho_group = rho_group)
}

test_that("modelled group mu correlation is reported per level, not a scalar mean (issue #698)", {
  sim <- new_corpairs_heterogeneous_group_data()
  dpar <- 'corpair(id, level = "group", block = "p", from = "mu1", to = "mu2")'
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + (1 | p | id),
      mu2 = y2 ~ x + (1 | p | id),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1,
      corpair(id, level = "group", block = "p", from = "mu1", to = "mu2") ~
        ecology
    ),
    family = biv_gaussian(),
    data = sim$data,
    control = list(eval.max = 400, iter.max = 400)
  )

  expect_equal(fit$opt$convergence, 0)
  cor_hat <- predict(fit, dpar = dpar)
  n_levels <- nlevels(sim$data$id)

  # corpars$mu now holds one correlation per group level, not a scalar mean.
  expect_equal(length(fit$corpars$mu), n_levels)
  expect_equal(unname(fit$corpars$mu), unname(cor_hat), tolerance = 1e-8)
  # Labels are per level and length-matched (issue #711.2 defensive labelling).
  expect_equal(length(names(fit$corpars$mu)), length(fit$corpars$mu))
  expect_false(anyNA(names(fit$corpars$mu)))
  expect_true(all(grepl("[", names(fit$corpars$mu), fixed = TRUE)))

  # Heterogeneity and boundary proximity are visible to direct consumers such as
  # the check.R weak-correlation diagnostic (which reads max|corpars$mu|). The old
  # scalar-mean collapse hid opposite-sign group correlations pegged near +/-1.
  expect_equal(
    drmTMB:::max_abs_finite_or_na(fit$corpars$mu),
    max(abs(cor_hat)),
    tolerance = 1e-8
  )
  expect_gt(drmTMB:::max_abs_finite_or_na(fit$corpars$mu), 0.9)
  expect_lt(abs(mean(cor_hat)), 0.6)

  # corpairs() still summarises the modelled correlation as a single row.
  group_pair <- corpairs(fit, level = "group")
  expect_equal(nrow(group_pair), 1L)
  expect_true(group_pair$modelled)
  expect_equal(group_pair$n_values, n_levels)
  expect_equal(group_pair$estimate, mean(cor_hat), tolerance = 1e-8)
  expect_equal(group_pair$min, min(cor_hat), tolerance = 1e-8)
  expect_equal(group_pair$max, max(cor_hat), tolerance = 1e-8)

  # No spurious per-level cor:mu:* profile targets are generated.
  targets <- profile_targets(fit)
  expect_false(any(startsWith(targets$parm, "cor:mu:")))
})

new_corpairs_heterogeneous_phylo_data <- function(
  seed = 20260931,
  n_tip = 16L,
  n_each = 10L,
  sd_phylo = c(0.80, 0.75),
  sigma = c(0.12, 0.12),
  alpha_cor = c(`(Intercept)` = 0, z_species = 2.5)
) {
  set.seed(seed)
  tree <- corpairs_balanced_ultrametric_tree(n_tip)
  A <- drmTMB:::drm_phylo_tip_covariance(tree)
  z_species <- seq(-1, 1, length.out = n_tip)
  # Large slope so per-species phylogenetic correlations span strongly negative
  # to strongly positive, with a near-zero arithmetic mean.
  eta_cor <- alpha_cor[["(Intercept)"]] + alpha_cor[["z_species"]] * z_species
  rho_phylo <- 0.999999 * tanh(eta_cor)
  c_load <- sqrt((1 + rho_phylo) / 2)
  d_load <- sqrt((1 - rho_phylo) / 2)
  z1 <- as.vector(t(chol(A)) %*% stats::rnorm(n_tip))
  z2 <- as.vector(t(chol(A)) %*% stats::rnorm(n_tip))
  phylo1 <- sd_phylo[[1L]] * (c_load * z1 + d_load * z2)
  phylo2 <- sd_phylo[[2L]] * (c_load * z1 - d_load * z2)
  names(phylo1) <- tree$tip.label
  names(phylo2) <- tree$tip.label
  names(z_species) <- tree$tip.label
  species <- rep(tree$tip.label, each = n_each)
  x <- stats::rnorm(length(species))
  e1 <- stats::rnorm(length(species))
  e2 <- 0.05 * e1 + sqrt(1 - 0.05^2) * stats::rnorm(length(species))
  list(
    data = data.frame(
      y1 = 0.20 + 0.25 * x + phylo1[species] + sigma[[1L]] * e1,
      y2 = -0.15 - 0.20 * x + phylo2[species] + sigma[[2L]] * e2,
      x = x,
      species = species,
      z_species = z_species[species]
    ),
    tree = tree,
    rho_phylo = rho_phylo
  )
}

test_that("modelled phylogenetic mu correlation is reported per level, not a scalar mean (issue #698 sibling)", {
  sim <- new_corpairs_heterogeneous_phylo_data()
  dat <- sim$data
  tree <- sim$tree
  dpar <- 'corpair(species, level = "phylogenetic", block = "p", from = "mu1", to = "mu2")'
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | p | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | p | species, tree = tree),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1,
      corpair(species, level = "phylogenetic", block = "p", from = "mu1", to = "mu2") ~
        z_species
    ),
    family = biv_gaussian(),
    data = dat,
    control = list(eval.max = 800, iter.max = 800)
  )

  expect_equal(fit$opt$convergence, 0)
  cor_hat <- predict(fit, dpar = dpar, type = "response")
  n_levels <- length(unique(dat$species))

  # corpars$phylo now holds one correlation per phylogenetic level, not a
  # scalar mean (issue #698 phylogenetic sibling).
  expect_equal(length(fit$corpars$phylo), n_levels)
  expect_equal(unname(fit$corpars$phylo), unname(cor_hat), tolerance = 1e-8)
  # Labels are per level and length-matched.
  expect_equal(length(names(fit$corpars$phylo)), length(fit$corpars$phylo))
  expect_false(anyNA(names(fit$corpars$phylo)))
  expect_true(all(grepl("[", names(fit$corpars$phylo), fixed = TRUE)))

  # Heterogeneity and boundary proximity are visible to the check.R boundary
  # diagnostic, which reads max|corpars$phylo|. The old scalar-mean collapse hid
  # opposite-sign per-level correlations pegged near +/-1.
  expect_equal(
    max(abs(fit$corpars$phylo)),
    max(abs(cor_hat)),
    tolerance = 1e-8
  )
  expect_gt(max(abs(fit$corpars$phylo)), 0.9)
  expect_lt(abs(mean(cor_hat)), 0.6)
  chk <- drmTMB:::check_biv_phylo_mu_covariance(fit, rho_boundary = 0.98)
  expect_equal(chk$status, "warning")

  # corpairs() still summarises the modelled correlation as a single row.
  phylo_pair <- corpairs(fit, level = "phylogenetic")
  expect_equal(nrow(phylo_pair), 1L)
  expect_true(phylo_pair$modelled)
  expect_equal(phylo_pair$n_values, n_levels)
  expect_equal(phylo_pair$estimate, mean(cor_hat), tolerance = 1e-8)
  expect_equal(phylo_pair$min, min(cor_hat), tolerance = 1e-8)
  expect_equal(phylo_pair$max, max(cor_hat), tolerance = 1e-8)

  # No spurious per-level cor:phylo:* profile targets are generated.
  targets <- profile_targets(fit)
  expect_false(any(startsWith(targets$parm, "cor:phylo:")))
})

test_that("corpairs returns an empty table when no correlations are fitted", {
  dat <- data.frame(y = c(-0.4, 0.1, 0.7, 1.0, 1.3), x = c(-1, 0, 1, 2, 3))
  fit <- drmTMB(bf(y ~ x), family = gaussian(), data = dat)

  pairs <- corpairs(fit)

  expect_equal(nrow(pairs), 0L)
  expect_named(
    pairs,
    c(
      "level",
      "group",
      "block",
      "from_dpar",
      "to_dpar",
      "from_coef",
      "to_coef",
      "from_response",
      "to_response",
      "class",
      "parameter",
      "estimate",
      "min",
      "max",
      "n_values",
      "link_estimate",
      "link_min",
      "link_max",
      "modelled",
      "constant",
      "conf.status",
      "interval_source"
    )
  )
})

# W16D-06-F1 (decision D5): corpairs() carries two flags. `modelled` is the model
# structure (more than one rho12 coefficient); `constant` is the fitted values
# (max - min <= 1e-8, the tolerance DRModels.jl's corpairs_data() shares).

test_that("new_corpair_row() derives constant from a shared absolute tolerance", {
  row <- function(min, max, modelled) {
    new_corpair_row(
      level = "residual", group = NA_character_, block = NA_character_,
      from_dpar = "residual", to_dpar = "residual",
      from_coef = NA_character_, to_coef = NA_character_,
      from_response = "y1", to_response = "y2", class = "residual",
      parameter = "rho12", estimate = (min + max) / 2, min = min, max = max,
      n_values = 10L, link_estimate = 0, link_min = 0, link_max = 0,
      modelled = modelled
    )
  }
  expect_equal(corpairs_constant_tol, 1e-8)
  near <- row(0.4, 0.4 + 1e-9, TRUE)
  expect_true(near$modelled)
  expect_true(near$constant)
  wide <- row(0.4, 0.4 + 1e-6, TRUE)
  expect_true(wide$modelled)
  expect_false(wide$constant)
  expect_false(row(0.4, 0.4, FALSE)$modelled)
  expect_true(row(0.4, 0.4, FALSE)$constant)
  expect_false(row(NA_real_, NA_real_, FALSE)$constant)
})

test_that("corpairs() reports modelled and constant separately for residual rho12", {
  dat <- new_corpairs_biv_data()
  fit_w <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~z1, sigma2 = ~z2, rho12 = ~w),
    family = c(gaussian(), gaussian()), data = dat
  )
  p_w <- corpairs(fit_w)
  expect_true(p_w$modelled)
  expect_false(p_w$constant)
  fit_c <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~z1, sigma2 = ~z2, rho12 = ~1),
    family = c(gaussian(), gaussian()), data = dat
  )
  p_c <- corpairs(fit_c)
  expect_false(p_c$modelled)
  expect_true(p_c$constant)
})

test_that("corpairs() distinguishes constant rho12 ~ 1 from covariate-dependent rho12 ~ w intervals (issue #802)", {
  dat <- new_corpairs_biv_data(n = 140)

  fit_reg <- drmTMB(
    bf(
      mu1 = y1 ~ x,
      mu2 = y2 ~ x,
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~w
    ),
    family = c(gaussian(), gaussian()),
    data = dat
  )
  fit_const <- drmTMB(
    bf(
      mu1 = y1 ~ x,
      mu2 = y2 ~ x,
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1
    ),
    family = c(gaussian(), gaussian()),
    data = dat
  )

  grid <- data.frame(x = 0, w = 0)
  reg_ci <- corpairs(fit_reg, level = "residual", conf.int = TRUE)
  reg_ci_newdata <- corpairs(
    fit_reg,
    level = "residual",
    conf.int = TRUE,
    newdata = grid
  )
  const_ci <- corpairs(
    fit_const,
    level = "residual",
    conf.int = TRUE,
    ystep = 0.30
  )

  expect_true(reg_ci$modelled)
  expect_equal(reg_ci$conf.status, "derived_interval_unavailable")
  expect_equal(reg_ci$interval_source, "not_available")
  expect_true(is.na(reg_ci$profile_target))
  expect_true(is.na(reg_ci$conf.low))
  expect_true(is.na(reg_ci$conf.high))

  expect_identical(reg_ci_newdata, reg_ci)
  expect_error(
    corpairs(fit_reg, level = "residual", conf.int = FALSE, newdata = grid),
    "only used when"
  )

  expect_false(const_ci$modelled)
  expect_equal(const_ci$profile_target, "rho12")
  expect_equal(const_ci$conf.status, "profile")
  expect_equal(const_ci$interval_source, "profile")
  expect_equal(const_ci$conf.method, "profile")
  expect_true(is.finite(const_ci$conf.low))
  expect_true(is.finite(const_ci$conf.high))
  expect_lt(const_ci$conf.low, const_ci$estimate)
  expect_gt(const_ci$conf.high, const_ci$estimate)
})
