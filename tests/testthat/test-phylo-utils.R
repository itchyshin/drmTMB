tiny_ultrametric_tree <- function() {
  structure(
    list(
      edge = matrix(
        c(
          5,
          4,
          4,
          1,
          4,
          2,
          5,
          3
        ),
        byrow = TRUE,
        ncol = 2
      ),
      edge.length = c(1, 1, 1, 2),
      tip.label = c("sp_a", "sp_b", "sp_c"),
      Nnode = 2L
    ),
    class = "phylo"
  )
}

phylo_prior_tmb_data <- function(precision) {
  dummy_matrix <- matrix(0, nrow = 1, ncol = 1)
  dummy_sparse <- Matrix::sparseMatrix(
    i = integer(0),
    j = integer(0),
    x = numeric(0),
    dims = c(1L, 1L)
  )
  c(
    list(
      model_type = 99L,
      # `link_code` selects the binomial link in src/drm_numeric.h (0 = logit,
      # 1 = probit, 2 = cloglog). It is a GLOBAL `DATA_INTEGER`, so TMB reads it
      # for every model_type -- including this synthetic 99L probe, which never
      # uses it. 0L is the inert value. See the contract comment below: this is
      # exactly the "every new DATA_INTEGER must be added here too" case, and
      # omitting it aborts all six MakeADFun() probes in this file with
      # "Error when reading the variable: 'link_code'".
      link_code = 0L,
      y = numeric(1),
      observed_y = 1L,
      observed_y1 = 1L,
      observed_y2 = 1L,
      has_mi = 0L,
      mi_family = 0L,
      mi_col = 0L,
      mi_x = 0,
      mi_successes = 0,
      mi_trials = 1,
      mi_observed = 1L,
      mi_missing_index = 0L,
      has_mi_group = 0L,
      mi_group_index = 0L,
      has_mi_struct = 0L,
      mi_struct_index = 0L,
      mi_struct_value = 0,
      Q_mi_struct = dummy_sparse,
      log_det_Q_mi_struct = 0,
      X_mi = dummy_matrix,
      mi_n_state = 0L,
      X_mi_state_mu = dummy_matrix,
      mi_quad_nodes = 0,
      mi_quad_weights = 1,
      # Second independent Gaussian mi() term (S6 / #963). Inert here.
      has_mi2 = 0L,
      mi_col2 = 0L,
      mi_x2 = 0,
      mi_observed2 = 1L,
      mi_missing_index2 = 0L,
      X_mi2 = dummy_matrix,
      trials = numeric(1),
      weights = 1,
      offset_mu = numeric(1),
      use_gaussian_aggregation = 0L,
      n_agg = 0L,
      agg_n = numeric(1),
      agg_mean_y = numeric(1),
      agg_css = numeric(1),
      X_mu_agg = dummy_matrix,
      X_sigma_agg = dummy_matrix,
      offset_mu_agg = numeric(1),
      offset_sigma_agg = numeric(1),
      V_known = numeric(1),
      V_known_matrix = dummy_matrix,
      V_known_type = 0L,
      y1 = numeric(1),
      y2 = numeric(1),
      X_mu = dummy_matrix,
      use_sparse_X_mu = 0L,
      X_mu_sparse = dummy_sparse,
      X_sigma = dummy_matrix,
      X_nu = dummy_matrix,
      X_zi = dummy_matrix,
      X_sd_mu = dummy_matrix,
      has_sd_mu_model = 0L,
      X_sd_sigma = dummy_matrix,
      has_sd_sigma_model = 0L,
      X_sd_phylo2 = dummy_matrix,
      has_sd_phylo2_model = 0L,
      phylo_mu2_sd_row = 0L,
      sd_phylo2_beta_offset = 0L,
      phylo_mu_sd_row_coef = matrix(-1L, nrow = 1L, ncol = 1L),
      has_sd_phylo_coef_model = 0L,
      sigma_re_sd_row = -1L,
      mesh_spatial_value = 0,
      X_sd_phylo = dummy_matrix,
      has_sd_phylo_model = 0L,
      # Per-group direct-SD ADREPORT is opt-in; see `drm_control(se_group_sd = )`.
      # This hand-built list mirrors the `DATA_*` contract of src/drmTMB.cpp, so
      # every new `DATA_*` field there must be added here too or `MakeADFun()`
      # aborts with "Error when reading the variable".
      report_group_sd = 0L,
      sd_phylo_beta_offset = 0L,
      X_mu1 = dummy_matrix,
      X_mu2 = dummy_matrix,
      X_sigma1 = dummy_matrix,
      X_sigma2 = dummy_matrix,
      X_rho12 = dummy_matrix,
      X_cor_mu = dummy_matrix,
      has_cor_mu_model = 0L,
      n_mu_re_terms = 0L,
      n_mu_re_cors = 0L,
      mu_re_index = matrix(0L, nrow = 1L, ncol = 1L),
      mu_re_value = dummy_matrix,
      mu_re_term = 0L,
      mu_re_dpar = 0L,
      mu_re_pos = 0L,
      mu_re_cor_id = -1L,
      mu_re_pair_index = -1L,
      mu_re_sd_row = -1L,
      n_sigma_re_terms = 0L,
      n_sigma_re_cors = 0L,
      n_mu_sigma_re_cors = 0L,
      sigma_re_index = matrix(0L, nrow = 1L, ncol = 1L),
      sigma_re_value = dummy_matrix,
      sigma_re_term = 0L,
      sigma_re_dpar = 0L,
      sigma_re_cor_id = -1L,
      sigma_re_pair_index = -1L,
      sigma_re_cross_cor = 0L,
      sigma_re_cross_mu = 0L,
      n_zoi_re_terms = 0L,
      zoi_re_index = matrix(0L, nrow = 1L, ncol = 1L),
      zoi_re_value = dummy_matrix,
      zoi_re_term = 0L,
      n_coi_re_terms = 0L,
      coi_re_index = matrix(0L, nrow = 1L, ncol = 1L),
      coi_re_value = dummy_matrix,
      coi_re_term = 0L,
      n_nu_re_terms = 0L,
      nu_re_index = matrix(0L, nrow = 1L, ncol = 1L),
      nu_re_value = dummy_matrix,
      nu_re_term = 0L,
      has_phylo_mu = 0L,
      has_phylo_mu_q2_covariance = 0L,
      phylo_mu_sd_row = 0L,
      phylo_mu_node_index = 0L,
      phylo_mu_value = dummy_matrix,
      phylo_mu_block_id = 0L,
      phylo_mu_dpar = 0L,
      phylo_mu_response = 0L,
      phylo_mu_n_blocks = 0L,
      Q_phylo = precision$precision,
      log_det_Q_phylo = precision$log_det_precision,
      has_temporal_mu = 0L,
      temporal_mu_node_index = 0L,
      temporal_mu_series_start = 0L,
      temporal_mu_gap = 0L,
      temporal_mu_elapsed_gap = 0,
      temporal_mu_structure = 0L,
      has_phylo_mu2 = 0L,
      phylo_mu2_node_index = 0L,
      phylo_mu2_value = dummy_matrix,
      Q_phylo2 = precision$precision,
      log_det_Q_phylo2 = precision$log_det_precision,
      has_mesh_spatial_mu = 0L,
      A_mesh_spatial = dummy_sparse,
      Q_mesh_spatial = dummy_sparse,
      log_det_Q_mesh_spatial = 0,
      # Global fixed-effect prior inputs are empty for these phylogeny probes.
      prior_beta_block = integer(0),
      prior_beta_index = integer(0),
      prior_beta_mean = numeric(0),
      prior_beta_sd = numeric(0),
      prior_beta_normalized = integer(0),
      prior_beta_df = numeric(0),
      # The SD-prior data are also global TMB inputs; empty vectors keep
      # these hand-built phylogeny probes unpenalized.
      prior_sd_index = integer(0),
      prior_sd_dpar = integer(0),
      prior_sd_shape = numeric(0),
      prior_sd_rate = numeric(0),
      prior_sd_lgamma = numeric(0),
      # Bivariate residual-correlation prior inputs are likewise empty.
      prior_cor_parameter = integer(0),
      prior_cor_index = integer(0),
      prior_cor_eta = numeric(0),
      prior_cor_guard = numeric(0),
      prior_cor_log_normalizer = numeric(0),
      penalize_phylo = 0L,
      phylo_sd_penalty_rate = numeric(0),
      phylo_cor_penalty_sd = numeric(0),
      use_logsigma_clamp = 1L,
      logsigma_clamp = c(-12, 12, 3),
      qgt2_corr_parameterization = 0L,
      use_mspl = 0L,
      mspl_c_n = 0,
      mspl_q = 0L
    ),
    drmTMB:::empty_labelled_covariance_block_tmb_data()
  )
}

