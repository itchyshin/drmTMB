# Beta-binomial x phylo()/relmat() q1 mu intercepts -- drmTMB #1282.
#
# DRModels.jl already admits BetaBinomial phylo. drmTMB previously refused
# the same structured markers at the phase-1 gate even though the C++
# model_type 14 block and TMB data assembly already carried a q1 field for
# animal() intercepts. This slice admits one unlabelled q1 phylo() or
# relmat() intercept on mu. Structured slopes, labels, a second structured
# provider and any SD formula next to phylo()/relmat() are refused. phylo() combines with
# ordinary intercepts and independent slopes, relmat() with one ordinary
# intercept and complete responses.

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

ape_star_tree_1282 <- function(labels) {
  skip_if_not_installed("ape")
  star <- ape::stree(length(labels), type = "star")
  star$tip.label <- labels
  star$edge.length <- rep(1, length(labels))
  star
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

test_that("beta_binomial phylo/relmat fences refuse slopes, labels, unsupported ordinary REs, and two providers", {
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
      bf(cbind(success, failure) ~ x + relmat(1 | id, K = K) + (0 + x | id)),
      family = beta_binomial(),
      data = rel$data
    )
  )
  expect_match(conditionMessage(err_re), "ordinary", fixed = TRUE)

  err_label <- expect_error(
    drmTMB(
      bf(cbind(success, failure) ~ x + phylo(1 | p | species, tree = tree)),
      family = beta_binomial(),
      data = fx$data
    )
  )
  expect_match(conditionMessage(err_label), "unlabelled", fixed = TRUE)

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

test_that("beta_binomial refusals do not call the fitted structured intercepts planned (#1282)", {
  skip_on_cran()
  fx <- beta_binomial_phylo_fixture_1282()
  tree <- fx$tree
  dat <- fx$data
  dat$site <- factor(rep(1:8, length.out = nrow(dat)))
  refusal <- function(formula) {
    err <- expect_error(drmTMB(formula, family = beta_binomial(), data = dat))
    gsub("[[:space:]]+", " ", cli::ansi_strip(conditionMessage(err)))
  }

  msg <- refusal(bf(cbind(success, failure) ~ x +
                      phylo(1 | species, tree = tree) + (1 | site) +
                      (1 + x | site)))
  expect_match(msg, "(1 + x | site)", fixed = TRUE)
  expect_match(msg, "structured slopes", fixed = TRUE)
  expect_no_match(msg, "structured effects", fixed = TRUE)

  coords <- matrix(stats::rnorm(32), 16, dimnames = list(tree$tip.label, NULL))
  msg <- refusal(bf(cbind(success, failure) ~ x +
                      spatial(1 | species, coords = coords)))
  expect_match(msg, "Beta-binomial structured `mu` effects", fixed = TRUE)
  expect_no_match(
    sub(".*(Beta-binomial structured)", "\\1", msg), "one-slope", fixed = TRUE
  )

  for (formula in list(
    bf(cbind(success, failure) ~ x + phylo(1 | species, tree = tree),
       sd(species, level = "phylogenetic") ~ z),
    bf(cbind(success, failure) ~ x + phylo(1 | species, tree = tree),
       sd(species) ~ z)
  )) {
    expect_match(refusal(formula), "SD target|Unsupported parameter")
  }
})

test_that("beta_binomial refuses sd(site) next to a structured term by its own name (#1282)", {
  skip_on_cran()
  fx <- beta_binomial_relmat_fixture_1282()
  K <- fx$K
  dat <- fx$data
  dat$site <- factor(rep(1:10, length.out = nrow(dat)))
  dat$w <- stats::rnorm(10)[as.integer(dat$site)]
  tree <- ape_star_tree_1282(rownames(K))
  refusal <- function(formula) {
    err <- expect_error(drmTMB(formula, family = beta_binomial(), data = dat))
    gsub("[[:space:]]+", " ", cli::ansi_strip(conditionMessage(err)))
  }

  # sd(site) targets (1 | site), which fits with this SD formula on its own.
  for (formula in list(
    phylo = bf(cbind(success, failure) ~ x + phylo(1 | id, tree = tree) +
                 (1 | site), sd(site) ~ w),
    relmat = bf(cbind(success, failure) ~ x + relmat(1 | id, K = K) +
                  (1 | site), sd(site) ~ w)
  )) {
    msg <- refusal(formula)
    expect_match(msg, "`sd(site)` targets the ordinary `site` effect", fixed = TRUE)
    expect_no_match(msg, "cannot target", fixed = TRUE)
  }

  # animal() takes no ordinary term at all, so that is what has to be said.
  msg <- refusal(bf(cbind(success, failure) ~ x + animal(1 | id, A = K) +
                      (1 | site), sd(site) ~ w))
  expect_match(msg, "cannot be combined with these ordinary", fixed = TRUE)

  msg <- refusal(bf(cbind(success, failure) ~ x + relmat(1 | id, K = K),
                    sd(id) ~ w))
  expect_match(msg, "`sd(id)` formula cannot target `relmat()`", fixed = TRUE)
})

test_that("check_drm() reports phylogenetic diagnostics for beta_binomial (#1282)", {
  skip_on_cran()
  fx <- beta_binomial_phylo_fixture_1282()
  tree <- fx$tree
  rows <- function(data) {
    fit <- drmTMB(
      bf(cbind(success, failure) ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
      family = beta_binomial(), data = data
    )
    chk <- check_drm(fit)
    chk[chk$check %in% c("phylo_mu_replication", "phylo_mu_diagnostics"), ]
  }

  full <- rows(fx$data)
  expect_setequal(full$check, c("phylo_mu_replication", "phylo_mu_diagnostics"))
  expect_true(all(full$status == "ok"))

  # One row for each of six species.
  thin <- fx$data[!(duplicated(fx$data$species) &
                      fx$data$species %in% tree$tip.label[1:6]), ]
  single <- rows(thin)
  expect_setequal(single$check, c("phylo_mu_replication", "phylo_mu_diagnostics"))
  expect_true(all(single$status == "note"))
  expect_match(
    single$value[single$check == "phylo_mu_replication"], "min_species_n=1"
  )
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

# The fixtures above are too small to say anything about the structured SD.
# These designs have enough groups that an SD reported on the wrong scale
# (sqrt(0.4) = 0.63 instead of 0.4) falls outside the bounds.
beta_binomial_sd_recovery_data_1282 <- function(K, seed, sd_struct = 0.4,
                                                n_each = 8L, trials = 20L) {
  set.seed(seed)
  g <- nrow(K)
  u <- drop(t(chol(K)) %*% stats::rnorm(g)) * sd_struct
  id <- factor(rep(rownames(K), each = n_each), levels = rownames(K))
  x <- stats::rnorm(g * n_each)
  mu <- stats::plogis(-0.25 + 0.5 * x + rep(u, each = n_each))
  phi <- exp(-2 * -1.2)
  success <- stats::rbinom(
    length(mu), trials, stats::rbeta(length(mu), mu * phi, (1 - mu) * phi)
  )
  data.frame(success = success, failure = trials - success, x = x, id = id,
             eta = stats::qlogis(mu))
}

expect_beta_binomial_recovery_1282 <- function(fit, dat, sd_struct = 0.4) {
  expect_equal(fit$opt$convergence, 0L)
  expect_lt(abs(unname(fit$sdpars$mu[[1L]]) - sd_struct), 0.12)
  expect_lt(abs(coef(fit, "mu")[["x"]] - 0.5), 0.08)
  expect_lt(abs(coef(fit, "sigma")[[1L]] + 1.2), 0.15)
  # fitted() has to carry the structured effect, not only the fixed effects.
  eta_fixed <- drop(fit$model$X$mu %*% coef(fit, "mu"))
  expect_gt(stats::cor(stats::qlogis(fitted(fit)) - eta_fixed,
                       dat$eta - 0.5 * dat$x), 0.7)
}

test_that("beta_binomial + phylo recovers the structured SD (#1282)", {
  skip_on_cran()
  skip_if_not_installed("ape")
  set.seed(1282)
  tree <- ape::rcoal(150)
  tree$tip.label <- paste0("sp_", seq_len(150))
  tree$edge.length <- tree$edge.length / max(ape::node.depth.edgelength(tree))
  # Shallow clades leave few independent contrasts; Grafen's branch lengths
  # with a small power spread the splits over the whole tree.
  tree <- ape::compute.brlen(tree, power = 0.5)
  dat <- beta_binomial_sd_recovery_data_1282(ape::vcv(tree, corr = TRUE), 12821)
  fit <- drmTMB(
    bf(cbind(success, failure) ~ x + phylo(1 | id, tree = tree), sigma ~ 1),
    family = beta_binomial(),
    data = dat
  )
  expect_beta_binomial_recovery_1282(fit, dat)
})

test_that("beta_binomial + relmat recovers the structured SD (#1282)", {
  skip_on_cran()
  K <- 0.5^abs(outer(seq_len(150), seq_len(150), "-"))
  dimnames(K) <- rep(list(paste0("id", seq_len(150))), 2L)
  dat <- beta_binomial_sd_recovery_data_1282(K, 12822)
  fit <- drmTMB(
    bf(cbind(success, failure) ~ x + relmat(1 | id, K = K), sigma ~ 1),
    family = beta_binomial(),
    data = dat
  )
  expect_beta_binomial_recovery_1282(fit, dat)
})

test_that("a beta_binomial structured effect with K = I is the ordinary intercept (#1282)", {
  skip_on_cran()
  I <- diag(40)
  dimnames(I) <- rep(list(paste0("id", seq_len(40))), 2L)
  dat <- beta_binomial_sd_recovery_data_1282(I, 12823)
  ordinary <- drmTMB(
    bf(cbind(success, failure) ~ x + (1 | id), sigma ~ 1),
    family = beta_binomial(), data = dat
  )
  star <- ape_star_tree_1282(rownames(I))
  structured <- list(
    relmat = drmTMB(
      bf(cbind(success, failure) ~ x + relmat(1 | id, K = I), sigma ~ 1),
      family = beta_binomial(), data = dat
    ),
    animal = drmTMB(
      bf(cbind(success, failure) ~ x + animal(1 | id, A = I), sigma ~ 1),
      family = beta_binomial(), data = dat
    ),
    phylo = drmTMB(
      bf(cbind(success, failure) ~ x + phylo(1 | id, tree = star), sigma ~ 1),
      family = beta_binomial(), data = dat
    )
  )
  sd_error <- function(fit) {
    pars <- summary(fit)$parameters
    pars$std_error[startsWith(rownames(pars), "sd:mu:")]
  }
  simulated_sd <- function(fit) {
    draws <- simulate(fit, nsim = 100, seed = 1)
    mean(vapply(draws, function(y) {
      stats::sd(tapply((if (is.matrix(y)) y[, 1L] else y) / 20, dat$id, mean))
    }, numeric(1)))
  }
  for (provider in names(structured)) {
    fit <- structured[[provider]]
    # A wrong SD scale also reaches the SD's standard error, ranef() and
    # simulate().
    expect_equal(sd_error(fit), sd_error(ordinary), tolerance = 1e-3,
                 info = provider)
    expect_equal(unname(ranef(fit)[[1L]]$values),
                 unname(ranef(ordinary)$mu$values),
                 tolerance = 1e-3, info = provider)
    expect_lt(abs(simulated_sd(fit) / simulated_sd(ordinary) - 1), 0.06)
    expect_true("structured mu effects" %in%
                  drmTMB:::drm_emmeans_blocked_features(fit), info = provider)
    expect_equal(as.numeric(logLik(fit)), as.numeric(logLik(ordinary)),
                 tolerance = 1e-7, info = provider)
    expect_equal(unname(fit$sdpars$mu), unname(ordinary$sdpars$mu),
                 tolerance = 1e-3, info = provider)
    expect_equal(unname(fitted(fit)), unname(fitted(ordinary)),
                 tolerance = 1e-3, info = provider)
    expect_equal(
      unname(predict(fit, dpar = "mu", type = "link")),
      unname(fit$obj$report(fit$obj$env$last.par.best)$eta_mu),
      tolerance = 1e-8, info = provider
    )
  }
})

test_that("beta_binomial structured intercepts combine with ordinary terms (#1282)", {
  skip_on_cran()
  skip_if_not_installed("ape")
  set.seed(12824)
  tree <- ape::rcoal(40)
  tree$tip.label <- paste0("sp_", seq_len(40))
  tree <- ape::compute.brlen(tree, power = 0.5)
  K <- ape::vcv(tree, corr = TRUE)
  dat <- beta_binomial_sd_recovery_data_1282(K, 12824)
  site <- rep(seq_len(10), length.out = nrow(dat))
  eta <- 0.5 * dat$x + drop(t(chol(K)) %*% stats::rnorm(40))[as.integer(dat$id)] * 0.5 +
    stats::rnorm(10, sd = 0.6)[site] + stats::rnorm(10, sd = 0.4)[site] * dat$x
  mu <- stats::plogis(eta)
  dat$success <- stats::rbinom(
    nrow(dat), 20L, stats::rbeta(nrow(dat), mu * 11, (1 - mu) * 11)
  )
  dat$failure <- 20L - dat$success
  dat$site <- factor(site)
  fits <- list(
    drmTMB(
      bf(cbind(success, failure) ~ x + phylo(1 | id, tree = tree) +
           (1 | site) + (0 + x | site), sigma ~ 1),
      family = beta_binomial(), data = dat
    ),
    drmTMB(
      bf(cbind(success, failure) ~ x + relmat(1 | id, K = K) + (1 | site),
         sigma ~ 1),
      family = beta_binomial(), data = dat
    )
  )
  for (fit in fits) {
    expect_equal(fit$opt$convergence, 0L)
    expect_equal(
      unname(predict(fit, dpar = "mu", type = "link")),
      unname(fit$obj$report(fit$obj$env$last.par.best)$eta_mu),
      tolerance = 1e-8
    )
  }
  expect_named(
    fits[[1L]]$sdpars$mu,
    c("(1 | site)", "(0 + x | site)", "phylo(1 | id)"),
    ignore.order = TRUE
  )
  expect_named(
    fits[[2L]]$sdpars$mu,
    c("(1 | site)", "relmat(1 | id)"),
    ignore.order = TRUE
  )
})

test_that("beta_binomial + phylo with constant sigma agrees with DRModels.jl (#1282)", {
  skip_on_cran()
  skip_if_not_installed("ape")
  # Reference values: DRModels.jl on Julia 1.10, 25 December 2026, same rows and
  # tree, drm(bf(@formula(cbind(s, fl) ~ x + phylo(1 | g)), @formula(sigma ~ 1)),
  # BetaBinomial(); data, tree). Stored values, so no Julia is needed here.
  half <- function(tips) {
    if (length(tips) == 1L) return(paste0(tips, ":0.25"))
    h <- length(tips) / 2
    paste0("(", half(tips[seq_len(h)]), ",", half(tips[h + seq_len(h)]), "):0.25")
  }
  tips <- paste0("sp", 1:16)
  tree <- ape::read.tree(text = sub(":0.25$", ";", half(tips)))
  success <- c(
    5, 7, 11, 3, 6, 6, 8, 8, 4, 8, 2, 6, 4, 9, 1, 8, 5, 0, 7, 6, 10, 11, 6, 10,
    2, 5, 0, 6, 6, 6, 2, 1, 6, 10, 12, 12, 10, 5, 4, 10, 9, 10, 10, 8, 5, 11,
    10, 7, 11, 2, 12, 2, 10, 6, 1, 5, 4, 8, 9, 6, 7, 8, 8, 10
  )
  dat <- data.frame(
    success = success,
    failure = 12 - success,
    x = c(
      0.47, 0.85, 2.01, 0.28, 0.74, 1.88, 1.41, 0.79, -1.36, 0.52, -0.94, 0.49,
      -1.73, 0.97, -1.43, 0.92, 0.16, -1.28, 1.49, 0.3, 0.54, -1.5, -0.6, 1.75,
      -1.34, 1.68, -1.26, 0.77, -0.64, -0.72, -0.72, -0.92, -0.65, -0.43, 1.63,
      0.09, 0.55, -1.65, -1.1, -0.97, -1.11, 1.45, -1.15, -0.6, -0.33, -0.03,
      -2.11, 0.15, 2.3, -1.88, 1.69, -0.72, 0.54, -0.57, -0.37, -0.83, -2.18,
      -0.5, -0.77, 0.02, -0.72, 0.4, -0.42, 0.22
    ),
    id = factor(rep(tips, each = 4), levels = tips)
  )
  fit <- drmTMB(
    bf(cbind(success, failure) ~ x + phylo(1 | id, tree = tree), sigma ~ 1),
    family = beta_binomial(), data = dat
  )
  expect_equal(as.numeric(logLik(fit)), -144.88326229866985, tolerance = 1e-7)
  expect_equal(unname(coef(fit, "mu")), c(0.3181114932624959, 0.652747739318238),
               tolerance = 1e-5)
  expect_equal(unname(coef(fit, "sigma")), -1.1632762094665852, tolerance = 1e-5)
  expect_equal(unname(log(fit$sdpars$mu)), -0.45293241430667286, tolerance = 1e-5)
})
