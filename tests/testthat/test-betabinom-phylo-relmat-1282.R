# Beta-binomial x phylo()/relmat() q1 mu intercepts -- drmTMB #1282.
#
# DRModels.jl already admits BetaBinomial phylo. drmTMB previously refused
# the same structured markers at the phase-1 gate even though the C++
# model_type 14 block and TMB data assembly already carried a q1 field for
# animal() intercepts. This slice admits one unlabelled q1 phylo() or
# relmat() intercept on mu, matching the first beta()/binomial() gates:
# no slopes, no labels, not combinable with ordinary mu random effects or
# with another structured provider.

beta_binomial_phylo_fixture_1282 <- function(
  seed = 20323905L,
  n_tip = 16L,
  n_each = 5L,
  trials = 12L,
  sd_phy = 0.45
) {
  skip_if_not_installed("ape")
  set.seed(seed)
  tree <- ape::rcoal(n_tip)
  tree$tip.label <- paste0("sp_", seq_len(n_tip))
  tree$edge.length <- tree$edge.length / max(diag(ape::vcv(tree)))
  A <- ape::vcv(tree, corr = TRUE)
  u <- as.vector(t(chol(A)) %*% stats::rnorm(n_tip)) * sd_phy
  names(u) <- tree$tip.label
  species <- factor(rep(tree$tip.label, each = n_each), levels = tree$tip.label)
  n <- n_tip * n_each
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  beta_mu <- c(`(Intercept)` = -0.25, x = 0.55)
  beta_sigma <- c(`(Intercept)` = -1.05, z = 0.10)
  eta <- beta_mu[[1L]] + beta_mu[[2L]] * x + u[as.character(species)]
  mu <- stats::plogis(eta)
  sigma <- exp(beta_sigma[[1L]] + beta_sigma[[2L]] * z)
  phi <- 1 / sigma^2
  p <- stats::rbeta(n, shape1 = mu * phi, shape2 = (1 - mu) * phi)
  success <- stats::rbinom(n, size = trials, prob = p)
  list(
    data = data.frame(
      success = success,
      failure = trials - success,
      x = x,
      z = z,
      species = species
    ),
    tree = tree,
    beta_mu = beta_mu,
    beta_sigma = beta_sigma,
    sd_phy = sd_phy
  )
}

beta_binomial_relmat_fixture_1282 <- function(
  seed = 20323905L,
  n_id = 24L,
  n_each = 5L,
  trials = 12L,
  sd_known = 0.45
) {
  set.seed(seed)
  id_levels <- paste0("id", seq_len(n_id))
  K <- outer(seq_len(n_id), seq_len(n_id), function(i, j) 0.5^abs(i - j))
  diag(K) <- diag(K) + 0.10
  dimnames(K) <- list(id_levels, id_levels)
  Q <- solve(K)
  known_effect <- as.vector(t(chol(K)) %*% stats::rnorm(n_id, sd = sd_known))
  names(known_effect) <- id_levels
  id <- factor(rep(id_levels, each = n_each), levels = id_levels)
  n <- n_id * n_each
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  beta_mu <- c(`(Intercept)` = -0.20, x = 0.50)
  beta_sigma <- c(`(Intercept)` = -1.10, z = 0.12)
  eta <- beta_mu[[1L]] + beta_mu[[2L]] * x + known_effect[as.character(id)]
  mu <- stats::plogis(eta)
  sigma <- exp(beta_sigma[[1L]] + beta_sigma[[2L]] * z)
  phi <- 1 / sigma^2
  p <- stats::rbeta(n, shape1 = mu * phi, shape2 = (1 - mu) * phi)
  success <- stats::rbinom(n, size = trials, prob = p)
  list(
    data = data.frame(
      success = success,
      failure = trials - success,
      x = x,
      z = z,
      id = id
    ),
    K = K,
    Q = Q,
    beta_mu = beta_mu,
    beta_sigma = beta_sigma,
    sd_known = sd_known
  )
}

test_that("beta_binomial + phylo fits, labels the field, and reports a finite sd", {
  skip_on_cran()
  fx <- beta_binomial_phylo_fixture_1282()
  tree <- fx$tree
  fit <- drmTMB(
    bf(cbind(success, failure) ~ x + phylo(1 | species, tree = tree), sigma ~ z),
    family = beta_binomial(),
    data = fx$data
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$opt$convergence, 0L)
  expect_true(is.finite(as.numeric(fit$logLik)))
  expect_true(isTRUE(fit$model$structured$phylo_mu$has))
  expect_identical(fit$model$structured$phylo_mu$type, "phylo")
  expect_length(fit$coefficients$mu, 2L)
  expect_named(fit$sdpars$mu, "phylo(1 | species)")
  sd_hat <- unname(fit$sdpars$mu[[1L]])
  expect_true(is.finite(sd_hat))
  expect_gt(sd_hat, 0)
})