phylo_correlated_prior_tmb_data <- function(precision, covariance) {
  data <- phylo_prior_tmb_data(precision)
  data$model_type <- 94L
  data$re_cov_probe_covariance <- covariance
  data
}

phylo_prior_tmb_parameters <- function(effect, log_sd) {
  list(
    beta_mu = 0,
    beta_sigma = 0,
    beta_nu = 0,
    beta_zi = 0,
    beta_zoi = 0,
    beta_coi = 0,
    theta_ord = 0,
    beta_sd_mu = 0,
    beta_sd_sigma = 0,
    beta_mu1 = 0,
    beta_mu2 = 0,
    beta_sigma1 = 0,
    beta_sigma2 = 0,
    beta_rho12 = 0,
    beta_cor_mu = 0,
    beta_mi = 0,
    log_sigma_mi = 0,
    x_miss = 0,
    beta_mi2 = 0,
    log_sigma_mi2 = 0,
    x_miss2 = 0,
    u_mi_group = 0,
    log_sd_mi_group = 0,
    u_mi_struct = 0,
    log_sd_mi_struct = 0,
    u_mu = 0,
    log_sd_mu = 0,
    eta_cor_mu = 0,
    eta_cor_mu_sigma = 0,
    eta_cor_sigma = 0,
    u_sigma = 0,
    log_sd_sigma = 0,
    u_zoi = 0,
    log_sd_zoi = 0,
    u_coi = 0,
    log_sd_coi = 0,
    u_nu = 0,
    log_sd_nu = 0,
    u_phylo = unname(effect),
    u_temporal = 0,
    log_sd_temporal = 0,
    theta_temporal = 0,
    u_re_cov = 0,
    log_sd_re_cov = 0,
    theta_re_cov = 0,
    u_re_cov_probe = 0,
    log_sd_phylo = log_sd,
    u_phylo2 = 0,
    log_sd_phylo2 = 0,
    theta_phylo = 0,
    eta_cor_phylo = 0
  )
}

phylo_correlated_prior_tmb_parameters <- function(effect) {
  parameters <- phylo_prior_tmb_parameters(
    rep(0, nrow(effect)),
    log_sd = 0
  )
  parameters$u_re_cov_probe <- as.numeric(effect)
  parameters
}

phylo_q4_parameterized_prior_tmb_parameters <- function(effect, log_sd, theta) {
  parameters <- phylo_prior_tmb_parameters(
    rep(0, nrow(effect)),
    log_sd = log_sd
  )
  parameters$u_re_cov_probe <- as.numeric(effect)
  parameters$theta_phylo <- theta
  parameters
}

tmb_unstructured_corr_matrix <- function(theta) {
  q <- (1 + sqrt(1 + 8 * length(theta))) / 2
  stopifnot(q == as.integer(q))
  L <- diag(as.integer(q))
  lower <- which(lower.tri(L), arr.ind = TRUE)
  lower <- lower[order(lower[, "row"], lower[, "col"]), , drop = FALSE]
  L[lower] <- theta
  stats::cov2cor(L %*% t(L))
}

corr_to_tmb_unstructured_theta <- function(corr) {
  lower <- t(chol(corr))
  lower <- diag(1 / diag(lower), nrow = nrow(lower)) %*% lower
  index <- which(lower.tri(lower), arr.ind = TRUE)
  index <- index[order(index[, "row"], index[, "col"]), , drop = FALSE]
  lower[index]
}

partial_correlation_cholesky_corr_matrix <- function(eta) {
  q <- (1 + sqrt(1 + 8 * length(eta))) / 2
  stopifnot(q == as.integer(q))
  q <- as.integer(q)
  partial <- tanh(eta)
  lower <- matrix(0, nrow = q, ncol = q)
  lower[1L, 1L] <- 1
  pos <- 1L
  for (row in seq.int(2L, q)) {
    remaining <- 1
    for (col in seq_len(row - 1L)) {
      value <- partial[[pos]]
      lower[row, col] <- value * sqrt(remaining)
      remaining <- remaining * (1 - value^2)
      pos <- pos + 1L
    }
    lower[row, row] <- sqrt(remaining)
  }
  corr <- lower %*% t(lower)
  diag(corr) <- 1
  corr
}

test_that("q>2 correlation parameterization override stays hidden and validated", {
  old <- options(drmTMB.internal.qgt2_corr_parameterization = NULL)
  on.exit(options(old), add = TRUE)

  expect_equal(drmTMB:::drm_qgt2_corr_parameterization(), 0L)
  options(drmTMB.internal.qgt2_corr_parameterization = "unstructured")
  expect_equal(drmTMB:::drm_qgt2_corr_parameterization(), 0L)
  options(drmTMB.internal.qgt2_corr_parameterization = "partial_cholesky")
  expect_equal(drmTMB:::drm_qgt2_corr_parameterization(), 1L)
  options(drmTMB.internal.qgt2_corr_parameterization = 1L)
  expect_equal(drmTMB:::drm_qgt2_corr_parameterization(), 1L)
  options(drmTMB.internal.qgt2_corr_parameterization = "public")
  expect_error(
    drmTMB:::drm_qgt2_corr_parameterization(),
    "Invalid internal q>2 correlation parameterization"
  )
})

