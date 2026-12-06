## Compare drmTMB parameter counts and Gaussian phylo fits with pinned
## DRModels.jl results, and Julia phylo_correlation with ape::vcv.
## Parameter counts must match exactly. Absolute log-likelihood differences
## must be < 1e-4 (< 1e-6 for the exact Gaussian phylo marginal likelihood).
## Max absolute differences must be < 1e-4 for parameter estimates and
## < 1e-8 for phylo_correlation matrices. Julia is not needed to run these tests.

ext_parity_path <- function(...) {
  test_path("fixtures", "drmjl-parity-ext", ...)
}

ext_parity_reference <- function() {
  read.csv(ext_parity_path("reference-ext.csv"), stringsAsFactors = FALSE)
}

ext_parity_rows <- function(ref, case_id, key) {
  ref[ref$case == case_id & ref$quantity == key, , drop = FALSE]
}

ext_parity_value <- function(ref, case_id, key, n = NULL) {
  z <- ext_parity_rows(ref, case_id, key)
  values <- z$value[order(z$j, z$i)]
  if (is.null(n)) return(values)
  matrix(values, nrow = n, ncol = n)
}

test_that("ext parity fixtures are pinned and complete", {
  pin <- "ffe6b6f33d7076e07797a1c5d5d850d9572fd11d"
  provenance <- readLines(ext_parity_path("PROVENANCE"))
  commit <- grep("^drmjl_commit:", provenance, value = TRUE)
  expect_identical(trimws(sub("^drmjl_commit:", "", commit)), pin)
  generator <- readLines(ext_parity_path("gen-reference-ext.jl"))
  expect_true(any(grepl(pin, generator, fixed = TRUE)))
  expect_true(all(file.exists(file.path(
    ext_parity_path(), c("gen-data-ext.R", "plant.nwk", "pollinator.nwk")
  ))))
  expect_true(all(file.exists(file.path(
    ext_parity_path(), c("gen-data-locscale.R", "data-locscale-phylo.csv", "locscale.nwk")
  ))))

  ref <- ext_parity_reference()
  expect_identical(names(ref), c("case", "quantity", "i", "j", "value"))
  expect_true(all(is.finite(ref$value)))
  expected <- list(
    dof_gaussian_fe = c("dof", "loglik"),
    dof_gaussian_re = c("dof", "loglik"),
    dof_poisson_fe = c("dof", "loglik"),
    phylo_interaction = c(
      "converged", "loglik", "beta", "sigma_e", "sigma_int", "dof",
      "corr_plant", "corr_pollinator"
    ),
    locscale_phylo = c(
      "converged", "loglik", "beta_mu", "beta_sigma", "sd_mu", "sd_sigma",
      "cor", "dof"
    )
  )
  expect_setequal(ref$case, names(expected))
  for (case_id in names(expected)) {
    expect_setequal(ref$quantity[ref$case == case_id], expected[[case_id]])
    for (key in expected[[case_id]]) {
      z <- ext_parity_rows(ref, case_id, key)
      ij <- switch(key,
        beta = expand.grid(i = 1:2, j = 0L),
        beta_mu = expand.grid(i = 1:2, j = 0L),
        beta_sigma = expand.grid(i = 1L, j = 0L),
        corr_plant = expand.grid(i = 1:8, j = 1:8),
        corr_pollinator = expand.grid(i = 1:6, j = 1:6),
        expand.grid(i = 0L, j = 0L)
      )
      idx <- order(z$j, z$i)
      expect_equal(z$i[idx], ij$i, tolerance = 0)
      expect_equal(z$j[idx], ij$j, tolerance = 0)
    }
  }

  sizes <- c(corr_plant = 8L, corr_pollinator = 6L)
  for (key in names(sizes)) {
    n <- sizes[[key]]
    corr <- ext_parity_value(ref, "phylo_interaction", key, n)
    expect_identical(dim(corr), c(n, n))
    expect_lt(max(abs(diag(corr) - 1)), 1e-12)
    expect_lt(max(abs(corr - t(corr))), 1e-12)
  }

  d <- read.csv(ext_parity_path("data-phylo-interaction.csv"))
  expect_identical(names(d), c("plant", "pollinator", "x", "y"))
  expect_identical(nrow(d), 48L)
  cells <- table(
    factor(d$plant, levels = paste0("pl", 1:8)),
    factor(d$pollinator, levels = paste0("po", 1:6))
  )
  expect_true(all(cells == 1L))
  ## Julia consumes y and X by position, so the row order itself is part of the
  ## fixture: plant-major, pollinator varying fastest.
  expect_identical(
    paste(d$plant, d$pollinator),
    paste(rep(paste0("pl", 1:8), each = 6L), rep(paste0("po", 1:6), times = 8L))
  )

  d <- read.csv(ext_parity_path("data-locscale-phylo.csv"), stringsAsFactors = FALSE)
  expect_identical(names(d), c("species", "x", "y"))
  expect_type(d$species, "character")
  expect_identical(nrow(d), 256L)
  expect_setequal(d$species, paste0("sp", 1:64))
  expect_true(all(table(d$species) == 4L))
})