test_that("beta_binomial + phylo recovers the known-DGP fixed effects", {
  skip_on_cran()
  fx <- beta_binomial_phylo_fixture_1282()
  tree <- fx$tree
  fit <- drmTMB(
    bf(cbind(success, failure) ~ x + phylo(1 | species, tree = tree), sigma ~ z),
    family = beta_binomial(),
    data = fx$data
  )
  fe <- summary(fit)$coefficients
  expect_lt(
    abs(fe["mu:(Intercept)", "estimate"] - fx$beta_mu[["(Intercept)"]]),
    4 * fe["mu:(Intercept)", "std_error"]
  )
  expect_lt(
    abs(fe["mu:x", "estimate"] - fx$beta_mu[["x"]]),
    4 * fe["mu:x", "std_error"]
  )
})

test_that("beta_binomial + relmat fits with K or Q and reports a finite sd", {
  skip_on_cran()
  fx <- beta_binomial_relmat_fixture_1282()
  K <- fx$K
  Q <- fx$Q
  fit_k <- drmTMB(
    bf(cbind(success, failure) ~ x + relmat(1 | id, K = K), sigma ~ z),
    family = beta_binomial(),
    data = fx$data
  )
  fit_q <- drmTMB(
    bf(cbind(success, failure) ~ x + relmat(1 | id, Q = Q), sigma ~ z),
    family = beta_binomial(),
    data = fx$data
  )
  expect_s3_class(fit_k, "drmTMB")
  expect_equal(fit_k$opt$convergence, 0L)
  expect_true(isTRUE(fit_k$model$structured$phylo_mu$has))
  expect_identical(fit_k$model$structured$phylo_mu$type, "relmat")
  expect_named(fit_k$sdpars$mu, "relmat(1 | id)")
  sd_hat <- unname(fit_k$sdpars$mu[[1L]])
  expect_true(is.finite(sd_hat))
  expect_gt(sd_hat, 0)
  expect_equal(as.numeric(fit_k$logLik), as.numeric(fit_q$logLik), tolerance = 1e-6)
})

test_that("beta_binomial + relmat recovers the known-DGP fixed effects", {
  skip_on_cran()
  fx <- beta_binomial_relmat_fixture_1282()
  K <- fx$K
  fit <- drmTMB(
    bf(cbind(success, failure) ~ x + relmat(1 | id, K = K), sigma ~ z),
    family = beta_binomial(),
    data = fx$data
  )
  fe <- summary(fit)$coefficients
  expect_lt(
    abs(fe["mu:(Intercept)", "estimate"] - fx$beta_mu[["(Intercept)"]]),
    4 * fe["mu:(Intercept)", "std_error"]
  )
  expect_lt(
    abs(fe["mu:x", "estimate"] - fx$beta_mu[["x"]]),
    4 * fe["mu:x", "std_error"]
  )
  sd_hat <- unname(fit$sdpars$mu[[1L]])
  expect_gt(sd_hat, 0)
  expect_lt(sd_hat, 3 * fx$sd_known + 0.5)
})

test_that("beta_binomial phylo/relmat fences refuse slopes, labels, ordinary REs, and two providers", {
  skip_on_cran()
  fx <- beta_binomial_phylo_fixture_1282()
  tree <- fx$tree
  rel <- beta_binomial_relmat_fixture_1282()
  K <- rel$K

  err_slope <- expect_error(
    drmTMB(
      bf(cbind(success, failure) ~ x + phylo(0 + x | species, tree = tree)),
      family = beta_binomial(),
      data = fx$data
    )
  )
  expect_match(conditionMessage(err_slope), "intercept-only", fixed = TRUE)

  err_re <- expect_error(
    drmTMB(
      bf(cbind(success, failure) ~ x + phylo(1 | species, tree = tree) + (1 | species)),
      family = beta_binomial(),
      data = fx$data
    )
  )
  expect_match(conditionMessage(err_re), "ordinary", fixed = TRUE)

  err_pair <- expect_error(
    drmTMB(
      bf(
        cbind(success, failure) ~ x +
          phylo(1 | species, tree = tree) +
          relmat(1 | species, K = K)
      ),
      family = beta_binomial(),
      data = fx$data
    )
  )
  expect_match(conditionMessage(err_pair), "only one structured", fixed = TRUE)

  err_relmat_slope <- expect_error(
    drmTMB(
      bf(cbind(success, failure) ~ x + relmat(0 + x | id, K = K)),
      family = beta_binomial(),
      data = rel$data
    )
  )
  expect_match(conditionMessage(err_relmat_slope), "intercept-only", fixed = TRUE)
})

test_that("plain beta_binomial fits keep has_phylo_mu FALSE", {
  skip_on_cran()
  fx <- beta_binomial_phylo_fixture_1282()
  fit <- drmTMB(
    bf(cbind(success, failure) ~ x, sigma ~ z),
    family = beta_binomial(),
    data = fx$data
  )
  expect_s3_class(fit, "drmTMB")
  expect_identical(fit$model$structured$phylo_mu$has, FALSE)
})