dense_zero_mvn_nll <- function(values, covariance) {
  chol_covariance <- chol(covariance)
  standardized <- backsolve(chol_covariance, values, transpose = TRUE)
  0.5 *
    (length(values) *
      log(2 * pi) +
      2 * sum(log(diag(chol_covariance))) +
      sum(standardized^2))
}

phylo_corpair_loading_covariance <- function(A, rho, sd1 = 1, sd2 = 1) {
  n <- nrow(A)
  stopifnot(length(rho) == n)
  c_load <- sqrt((1 + rho) / 2)
  d_load <- sqrt((1 - rho) / 2)
  loading <- rbind(
    cbind(sd1 * diag(c_load), sd1 * diag(d_load)),
    cbind(sd2 * diag(c_load), -sd2 * diag(d_load))
  )
  loading %*% kronecker(diag(2), A) %*% t(loading)
}

test_that("validate_phylo_tree checks ultrametric trees and observed species", {
  tree <- tiny_ultrametric_tree()

  info <- drmTMB:::validate_phylo_tree(
    tree,
    species = c("sp_b", "sp_a", "sp_b")
  )

  expect_equal(info$n_tip, 3L)
  expect_equal(info$n_node, 2L)
  expect_equal(info$root, 5L)
  expect_equal(info$height, 2)
  expect_equal(info$tip_label, c("sp_a", "sp_b", "sp_c"))
  expect_equal(info$species_levels, c("sp_b", "sp_a"))
  expect_equal(info$species_index, c(2L, 1L))
  expect_equal(info$observation_species_index, c(1L, 2L, 1L))
  expect_equal(info$node_depth[1:5], c(2, 2, 2, 1, 0))
})

test_that("drm_phylo_tip_covariance builds a dense Brownian comparator", {
  tree <- tiny_ultrametric_tree()

  expected_correlation <- matrix(
    c(
      1,
      0.5,
      0,
      0.5,
      1,
      0,
      0,
      0,
      1
    ),
    nrow = 3,
    byrow = TRUE,
    dimnames = list(tree$tip.label, tree$tip.label)
  )

  observed_correlation <- drmTMB:::drm_phylo_tip_covariance(tree)
  observed_covariance <- drmTMB:::drm_phylo_tip_covariance(
    tree,
    species = c("sp_c", "sp_a"),
    correlation = FALSE
  )

  expect_equal(observed_correlation, expected_correlation)
  expect_equal(
    observed_covariance,
    matrix(
      c(2, 0, 0, 2),
      nrow = 2,
      dimnames = list(c("sp_c", "sp_a"), c("sp_c", "sp_a"))
    )
  )
})

test_that("drm_phylo_augmented_precision matches the dense Brownian comparator", {
  tree <- tiny_ultrametric_tree()
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  raw_precision <- drmTMB:::drm_phylo_augmented_precision(
    tree,
    correlation = FALSE
  )
  expected_raw_q <- matrix(
    c(
      1,
      0,
      0,
      -1,
      0,
      1,
      0,
      -1,
      0,
      0,
      0.5,
      0,
      -1,
      -1,
      0,
      3
    ),
    nrow = 4,
    byrow = TRUE,
    dimnames = list(
      c("sp_a", "sp_b", "sp_c", "node4"),
      c("sp_a", "sp_b", "sp_c", "node4")
    )
  )
  expected_q <- 2 * expected_raw_q
  covariance <- solve(as.matrix(precision$precision))
  tip_covariance <- covariance[
    precision$tip_node_index,
    precision$tip_node_index
  ]
  raw_covariance <- solve(as.matrix(raw_precision$precision))
  raw_tip_covariance <- raw_covariance[
    raw_precision$tip_node_index,
    raw_precision$tip_node_index
  ]

  expect_s4_class(precision$precision, "dgCMatrix")
  expect_equal(as.matrix(raw_precision$precision), expected_raw_q)
  expect_equal(as.matrix(precision$precision), expected_q)
  expect_equal(raw_precision$log_det_precision, -log(2), tolerance = 1e-12)
  expect_equal(precision$log_det_precision, log(8), tolerance = 1e-12)
  log_det <- as.numeric(
    determinant(as.matrix(precision$precision), logarithm = TRUE)$modulus
  )
  expect_equal(
    precision$log_det_precision,
    log_det,
    tolerance = 1e-10
  )
  expect_equal(
    tip_covariance,
    drmTMB:::drm_phylo_tip_covariance(tree),
    tolerance = 1e-12
  )
  expect_equal(
    raw_tip_covariance,
    drmTMB:::drm_phylo_tip_covariance(tree, correlation = FALSE),
    tolerance = 1e-12
  )
})

test_that("default phylogenetic covariance is invariant to branch-length units", {
  tree <- tiny_ultrametric_tree()
  scaled_tree <- tree
  scaled_tree$edge.length <- 100 * tree$edge.length

  covariance <- drmTMB:::drm_phylo_tip_covariance(tree)
  scaled_covariance <- drmTMB:::drm_phylo_tip_covariance(scaled_tree)
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  scaled_precision <- drmTMB:::drm_phylo_augmented_precision(scaled_tree)

  expect_equal(unname(diag(covariance)), rep(1, length(tree$tip.label)))
  expect_equal(scaled_covariance, covariance, tolerance = 1e-12)
  expect_equal(scaled_precision$precision, precision$precision, tolerance = 1e-12)
  expect_equal(scaled_precision$log_det_precision, precision$log_det_precision,
    tolerance = 1e-12
  )
  expect_equal(scaled_precision$height, 100 * precision$height)

  # A raw Brownian covariance is the contrasting convention: its units change.
  raw_covariance <- drmTMB:::drm_phylo_tip_covariance(tree, correlation = FALSE)
  scaled_raw_covariance <- drmTMB:::drm_phylo_tip_covariance(
    scaled_tree, correlation = FALSE
  )
  expect_equal(scaled_raw_covariance, 100 * raw_covariance, tolerance = 1e-12)
  expect_false(isTRUE(all.equal(scaled_raw_covariance, raw_covariance)))
})

tiny_non_ultrametric_tree <- function() {
  tree <- tiny_ultrametric_tree()
  # Shorten the sp_a branch so root-to-tip depths differ (1.5, 2, 2).
  tree$edge.length <- c(1, 0.5, 1, 2)
  tree
}

test_that("drm_phylo_tip_covariance validates the correlation flag", {
  tree <- tiny_ultrametric_tree()
  expect_error(
    drmTMB:::drm_phylo_tip_covariance(tree, correlation = c(TRUE, FALSE)),
    "must be"
  )
  expect_error(
    drmTMB:::drm_phylo_tip_covariance(tree, correlation = NA),
    "must be"
  )
})

