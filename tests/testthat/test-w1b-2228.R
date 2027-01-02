# Regression tests for #2228: anova() must compare SD axis and provider
# identity rather than raw covariance-block labels, so split-to-full q=4
# covariance-block relabeling does not emit a spurious boundary warning.

w1b_2228_phylo_data <- function(seed = 20261228L, n_tip = 16L, m = 4L) {
  set.seed(seed)
  tree <- ape::compute.brlen(ape::stree(n_tip, type = "balanced"), 1)
  tree$tip.label <- paste0("t", seq_len(n_tip))
  C <- ape::vcv(tree, corr = TRUE)
  sds <- c(0.6, 0.55, 0.3, 0.3)
  Cor <- matrix(
    c(
      1.0, 0.45, 0.15, -0.10,
      0.45, 1.0, 0.10, 0.20,
      0.15, 0.10, 1.0, 0.35,
      -0.10, 0.20, 0.35, 1.0
    ),
    nrow = 4L,
    byrow = TRUE
  )
  Sigma_a <- diag(sds) %*% Cor %*% diag(sds)
  A <- t(chol(C)) %*% matrix(stats::rnorm(n_tip * 4L), n_tip, 4L) %*% chol(Sigma_a)
  rows <- rep(seq_len(n_tip), each = m)
  x <- stats::rnorm(length(rows))
  dat <- data.frame(
    species = tree$tip.label[rows],
    x = x,
    y1 = stats::rnorm(length(rows), 1.5 + 0.5 * x + A[rows, 1L], exp(-0.6 + A[rows, 3L])),
    y2 = stats::rnorm(length(rows), -0.8 + 0.3 * x + A[rows, 2L], exp(-0.5 + A[rows, 4L])),
    stringsAsFactors = FALSE
  )
  list(data = dat, tree = tree)
}

w1b_2228_iid_q4_data <- function(seed = 20261229L, n_id = 20L, m = 5L) {
  set.seed(seed)
  id <- factor(rep(seq_len(n_id), each = m))
  n <- length(id)
  x <- stats::rnorm(n)
  sds <- c(0.5, 0.45, 0.25, 0.25)
  Cor <- matrix(
    c(
      1.0, 0.35, 0.15, -0.10,
      0.35, 1.0, 0.05, 0.18,
      0.15, 0.05, 1.0, 0.30,
      -0.10, 0.18, 0.30, 1.0
    ),
    nrow = 4L,
    byrow = TRUE
  )
  b <- sweep(matrix(stats::rnorm(n_id * 4L), n_id, 4L) %*% chol(Cor), 2L, sds, `*`)
  idx <- as.integer(id)
  e1 <- stats::rnorm(n)
  e2 <- 0.2 * e1 + sqrt(1 - 0.04) * stats::rnorm(n)
  data.frame(
    id = id,
    x = x,
    y1 = 0.2 + 0.4 * x + b[idx, 1L] + exp(-0.7 + b[idx, 3L]) * e1,
    y2 = -0.3 - 0.25 * x + b[idx, 2L] + exp(-0.6 + b[idx, 4L]) * e2
  )
}

testthat::test_that("drm_anova_boundary() compares structured SD axis and provider identity (#2228)", {
  make_q4_mock <- function(
    cov_label,
    endpoint_labels,
    precision_mat,
    group = "species",
    type = "phylo",
    df = 13
  ) {
    phylo_mu <- list(
      has = TRUE,
      type = type,
      group = group,
      covariance_label = cov_label,
      endpoint_covariance_labels = endpoint_labels,
      dpars = c("mu1", "mu2", "sigma1", "sigma2"),
      q = 4L,
      coef_names = rep("(Intercept)", 4L),
      precision = list(precision = precision_mat),
      node_labels = c("t1", "t2", "n1"),
      observation_node_index = c(1L, 1L, 2L, 2L),
      value = matrix(1, nrow = 4L, ncol = 4L)
    )
    sd_names <- drmTMB:::phylo_mu_sd_labels(phylo_mu, "biv_gaussian")
    list(
      sdpars = list(mu = stats::setNames(c(0.5, 0.4, 0.3, 0.2), sd_names)),
      corpars = list(phylo = stats::setNames(rep(0.1, df - 11L), paste0("c", seq_len(df - 11L)))),
      df = df,
      model = list(
        model_type = "biv_gaussian",
        structured = list(phylo_mu = phylo_mu)
      )
    )
  }

  P1 <- Matrix::Diagonal(3L, x = c(2, 2, 1))
  P2 <- Matrix::Diagonal(3L, x = c(3, 2, 1))

  split_mock <- make_q4_mock("m", c("m", "m", "s", "s"), P1, df = 13)
  full_same <- make_q4_mock("p", c("p", "p", "p", "p"), P1, df = 17)
  full_diff_prec <- make_q4_mock("p", c("p", "p", "p", "p"), P2, df = 17)
  full_diff_group <- make_q4_mock("p", c("p", "p", "p", "p"), P1, group = "taxon", df = 17)
  full_diff_type <- make_q4_mock("p", c("p", "p", "p", "p"), P1, type = "animal", df = 17)

  same <- drmTMB:::drm_anova_boundary(split_mock, full_same)
  testthat::expect_identical(same$added_sd, character())
  testthat::expect_identical(same$q, 0L)
  testthat::expect_false(same$applies)

  diff_prec <- drmTMB:::drm_anova_boundary(split_mock, full_diff_prec)
  testthat::expect_length(diff_prec$added_sd, 4L)
  testthat::expect_identical(diff_prec$q, 4L)
  testthat::expect_false(diff_prec$applies)

  diff_group <- drmTMB:::drm_anova_boundary(split_mock, full_diff_group)
  testthat::expect_length(diff_group$added_sd, 4L)
  testthat::expect_identical(diff_group$q, 4L)

  diff_type <- drmTMB:::drm_anova_boundary(split_mock, full_diff_type)
  testthat::expect_length(diff_type$added_sd, 4L)
  testthat::expect_identical(diff_type$q, 4L)
})