test_that("locscale phylo tree tips match the fixture species", {
  skip_if_not_installed("ape")
  d <- read.csv(ext_parity_path("data-locscale-phylo.csv"), stringsAsFactors = FALSE)
  tr <- ape::read.tree(ext_parity_path("locscale.nwk"))
  expect_identical(sort(tr$tip.label), sort(unique(d$species)))
})

test_that("dof matches DRModels.jl", {
  skip_on_cran()
  ref <- ext_parity_reference()
  dg <- read.csv(test_path("fixtures", "drmjl-parity", "data-gaussian.csv"))
  dp <- read.csv(test_path("fixtures", "drmjl-parity", "data-poisson.csv"))
  dg$g <- factor(dg$g)

  fits <- suppressMessages(suppressWarnings(list(
    dof_gaussian_fe = drmTMB(bf(y ~ x, sigma ~ x), data = dg, family = gaussian()),
    dof_gaussian_re = drmTMB(
      bf(y ~ x + (1 | g), sigma ~ 1), data = dg, family = gaussian()
    ),
    dof_poisson_fe = drmTMB(bf(y ~ x), data = dp, family = poisson())
  )))

  for (case_id in names(fits)) {
    expect_identical(fits[[case_id]]$opt$convergence, 0L)
    ll <- logLik(fits[[case_id]])
    expect_true(attr(ll, "df") == ext_parity_value(ref, case_id, "dof"))
    expect_lt(abs(as.numeric(ll) - ext_parity_value(ref, case_id, "loglik")), 1e-4)
  }
})

test_that("phylo_interaction matches DRModels.jl", {
  skip_on_cran()
  skip_if_not_installed("ape")
  ref <- ext_parity_reference()
  value <- function(key) ext_parity_value(ref, "phylo_interaction", key)

  d <- read.csv(ext_parity_path("data-phylo-interaction.csv"))
  d$plant <- factor(d$plant)
  d$pollinator <- factor(d$pollinator)
  t1 <- ape::read.tree(ext_parity_path("plant.nwk"))
  t2 <- ape::read.tree(ext_parity_path("pollinator.nwk"))
  fit <- suppressMessages(suppressWarnings(drmTMB(
    bf(y ~ x + phylo_interaction(1 | plant:pollinator, tree1 = t1, tree2 = t2),
       sigma ~ 1),
    data = d, family = gaussian()
  )))

  converged <- fit$opt$convergence == 0L
  expect_true(converged)
  expect_true(as.integer(converged) == value("converged"))
  ll <- logLik(fit)
  expect_true(attr(ll, "df") == value("dof"))
  expect_lt(abs(as.numeric(ll) - value("loglik")), 1e-6)

  fe <- fixef(fit)
  expect_length(fe$mu, 2L)
  expect_lt(max(abs(fe$mu - value("beta"))), 1e-4)
  expect_lt(abs(exp(fe$sigma[[1L]]) - value("sigma_e")), 1e-4)
  sigma_int <- exp(unname(fit$opt$par["log_sd_phylo"]))
  expect_lt(abs(sigma_int - value("sigma_int")), 1e-4)
})