test_that("non-ultrametric Brownian trees succeed on the raw scale", {
  tree <- tiny_non_ultrametric_tree()

  # correlation = TRUE still requires ultrametricity (single height scaling).
  expect_error(
    drmTMB:::drm_phylo_tip_covariance(tree, correlation = TRUE),
    "ultrametric"
  )
  expect_error(
    drmTMB:::drm_phylo_augmented_precision(tree, correlation = TRUE),
    "ultrametric"
  )

  # correlation = FALSE is a valid Brownian prior for a non-ultrametric tree.
  covariance <- drmTMB:::drm_phylo_tip_covariance(tree, correlation = FALSE)
  precision <- drmTMB:::drm_phylo_augmented_precision(tree, correlation = FALSE)

  # The raw tip covariance equals shared root-to-tip path length: sp_a depth is
  # 1.5, and sp_a/sp_b share ancestor node 4 at depth 1.
  expected <- matrix(
    c(
      1.5, 1, 0,
      1, 2, 0,
      0, 0, 2
    ),
    nrow = 3,
    byrow = TRUE,
    dimnames = list(
      c("sp_a", "sp_b", "sp_c"),
      c("sp_a", "sp_b", "sp_c")
    )
  )
  expect_equal(covariance, expected, tolerance = 1e-12)

  inverted <- solve(as.matrix(precision$precision))
  tip_covariance <- inverted[
    precision$tip_node_index,
    precision$tip_node_index
  ]
  expect_equal(tip_covariance, covariance, tolerance = 1e-10)
})

test_that("drm_phylo_augmented_precision maps observed species to augmented nodes", {
  tree <- tiny_ultrametric_tree()
  species <- c("sp_c", "sp_a", "sp_c", "sp_b")

  precision <- drmTMB:::drm_phylo_augmented_precision(tree, species = species)

  expect_equal(precision$tip_label, c("sp_a", "sp_b", "sp_c"))
  expect_equal(precision$species_levels, c("sp_c", "sp_a", "sp_b"))
  expect_equal(precision$species_tip_index, c(3L, 1L, 2L))
  expect_equal(
    precision$species_node_index,
    c(sp_c = 3L, sp_a = 1L, sp_b = 2L)
  )
  expect_equal(precision$observation_species_index, c(1L, 2L, 1L, 3L))
})

test_that("drm_phylo_augmented_precision is invariant to edge order", {
  tree <- tiny_ultrametric_tree()
  reordered <- tree
  order <- c(4, 2, 1, 3)
  reordered$edge <- reordered$edge[order, , drop = FALSE]
  reordered$edge.length <- reordered$edge.length[order]

  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  reordered_precision <- drmTMB:::drm_phylo_augmented_precision(reordered)

  expect_equal(
    as.matrix(reordered_precision$precision)[
      precision$node_labels,
      precision$node_labels
    ],
    as.matrix(precision$precision),
    tolerance = 1e-12
  )
  expect_equal(
    reordered_precision$log_det_precision,
    precision$log_det_precision,
    tolerance = 1e-12
  )
})

test_that("drm_phylo_augmented_precision handles ultrametric polytomies", {
  tree <- structure(
    list(
      edge = matrix(c(4, 1, 4, 2, 4, 3), byrow = TRUE, ncol = 2),
      edge.length = c(1, 1, 1),
      tip.label = c("sp_a", "sp_b", "sp_c"),
      Nnode = 1L
    ),
    class = "phylo"
  )

  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  expected_precision <- diag(3)
  dimnames(expected_precision) <- list(tree$tip.label, tree$tip.label)

  expect_equal(as.matrix(precision$precision), expected_precision)
  expect_equal(
    solve(as.matrix(precision$precision)),
    drmTMB:::drm_phylo_tip_covariance(tree),
    tolerance = 1e-12
  )
})

test_that("drm_phylo_precision_nll matches the augmented Gaussian density", {
  tree <- tiny_ultrametric_tree()
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  effect <- c(sp_a = 0.2, sp_b = -0.1, sp_c = 0.35, node4 = 0.05)
  log_sd <- log(0.7)
  quadratic <- sum(effect * as.numeric(precision$precision %*% effect))
  expected <- 0.5 *
    (length(effect) *
      log(2 * pi) +
      2 * length(effect) * log_sd -
      precision$log_det_precision +
      exp(-2 * log_sd) * quadratic)
  edge_quadratic <- precision$height *
    ((effect[["node4"]] - 0)^2 /
      1 +
      (effect[["sp_a"]] - effect[["node4"]])^2 / 1 +
      (effect[["sp_b"]] - effect[["node4"]])^2 / 1 +
      (effect[["sp_c"]] - 0)^2 / 2)

  expect_equal(quadratic, edge_quadratic, tolerance = 1e-12)
  expect_equal(
    drmTMB:::drm_phylo_precision_nll(effect, precision, log_sd = log_sd),
    expected,
    tolerance = 1e-12
  )
  expect_error(
    drmTMB:::drm_phylo_precision_nll(effect[-1], precision),
    "matching"
  )
  expect_error(
    drmTMB:::drm_phylo_precision_nll(effect, precision, log_sd = NA_real_),
    "finite numeric scalar"
  )
})

test_that("correlated phylogenetic precision algebra handles q=4 states", {
  tree <- tiny_ultrametric_tree()
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  effect <- matrix(
    c(
      0.20,
      -0.10,
      0.35,
      0.05,
      -0.15,
      0.12,
      0.28,
      -0.04,
      0.05,
      0.18,
      -0.08,
      0.09,
      0.11,
      -0.07,
      0.16,
      -0.02
    ),
    nrow = nrow(precision$precision),
    dimnames = list(
      rownames(precision$precision),
      c("mu1", "mu2", "sigma1", "sigma2")
    )
  )
  sd_state <- c(0.65, 0.45, 0.30, 0.25)
  correlation <- matrix(
    c(
      1.00,
      0.20,
      -0.10,
      0.12,
      0.20,
      1.00,
      0.15,
      -0.08,
      -0.10,
      0.15,
      1.00,
      0.22,
      0.12,
      -0.08,
      0.22,
      1.00
    ),
    nrow = 4L
  )
  covariance <- diag(sd_state) %*% correlation %*% diag(sd_state)
  dense_covariance <- kronecker(
    covariance,
    solve(as.matrix(precision$precision))
  )

  expect_equal(
    drmTMB:::drm_phylo_correlated_precision_nll(
      effect,
      precision,
      covariance
    ),
    dense_zero_mvn_nll(as.numeric(effect), dense_covariance),
    tolerance = 1e-10
  )

  independent_covariance <- diag(sd_state[1:2]^2)
  expect_equal(
    drmTMB:::drm_phylo_correlated_precision_nll(
      effect[, 1:2],
      precision,
      independent_covariance
    ),
    drmTMB:::drm_phylo_precision_nll(
      effect[, 1],
      precision,
      log_sd = log(sd_state[[1L]])
    ) +
      drmTMB:::drm_phylo_precision_nll(
        effect[, 2],
        precision,
        log_sd = log(sd_state[[2L]])
      ),
    tolerance = 1e-10
  )
  expect_error(
    drmTMB:::drm_phylo_correlated_precision_nll(
      effect[, 1:2],
      precision,
      covariance
    ),
    "matching"
  )
  expect_error(
    drmTMB:::drm_phylo_correlated_precision_nll(
      effect,
      precision,
      diag(c(1, -1, 1, 1))
    ),
    "positive definite"
  )
})