testthat::test_that("anova(full, split) does not warn on REML q=4 phylo covariance-block relabeling (#2228)", {
  testthat::skip_on_cran()
  testthat::skip_if_not_installed("ape")

  fx <- w1b_2228_phylo_data()
  tree <- fx$tree
  ctrl <- drm_control(se = FALSE)

  split_fit <- suppressWarnings(drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | m | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | m | species, tree = tree),
      sigma1 = ~ 1 + phylo(1 | s | species, tree = tree),
      sigma2 = ~ 1 + phylo(1 | s | species, tree = tree),
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = fx$data,
    REML = TRUE,
    control = ctrl
  ))

  full_fit <- suppressWarnings(drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | p | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | p | species, tree = tree),
      sigma1 = ~ 1 + phylo(1 | p | species, tree = tree),
      sigma2 = ~ 1 + phylo(1 | p | species, tree = tree),
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = fx$data,
    REML = TRUE,
    control = ctrl
  ))

  bd <- drmTMB:::drm_anova_boundary(split_fit, full_fit)
  testthat::expect_identical(bd$added_sd, character())
  testthat::expect_identical(bd$q, 0L)
  testthat::expect_false(bd$applies)

  testthat::expect_no_warning(
    tab <- stats::anova(full_fit, split_fit)
  )
  testthat::expect_identical(rownames(tab), c("split_fit", "full_fit"))
  testthat::expect_equal(tab$npar, c(13, 17))
  testthat::expect_equal(tab$Df[[2L]], 4)
  expected_stat <- 2 * (
    as.numeric(stats::logLik(full_fit)) - as.numeric(stats::logLik(split_fit))
  )
  testthat::expect_equal(tab$Chisq[[2L]], expected_stat, tolerance = 1e-12)
  testthat::expect_equal(
    tab[["Pr(>Chisq)"]][[2L]],
    stats::pchisq(max(expected_stat, 0), df = 4, lower.tail = FALSE),
    tolerance = 1e-12
  )
  testthat::expect_identical(attr(tab, "p.method"), c(NA_character_, "chisq"))
  testthat::expect_identical(attr(tab, "estimator"), "REML")

  # A different phylogenetic tree is a different provider, so relabeling must
  # still be flagged as a boundary variance change.
  tree_alt <- ape::compute.brlen(tree, method = "Grafen", power = 0.5)
  full_alt_tree <- suppressWarnings(drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | p | species, tree = tree_alt),
      mu2 = y2 ~ x + phylo(1 | p | species, tree = tree_alt),
      sigma1 = ~ 1 + phylo(1 | p | species, tree = tree_alt),
      sigma2 = ~ 1 + phylo(1 | p | species, tree = tree_alt),
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = fx$data,
    REML = TRUE,
    control = ctrl
  ))
  bd_alt <- drmTMB:::drm_anova_boundary(split_fit, full_alt_tree)
  testthat::expect_length(bd_alt$added_sd, 4L)
  testthat::expect_identical(bd_alt$q, 4L)
  testthat::expect_error(
    stats::anova(full_alt_tree, split_fit),
    class = "drmTMB_lrt_known_input_mismatch"
  )

  # Comparing q=2 location-only phylo against q=4 full phylo genuinely adds the
  # two log-scale variance axes while recognizing the two location axes as shared.
  loc_fit <- suppressWarnings(drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | m | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | m | species, tree = tree),
      sigma1 = ~ 1,
      sigma2 = ~ 1,
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = fx$data,
    REML = TRUE,
    control = ctrl
  ))
  bd_loc <- drmTMB:::drm_anova_boundary(loc_fit, full_fit)
  testthat::expect_identical(bd_loc$q, 2L)
  testthat::expect_true(all(grepl("sigma[12]:", bd_loc$added_sd)))
  testthat::expect_false(any(grepl("mu[12]:", bd_loc$added_sd)))
  testthat::expect_warning(
    stats::anova(loc_fit, full_fit),
    class = "drmTMB_anova_boundary_warning"
  )
})

testthat::test_that("anova(full, split) does not warn on ordinary q=4 RE covariance-block relabeling (#2228)", {
  testthat::skip_on_cran()

  dat <- w1b_2228_iid_q4_data()
  ctrl <- drm_control(se = FALSE)

  split_re <- suppressWarnings(drmTMB(
    bf(
      mu1 = y1 ~ x + (1 | m | id),
      mu2 = y2 ~ x + (1 | m | id),
      sigma1 = ~ 1 + (1 | s | id),
      sigma2 = ~ 1 + (1 | s | id),
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = dat,
    control = ctrl
  ))

  full_re <- suppressWarnings(drmTMB(
    bf(
      mu1 = y1 ~ x + (1 | p | id),
      mu2 = y2 ~ x + (1 | p | id),
      sigma1 = ~ 1 + (1 | p | id),
      sigma2 = ~ 1 + (1 | p | id),
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = dat,
    control = ctrl
  ))

  bd <- drmTMB:::drm_anova_boundary(split_re, full_re)
  testthat::expect_identical(bd$added_sd, character())
  testthat::expect_identical(bd$q, 0L)
  testthat::expect_false(bd$applies)

  testthat::expect_no_warning(
    tab <- stats::anova(full_re, split_re)
  )
  testthat::expect_identical(rownames(tab), c("split_re", "full_re"))
  testthat::expect_equal(tab$Df[[2L]], 4)
  testthat::expect_identical(attr(tab, "p.method"), c(NA_character_, "chisq"))
})