test_that("DRModels.jl phylo_correlation matches ape::vcv", {
  skip_if_not_installed("ape")
  ref <- ext_parity_reference()
  sizes <- c(plant = 8L, pollinator = 6L)
  for (tree_id in names(sizes)) {
    tree <- ape::read.tree(ext_parity_path(paste0(tree_id, ".nwk")))
    corr <- ape::vcv(tree, corr = TRUE)
    tips <- sort(rownames(corr))
    expected <- ext_parity_value(
      ref, "phylo_interaction", paste0("corr_", tree_id), sizes[[tree_id]]
    )
    expect_identical(dim(corr), dim(expected))
    expect_lt(max(abs(corr[tips, tips, drop = FALSE] - expected)), 1e-8)
  }
})

test_that("phylo_interaction result does not depend on row order", {
  skip_on_cran()
  skip_if_not_installed("ape")
  ref <- ext_parity_reference()
  d <- read.csv(ext_parity_path("data-phylo-interaction.csv"))
  d$plant <- factor(d$plant)
  d$pollinator <- factor(d$pollinator)
  t1 <- ape::read.tree(ext_parity_path("plant.nwk"))
  t2 <- ape::read.tree(ext_parity_path("pollinator.nwk"))
  ## Deterministic reversal-and-interleave shuffle; R matches cells by label,
  ## so the fit must reproduce the Julia (positional, Kronecker-order) values.
  d <- d[c(rev(seq(1L, nrow(d), by = 2L)), seq(2L, nrow(d), by = 2L)), ]
  fit <- suppressMessages(suppressWarnings(drmTMB(
    bf(y ~ x + phylo_interaction(1 | plant:pollinator, tree1 = t1, tree2 = t2),
       sigma ~ 1),
    data = d, family = gaussian()
  )))
  expect_identical(fit$opt$convergence, 0L)
  expect_lt(abs(as.numeric(logLik(fit)) -
                  ext_parity_value(ref, "phylo_interaction", "loglik")), 1e-6)
  expect_lt(max(abs(fixef(fit)$mu -
                      ext_parity_value(ref, "phylo_interaction", "beta"))), 1e-4)
})

test_that("locscale phylo (coupled) matches DRModels.jl", {
  skip_on_cran()
  skip_if_not_installed("ape")
  ref <- ext_parity_reference()
  value <- function(key) ext_parity_value(ref, "locscale_phylo", key)

  d <- read.csv(ext_parity_path("data-locscale-phylo.csv"), stringsAsFactors = FALSE)
  d$species <- factor(d$species)
  tr <- ape::read.tree(ext_parity_path("locscale.nwk"))
  fit <- suppressMessages(suppressWarnings(drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tr),
       sigma ~ 1 + phylo(1 | species, tree = tr)),
    family = gaussian(), data = d
  )))

  expect_identical(fit$opt$convergence, 0L)
  expect_true(as.integer(fit$opt$convergence == 0L) == value("converged"))
  ll <- logLik(fit)
  expect_true(attr(ll, "df") == value("dof"))
  expect_lt(abs(as.numeric(ll) - value("loglik")), 1e-6)

  fe <- fixef(fit)
  expect_length(fe$mu, 2L)
  expect_length(fe$sigma, 1L)
  expect_lt(max(abs(fe$mu - value("beta_mu"))), 1e-4)
  expect_lt(abs(fe$sigma[[1L]] - value("beta_sigma")), 1e-4)

  log_sd_phylo <- fit$opt$par[names(fit$opt$par) == "log_sd_phylo"]
  expect_length(log_sd_phylo, 2L)
  ## Check mu-first ordering against the labeled references, not by SD size.
  sd_mu <- exp(unname(log_sd_phylo[1L]))
  sd_sigma <- exp(unname(log_sd_phylo[2L]))
  expect_lt(abs(sd_mu - value("sd_mu")), 1e-4)
  expect_lt(abs(sd_sigma - value("sd_sigma")), 1e-4)
  cor <- tanh(unname(fit$opt$par[["eta_cor_phylo"]]))
  expect_lt(abs(cor - value("cor")), 1e-4)
})