test_that("TMB correlated phylogenetic prior branch matches q=4 R algebra", {
  tree <- tiny_ultrametric_tree()
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  effect <- matrix(
    c(
      0.20,
      -0.10,
      0.35,
      0.05,
      -0.15,
      0.12,
      0.28,
      -0.04,
      0.05,
      0.18,
      -0.08,
      0.09,
      0.11,
      -0.07,
      0.16,
      -0.02
    ),
    nrow = nrow(precision$precision),
    dimnames = list(
      rownames(precision$precision),
      c("mu1", "mu2", "sigma1", "sigma2")
    )
  )
  sd_state <- c(0.65, 0.45, 0.30, 0.25)
  correlation <- matrix(
    c(
      1.00,
      0.20,
      -0.10,
      0.12,
      0.20,
      1.00,
      0.15,
      -0.08,
      -0.10,
      0.15,
      1.00,
      0.22,
      0.12,
      -0.08,
      0.22,
      1.00
    ),
    nrow = 4L
  )
  covariance <- diag(sd_state) %*% correlation %*% diag(sd_state)

  obj <- TMB::MakeADFun(
    data = phylo_correlated_prior_tmb_data(precision, covariance),
    parameters = phylo_correlated_prior_tmb_parameters(effect),
    DLL = "drmTMB",
    silent = TRUE
  )
  report <- obj$report()

  expect_equal(
    obj$fn(obj$par),
    drmTMB:::drm_phylo_correlated_precision_nll(
      effect,
      precision,
      covariance
    ),
    tolerance = 1e-10
  )
  expect_true(all(is.finite(obj$gr(obj$par))))
  expect_equal(
    report$quadratic_matrix,
    unname(crossprod(effect, as.matrix(precision$precision %*% effect))),
    tolerance = 1e-10
  )
})

test_that("TMB phylogenetic q4 parameter scaffold matches q=4 R algebra", {
  tree <- tiny_ultrametric_tree()
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  effect <- matrix(
    c(
      0.20,
      -0.10,
      0.35,
      0.05,
      -0.30,
      0.15,
      0.10,
      -0.20,
      0.08,
      -0.04,
      0.12,
      0.02,
      0.11,
      -0.07,
      0.16,
      -0.02
    ),
    nrow = nrow(precision$precision),
    dimnames = list(
      rownames(precision$precision),
      c("mu1", "mu2", "sigma1", "sigma2")
    )
  )
  log_sd <- log(c(0.65, 0.45, 0.30, 0.25))
  theta <- c(0.20, -0.10, 0.12, 0.15, -0.08, 0.22)
  corr <- tmb_unstructured_corr_matrix(theta)
  covariance <- diag(exp(log_sd)) %*% corr %*% diag(exp(log_sd))

  data <- phylo_prior_tmb_data(precision)
  data$model_type <- 93L
  obj <- TMB::MakeADFun(
    data = data,
    parameters = phylo_q4_parameterized_prior_tmb_parameters(
      effect,
      log_sd,
      theta
    ),
    DLL = "drmTMB",
    silent = TRUE
  )
  report <- obj$report()

  expect_equal(
    obj$fn(obj$par),
    drmTMB:::drm_phylo_correlated_precision_nll(
      effect,
      precision,
      covariance
    ),
    tolerance = 1e-10
  )
  expect_true(all(is.finite(obj$gr(obj$par))))
  expect_equal(report$sd_phylo, exp(log_sd), tolerance = 1e-12)
  expect_equal(report$theta_phylo, theta, tolerance = 1e-12)
  expect_equal(report$phylo_q4_corr, corr, tolerance = 1e-12)
  expect_equal(report$phylo_q4_covariance, covariance, tolerance = 1e-12)
  expect_equal(
    report$quadratic_matrix,
    unname(crossprod(effect, as.matrix(precision$precision %*% effect))),
    tolerance = 1e-10
  )
})

test_that("TMB phylogenetic q4 parameter scaffold matches q=8 R algebra", {
  tree <- tiny_ultrametric_tree()
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  effect <- matrix(
    c(
      0.20,
      -0.10,
      0.35,
      0.05,
      -0.30,
      0.15,
      0.10,
      -0.20,
      0.08,
      -0.04,
      0.12,
      0.02,
      0.11,
      -0.07,
      0.16,
      -0.02,
      0.18,
      -0.09,
      0.07,
      0.03,
      -0.14,
      0.06,
      0.09,
      -0.05,
      0.04,
      -0.11,
      0.13,
      -0.06,
      0.15,
      -0.03,
      0.05,
      -0.08
    ),
    nrow = nrow(precision$precision),
    dimnames = list(
      rownames(precision$precision),
      paste0("state", seq_len(8L))
    )
  )
  log_sd <- log(c(0.80, 0.65, 0.55, 0.45, 0.38, 0.32, 0.28, 0.24))
  n_theta <- choose(ncol(effect), 2L)
  finite_mild <- c(
    0.08,
    -0.05,
    0.06,
    0.04,
    -0.03,
    0.05,
    -0.07,
    0.02,
    -0.04,
    0.03,
    0.06,
    -0.02,
    0.05,
    -0.03,
    0.04,
    -0.05,
    0.04,
    -0.02,
    0.03,
    -0.01,
    0.02,
    0.05,
    -0.04,
    0.03,
    -0.02,
    0.02,
    -0.01,
    0.04
  )
  stopifnot(length(finite_mild) == n_theta)
  theta_cases <- list(
    zero = rep(0, n_theta),
    finite_mild = finite_mild,
    finite_alternating = rep(
      c(-0.06, 0.035, 0.075, -0.025, 0.015, -0.045, 0.055),
      length.out = n_theta
    ),
    finite_ramp = seq(-0.09, 0.08, length.out = n_theta)
  )

  for (theta in theta_cases) {
    corr <- tmb_unstructured_corr_matrix(theta)
    covariance <- diag(exp(log_sd)) %*% corr %*% diag(exp(log_sd))
    quadratic_matrix <- unname(
      crossprod(effect, as.matrix(precision$precision %*% effect))
    )
    covariance_inverse <- chol2inv(chol(covariance))
    quadratic <- sum(covariance_inverse * quadratic_matrix)
    log_det_covariance <- as.numeric(
      determinant(covariance, logarithm = TRUE)$modulus
    )
    n_node <- nrow(effect)
    q <- ncol(effect)
    manual_nll <- 0.5 *
      (n_node *
        q *
        log(2 * pi) +
        n_node * log_det_covariance -
        q * precision$log_det_precision +
        quadratic)

    data <- phylo_prior_tmb_data(precision)
    data$model_type <- 93L
    obj <- TMB::MakeADFun(
      data = data,
      parameters = phylo_q4_parameterized_prior_tmb_parameters(
        effect,
        log_sd,
        theta
      ),
      DLL = "drmTMB",
      silent = TRUE
    )
    report <- obj$report()

    expect_equal(obj$fn(obj$par), manual_nll, tolerance = 1e-10)
    expect_equal(
      obj$fn(obj$par),
      drmTMB:::drm_phylo_correlated_precision_nll(
        effect,
        precision,
        covariance
      ),
      tolerance = 1e-10
    )
    expect_false(any(!is.finite(obj$gr(obj$par))))
    expect_equal(report$sd_phylo, exp(log_sd), tolerance = 1e-12)
    expect_equal(report$theta_phylo, theta, tolerance = 1e-12)
    expect_equal(report$phylo_q4_corr, corr, tolerance = 1e-12)
    expect_equal(report$phylo_q4_covariance, covariance, tolerance = 1e-12)
    expect_equal(
      report$log_det_covariance,
      log_det_covariance,
      tolerance = 1e-10
    )
    expect_equal(report$quadratic, quadratic, tolerance = 1e-10)
    expect_equal(report$quadratic_matrix, quadratic_matrix, tolerance = 1e-10)
  }
})

test_that("TMB q>2 partial-correlation parameterization matches q=8 R algebra", {
  tree <- tiny_ultrametric_tree()
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  effect <- matrix(
    c(
      0.20,
      -0.10,
      0.35,
      0.05,
      -0.30,
      0.15,
      0.10,
      -0.20,
      0.08,
      -0.04,
      0.12,
      0.02,
      0.11,
      -0.07,
      0.16,
      -0.02,
      0.18,
      -0.09,
      0.07,
      0.03,
      -0.14,
      0.06,
      0.09,
      -0.05,
      0.04,
      -0.11,
      0.13,
      -0.06,
      0.15,
      -0.03,
      0.05,
      -0.08
    ),
    nrow = nrow(precision$precision),
    dimnames = list(
      rownames(precision$precision),
      paste0("state", seq_len(8L))
    )
  )
  log_sd <- log(c(0.80, 0.65, 0.55, 0.45, 0.38, 0.32, 0.28, 0.24))
  n_theta <- choose(ncol(effect), 2L)
  eta_cases <- list(
    zero = rep(0, n_theta),
    finite_mild = rep(
      c(0.08, -0.05, 0.06, 0.04, -0.03, 0.05, -0.07),
      length.out = n_theta
    ),
    finite_ramp = seq(-0.09, 0.08, length.out = n_theta)
  )

  for (eta in eta_cases) {
    corr <- partial_correlation_cholesky_corr_matrix(eta)
    covariance <- diag(exp(log_sd)) %*% corr %*% diag(exp(log_sd))
    quadratic_matrix <- unname(
      crossprod(effect, as.matrix(precision$precision %*% effect))
    )
    covariance_inverse <- chol2inv(chol(covariance))
    quadratic <- sum(covariance_inverse * quadratic_matrix)
    log_det_covariance <- as.numeric(
      determinant(covariance, logarithm = TRUE)$modulus
    )
    n_node <- nrow(effect)
    q <- ncol(effect)
    manual_nll <- 0.5 *
      (n_node *
        q *
        log(2 * pi) +
        n_node * log_det_covariance -
        q * precision$log_det_precision +
        quadratic)

    data <- phylo_prior_tmb_data(precision)
    data$model_type <- 93L
    data$qgt2_corr_parameterization <- 1L
    partial_obj <- TMB::MakeADFun(
      data = data,
      parameters = phylo_q4_parameterized_prior_tmb_parameters(
        effect,
        log_sd,
        eta
      ),
      DLL = "drmTMB",
      silent = TRUE
    )
    partial_report <- partial_obj$report()

    expect_equal(partial_obj$fn(partial_obj$par), manual_nll, tolerance = 1e-10)
    expect_equal(
      partial_obj$fn(partial_obj$par),
      drmTMB:::drm_phylo_correlated_precision_nll(
        effect,
        precision,
        covariance
      ),
      tolerance = 1e-10
    )
    expect_false(any(!is.finite(partial_obj$gr(partial_obj$par))))
    expect_equal(partial_report$sd_phylo, exp(log_sd), tolerance = 1e-12)
    expect_equal(partial_report$theta_phylo, eta, tolerance = 1e-12)
    expect_equal(partial_report$phylo_q4_corr, corr, tolerance = 1e-12)
    expect_equal(
      partial_report$phylo_q4_covariance,
      covariance,
      tolerance = 1e-12
    )
    expect_equal(
      partial_report$log_det_covariance,
      log_det_covariance,
      tolerance = 1e-10
    )
    expect_equal(partial_report$quadratic, quadratic, tolerance = 1e-10)
    expect_equal(
      partial_report$quadratic_matrix,
      quadratic_matrix,
      tolerance = 1e-10
    )

    unstructured_theta <- corr_to_tmb_unstructured_theta(corr)
    unstructured_data <- phylo_prior_tmb_data(precision)
    unstructured_data$model_type <- 93L
    unstructured_obj <- TMB::MakeADFun(
      data = unstructured_data,
      parameters = phylo_q4_parameterized_prior_tmb_parameters(
        effect,
        log_sd,
        unstructured_theta
      ),
      DLL = "drmTMB",
      silent = TRUE
    )
    unstructured_report <- unstructured_obj$report()

    expect_equal(
      tmb_unstructured_corr_matrix(unstructured_theta),
      corr,
      tolerance = 1e-12
    )
    expect_equal(
      unstructured_obj$fn(unstructured_obj$par),
      partial_obj$fn(partial_obj$par),
      tolerance = 1e-10
    )
    expect_equal(
      unstructured_report$phylo_q4_corr,
      partial_report$phylo_q4_corr,
      tolerance = 1e-12
    )
    expect_equal(
      unstructured_report$phylo_q4_covariance,
      partial_report$phylo_q4_covariance,
      tolerance = 1e-12
    )
    expect_equal(
      unstructured_report$log_det_covariance,
      partial_report$log_det_covariance,
      tolerance = 1e-10
    )
    expect_equal(
      unstructured_report$quadratic,
      partial_report$quadratic,
      tolerance = 1e-10
    )
  }
})

test_that("planned phylogenetic corpair loading contract is positive definite", {
  A <- drmTMB:::drm_phylo_tip_covariance(tiny_ultrametric_tree())
  rho <- c(sp_a = -0.65, sp_b = 0.10, sp_c = 0.70)
  sd1 <- 0.8
  sd2 <- 0.45
  covariance <- phylo_corpair_loading_covariance(A, rho, sd1 = sd1, sd2 = sd2)
  n <- nrow(A)

  local_cor <- diag(covariance[seq_len(n), n + seq_len(n), drop = FALSE]) /
    sqrt(
      diag(covariance[seq_len(n), seq_len(n), drop = FALSE]) *
        diag(covariance[n + seq_len(n), n + seq_len(n), drop = FALSE])
    )
  constant_rho <- rep(0.35, n)
  constant_covariance <- phylo_corpair_loading_covariance(
    A,
    constant_rho,
    sd1 = sd1,
    sd2 = sd2
  )
  expected_constant <- rbind(
    cbind(sd1^2 * A, sd1 * sd2 * constant_rho[[1L]] * A),
    cbind(sd1 * sd2 * constant_rho[[1L]] * A, sd2^2 * A)
  )

  expect_true(isSymmetric(covariance))
  expect_gt(
    min(eigen(covariance, symmetric = TRUE, only.values = TRUE)$values),
    0
  )
  expect_equal(local_cor, unname(rho), tolerance = 1e-12)
  expect_equal(
    unname(constant_covariance),
    unname(expected_constant),
    tolerance = 1e-12
  )
  expect_false(isTRUE(all.equal(
    covariance[seq_len(n), seq_len(n), drop = FALSE],
    sd1^2 * A
  )))
})

test_that("phylogenetic q=4 endpoint pair scaffold stays planned", {
  pairs <- drmTMB:::drm_phylo_q4_endpoint_pairs(
    group = "species",
    responses = c("body_mass", "litter_size")
  )

  expect_equal(nrow(pairs), 6L)
  expect_equal(pairs$level, rep("phylogenetic", 6L))
  expect_equal(pairs$group, rep("species", 6L))
  expect_equal(pairs$block, rep("phylo", 6L))
  expect_equal(
    pairs$from_dpar,
    c("mu1", "mu1", "mu1", "mu2", "mu2", "sigma1")
  )
  expect_equal(
    pairs$to_dpar,
    c("mu2", "sigma1", "sigma2", "sigma1", "sigma2", "sigma2")
  )
  expect_equal(
    pairs$class,
    c(
      "mean-mean",
      "mean-scale",
      "mean-scale",
      "mean-scale",
      "mean-scale",
      "scale-scale"
    )
  )
  expect_equal(
    pairs$from_response,
    c(
      "body_mass",
      "body_mass",
      "body_mass",
      "litter_size",
      "litter_size",
      "body_mass"
    )
  )
  expect_equal(
    pairs$to_response,
    c(
      "litter_size",
      "body_mass",
      "litter_size",
      "body_mass",
      "litter_size",
      "litter_size"
    )
  )
  expect_equal(pairs$modelled, rep(FALSE, 6L))
  expect_equal(pairs$status, rep("planned", 6L))
  expect_equal(
    pairs$support_note,
    rep("planned_bivariate_phylogenetic_q4", 6L)
  )
  expect_false(any(grepl("rho12", pairs$parameter, fixed = TRUE)))
  expect_error(
    drmTMB:::drm_phylo_q4_endpoint_pairs(group = ""),
    "non-empty"
  )
  expect_error(
    drmTMB:::drm_phylo_q4_endpoint_pairs(
      group = "species",
      responses = "body_mass"
    ),
    "two"
  )
})

test_that("TMB phylogenetic prior branch matches the R algebra helper", {
  tree <- tiny_ultrametric_tree()
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  effect <- c(sp_a = 0.2, sp_b = -0.1, sp_c = 0.35, node4 = 0.05)
  log_sd <- log(0.7)

  obj <- TMB::MakeADFun(
    data = phylo_prior_tmb_data(precision),
    parameters = phylo_prior_tmb_parameters(effect, log_sd),
    DLL = "drmTMB",
    silent = TRUE
  )

  expect_equal(
    obj$fn(obj$par),
    drmTMB:::drm_phylo_precision_nll(effect, precision, log_sd = log_sd),
    tolerance = 1e-10
  )
  expect_true(all(is.finite(obj$gr(obj$par))))
})

test_that("validate_phylo_tree rejects malformed tree inputs", {
  tree <- tiny_ultrametric_tree()
  no_lengths <- tree
  no_lengths$edge.length <- NULL
  non_ultrametric <- tree
  non_ultrametric$edge.length[[2]] <- 0.5
  duplicate_tip <- tree
  duplicate_tip$tip.label[[2]] <- duplicate_tip$tip.label[[1]]
  tip_parent <- tree
  tip_parent$edge[1, 1] <- 1
  duplicate_child <- tree
  duplicate_child$edge[4, 2] <- 1

  expect_error(
    drmTMB:::validate_phylo_tree(unclass(tree)),
    "class"
  )
  expect_error(
    drmTMB:::validate_phylo_tree(no_lengths),
    "branch lengths"
  )
  expect_error(
    drmTMB:::validate_phylo_tree(non_ultrametric),
    "ultrametric"
  )
  expect_error(
    drmTMB:::validate_phylo_tree(duplicate_tip),
    "unique"
  )
  expect_error(
    drmTMB:::validate_phylo_tree(tip_parent),
    "tip nodes cannot be parent"
  )
  expect_error(
    drmTMB:::validate_phylo_tree(duplicate_child),
    "more than one parent"
  )
  expect_error(
    drmTMB:::validate_phylo_tree(tree, species = c("sp_a", NA)),
    "missing or empty"
  )
  expect_error(
    drmTMB:::validate_phylo_tree(tree, species = "sp_missing"),
    "Missing tip"
  )
})

test_that("drm_phylo_augmented_precision requires positive branch lengths", {
  tree <- tiny_ultrametric_tree()
  tree$edge.length <- c(0, 2, 2, 2)

  expect_error(
    drmTMB:::validate_phylo_tree(tree),
    NA
  )
  expect_error(
    drmTMB:::drm_phylo_augmented_precision(tree),
    "positive"
  )
  expect_error(
    drmTMB:::drm_phylo_augmented_precision(
      tiny_ultrametric_tree(),
      correlation = NA
    ),
    "correlation"
  )
})

test_that("q>2 phylo separable covariance stays finite as covariance -> singular (#707)", {
  # The q>2 phylo density used to invert the separable covariance and take
  # log(determinant()) directly. As a pairwise correlation -> +/-1 the dense
  # covariance becomes near-singular: the inverse amplifies and the AD gradient
  # goes NaN. The Cholesky path must keep BOTH the value and the gradient finite,
  # up to and including an exactly rank-deficient covariance (two collinear
  # response dimensions). Exercised via the model_type 94 probe, which takes a
  # precomputed covariance directly (isolating the covariance solve).
  precision <- drmTMB:::drm_phylo_augmented_precision(tiny_ultrametric_tree())
  n_node <- nrow(precision$precision)
  set.seed(707)
  effect <- matrix(
    stats::rnorm(n_node * 3L, sd = 0.2),
    nrow = n_node,
    dimnames = list(rownames(precision$precision), paste0("s", 1:3))
  )
  sd <- c(0.6, 0.4, 0.3)

  run94 <- function(cov) {
    data <- phylo_correlated_prior_tmb_data(precision, cov)
    params <- phylo_prior_tmb_parameters(rep(0, n_node), log_sd = 0)
    params$u_re_cov_probe <- as.numeric(effect)
    obj <- TMB::MakeADFun(
      data = data, parameters = params, DLL = "drmTMB", silent = TRUE
    )
    list(fn = obj$fn(obj$par), gr = obj$gr(obj$par))
  }

  for (rho in c(0.9, 0.999, 1 - 1e-8)) {
    R <- matrix(c(1, rho, 0.1, rho, 1, 0.1, 0.1, 0.1, 1), 3, 3)
    res <- run94(diag(sd) %*% R %*% diag(sd))
    expect_true(is.finite(res$fn))
    expect_true(all(is.finite(res$gr)))
  }

  # Exactly rank-deficient covariance (identical first two response dimensions):
  # value and gradient must remain finite (the tiny ridge keeps the Cholesky
  # defined). The pre-fix inverse()/determinant() path returned a non-finite
  # gradient here.
  R_singular <- matrix(c(1, 1, 0.1, 1, 1, 0.1, 0.1, 0.1, 1), 3, 3)
  res <- run94(diag(sd) %*% R_singular %*% diag(sd))
  expect_true(is.finite(res$fn))
  expect_true(all(is.finite(res$gr)))
})

# Issue #2066: the covariance was divided by the depth of the first tip, so it
# changed with the order of the tips when the tip depths were not all equal.
phylo_with_tip_order <- function(tree, order) {
  n_tip <- length(tree$tip.label)
  out <- tree
  is_tip <- tree$edge[, 2L] <= n_tip
  out$edge[is_tip, 2L] <- match(tree$edge[is_tip, 2L], order)
  out$tip.label <- tree$tip.label[order]
  out
}

all_tip_orders <- function(x) {
  if (length(x) == 1L) {
    return(list(x))
  }
  unlist(
    lapply(seq_along(x), function(i) {
      lapply(all_tip_orders(x[-i]), function(rest) c(x[[i]], rest))
    }),
    recursive = FALSE
  )
}

# Tip depths 3 + (0, 2, 5, 9, 4) * 1e-9, inside the tolerance from any tip.
nearly_ultrametric_tree <- function() {
  structure(
    list(
      edge = cbind(
        c(6L, 7L, 7L, 6L, 8L, 9L, 9L, 8L),
        c(7L, 1L, 2L, 8L, 9L, 3L, 4L, 5L)
      ),
      edge.length = c(
        1, 2, 2 + 2e-9, 1, 1, 1 + 5e-9, 1 + 9e-9, 2 + 4e-9
      ),
      tip.label = paste0("sp_", letters[1:5]),
      Nnode = 4L
    ),
    class = "phylo"
  )
}

test_that("a two-tip star has the same named covariance in either tip order", {
  star <- function(edge_length) {
    structure(
      list(
        edge = cbind(c(3L, 3L), c(1L, 2L)),
        edge.length = edge_length,
        tip.label = c("a", "b"),
        Nnode = 1L
      ),
      class = "phylo"
    )
  }
  for (order in all_tip_orders(1:2)) {
    # Very short, with depths equal to about 1 part in 1e9.
    tree <- phylo_with_tip_order(star(c(1e-8 - 1e-17, 1e-8)), order)
    covariance <- drmTMB:::drm_phylo_tip_covariance(tree)
    precision <- drmTMB:::drm_phylo_augmented_precision(tree)
    expect_equal(diag(covariance)[c("a", "b")], c(a = 1, b = 1))
    expect_equal(
      diag(as.matrix(precision$precision))[c("a", "b")],
      c(a = 1, b = 1)
    )
    # The same height with clearly unequal tips is refused (#2066).
    expect_error(
      drmTMB:::drm_phylo_tip_covariance(
        phylo_with_tip_order(star(c(1e-12, 1e-8)), order)
      ),
      "must be ultrametric"
    )
  }
})

test_that("tip order does not change a slightly non-ultrametric covariance", {
  tree <- nearly_ultrametric_tree()
  labels <- tree$tip.label
  covariance <- drmTMB:::drm_phylo_tip_covariance(tree)
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  nodes <- precision$node_labels
  # The deepest tip is the one with unit variance.
  expect_identical(max(diag(covariance)), 1)
  expect_identical(names(which.max(diag(covariance))), "sp_d")

  orders <- all_tip_orders(seq_along(labels))
  expect_length(orders, 120L)
  # The depths differ by about 1e-9, so the comparison has to be far tighter.
  gaps <- vapply(orders, function(order) {
    reordered <- phylo_with_tip_order(tree, order)
    covariance2 <- drmTMB:::drm_phylo_tip_covariance(reordered)
    precision2 <- drmTMB:::drm_phylo_augmented_precision(reordered)
    c(
      covariance = max(abs(covariance2[labels, labels] - covariance)),
      precision = max(abs(
        as.matrix(precision2$precision)[nodes, nodes] -
          as.matrix(precision$precision)
      )),
      log_det = abs(precision2$log_det_precision - precision$log_det_precision)
    )
  }, numeric(3L))
  expect_lt(max(gaps), 1e-13)

  # The sparse route describes the same covariance as the dense one.
  inverted <- solve(as.matrix(precision$precision))[labels, labels]
  expect_lt(max(abs(inverted - covariance)), 1e-13)
})

test_that("tip order does not change the phylo_interaction precision", {
  tree <- nearly_ultrametric_tree()
  data <- expand.grid(
    plant = tree$tip.label,
    pollinator = tree$tip.label,
    stringsAsFactors = FALSE
  )
  term <- list(
    label = "phylo_interaction(1 | plant:pollinator)",
    group = "plant:pollinator",
    group1 = "plant",
    group2 = "pollinator",
    coef = "(Intercept)",
    type = "intercept",
    tree1 = quote(plant_tree),
    tree2 = quote(pollinator_tree)
  )
  # Precision of the observed pairs, in the row order of `data`.
  pair_precision <- function(plant_tree, pollinator_tree) {
    structure <- drmTMB:::build_phylo_interaction_mu_structure(
      term, data, environment()
    )
    index <- structure$observation_node_index
    as.matrix(structure$precision$precision)[index, index]
  }
  reversed <- phylo_with_tip_order(tree, 5:1)
  expect_lt(
    max(abs(pair_precision(reversed, reversed) - pair_precision(tree, tree))),
    1e-13
  )
})

test_that("an exactly ultrametric tree keeps its covariance and precision", {
  tree <- tiny_ultrametric_tree()
  raw <- drmTMB:::drm_phylo_tip_covariance(tree, correlation = FALSE)
  raw_precision <- drmTMB:::drm_phylo_augmented_precision(
    tree,
    correlation = FALSE
  )
  precision <- drmTMB:::drm_phylo_augmented_precision(tree)
  # Dividing by the first tip's depth, as before #2066.
  expect_identical(
    drmTMB:::drm_phylo_tip_covariance(tree),
    raw / raw[[1L, 1L]]
  )
  expect_identical(
    as.matrix(precision$precision),
    raw[[1L, 1L]] * as.matrix(raw_precision$precision)
  )
})
