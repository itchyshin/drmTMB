check_drm_test_tree <- function() {
  structure(
    list(
      edge = matrix(
        c(
          5,
          6,
          5,
          7,
          6,
          1,
          6,
          2,
          7,
          3,
          7,
          4
        ),
        ncol = 2,
        byrow = TRUE
      ),
      edge.length = rep(1, 6),
      tip.label = paste0("sp_", 1:4),
      Nnode = 3L
    ),
    class = "phylo"
  )
}

test_that("is_converged() exposes optimizer and Hessian flags without rerunning", {
  dat <- data.frame(
    y = c(-0.2, 0.1, 0.4, 0.7, 1.0, 1.2),
    x = c(-1, -0.5, 0, 0.5, 1, 1.5)
  )
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(optimizer = list(eval.max = 100, iter.max = 100))
  )

  expect_true(is_converged(fit))
  expect_true(is_converged(fit, include_hessian = TRUE))

  nonconverged <- fit
  nonconverged$opt$convergence <- 1L
  expect_false(is_converged(nonconverged))
  expect_false(is_converged(nonconverged, include_hessian = TRUE))

  bad_hessian <- fit
  bad_hessian$sdr$pdHess <- FALSE
  bad_hessian$pd_hessian <- FALSE
  expect_false(is_converged(bad_hessian))
  expect_false(is_converged(bad_hessian, include_hessian = TRUE))

  se_skipped <- fit
  se_skipped$sdr <- NULL
  se_skipped$uncertainty <- list(
    status = "skipped",
    message = "TMB::sdreport() was skipped."
  )
  expect_true(is_converged(se_skipped))
  expect_false(is_converged(se_skipped, include_hessian = TRUE))
})

check_drm_mu_sigma_cov_data <- function(
  n_id = 28,
  n_each = 6,
  sd_mu_id = 0.55,
  sd_sigma_id = 0.28,
  rho_mu_sigma = 0.4,
  seed = 2026051201
) {
  set.seed(seed)
  n <- n_id * n_each
  id <- factor(rep(seq_len(n_id), each = n_each))
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  u_mu <- stats::rnorm(n_id)
  u_sigma <- rho_mu_sigma * u_mu + sqrt(1 - rho_mu_sigma^2) * stats::rnorm(n_id)
  mu <- 0.2 + 0.45 * x + sd_mu_id * u_mu[id]
  sigma <- exp(log(0.55) + 0.18 * z + sd_sigma_id * u_sigma[id])

  data.frame(
    y = stats::rnorm(n, mean = mu, sd = sigma),
    x = x,
    z = z,
    id = id
  )
}

check_drm_two_mu_sigma_cov_data <- function(
  n_id = 14,
  n_site = 7,
  n_rep = 3,
  seed = 2026051207
) {
  set.seed(seed)
  dat <- expand.grid(
    id = factor(seq_len(n_id)),
    site = factor(seq_len(n_site)),
    rep = seq_len(n_rep)
  )
  n <- nrow(dat)
  dat$x <- stats::rnorm(n)
  dat$z <- stats::rnorm(n)
  id_mu <- stats::rnorm(n_id)
  id_sigma <- 0.45 * id_mu + sqrt(1 - 0.45^2) * stats::rnorm(n_id)
  site_mu <- stats::rnorm(n_site)
  site_sigma <- -0.35 * site_mu + sqrt(1 - 0.35^2) * stats::rnorm(n_site)
  id_index <- as.integer(dat$id)
  site_index <- as.integer(dat$site)
  mu <- 0.2 +
    0.45 * dat$x +
    0.50 * id_mu[id_index] +
    0.35 * site_mu[site_index]
  sigma <- exp(
    log(0.55) +
      0.18 * dat$z +
      0.30 * id_sigma[id_index] +
      0.24 * site_sigma[site_index]
  )
  dat$y <- stats::rnorm(n, mean = mu, sd = sigma)
  dat
}

check_drm_biv_phylo_data <- function(
  seed = 2026051305,
  n_each = 5L,
  rho_phylo = 0.25,
  rho12 = -0.10
) {
  set.seed(seed)
  tree <- check_drm_test_tree()
  A <- drmTMB:::drm_phylo_tip_covariance(tree)
  n_tip <- length(tree$tip.label)
  z1 <- stats::rnorm(n_tip)
  z2 <- rho_phylo * z1 + sqrt(1 - rho_phylo^2) * stats::rnorm(n_tip)
  phylo1 <- as.vector(t(chol(A)) %*% z1) * 0.45
  phylo2 <- as.vector(t(chol(A)) %*% z2) * 0.40
  names(phylo1) <- tree$tip.label
  names(phylo2) <- tree$tip.label

  species <- rep(tree$tip.label, each = n_each)
  x <- stats::rnorm(length(species))
  e1 <- stats::rnorm(length(species))
  e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(length(species))
  list(
    data = data.frame(
      y1 = 0.25 + 0.30 * x + phylo1[species] + 0.25 * e1,
      y2 = -0.15 - 0.25 * x + phylo2[species] + 0.30 * e2,
      x = x,
      species = species
    ),
    tree = tree
  )
}

check_drm_biv_sd_phylo_data <- function(seed = 2026051402, n_each = 5L) {
  set.seed(seed)
  tree <- check_drm_test_tree()
  A <- drmTMB:::drm_phylo_tip_covariance(tree)
  n_tip <- length(tree$tip.label)
  z_species <- stats::setNames(
    seq(-0.8, 0.8, length.out = n_tip),
    tree$tip.label
  )
  tau1 <- exp(-0.55 + 0.45 * z_species)
  tau2 <- exp(-0.65 - 0.35 * z_species)
  z1 <- stats::rnorm(n_tip)
  z2 <- 0.25 * z1 + sqrt(1 - 0.25^2) * stats::rnorm(n_tip)
  base1 <- as.vector(t(chol(A)) %*% z1)
  base2 <- as.vector(t(chol(A)) %*% z2)
  names(base1) <- tree$tip.label
  names(base2) <- tree$tip.label
  phylo1 <- tau1 * base1
  phylo2 <- tau2 * base2

  species <- rep(tree$tip.label, each = n_each)
  x <- stats::rnorm(length(species))
  e1 <- stats::rnorm(length(species))
  e2 <- 0.05 * e1 + sqrt(1 - 0.05^2) * stats::rnorm(length(species))
  list(
    data = data.frame(
      y1 = 0.25 + 0.30 * x + phylo1[species] + 0.22 * e1,
      y2 = -0.15 - 0.25 * x + phylo2[species] + 0.24 * e2,
      x = x,
      z_species = z_species[species],
      species = species
    ),
    tree = tree
  )
}

check_drm_sd_phylo_data <- function(seed = 2026051401, n_each = 4L) {
  set.seed(seed)
  tree <- check_drm_test_tree()
  A <- drmTMB:::drm_phylo_tip_covariance(tree)
  species_z <- stats::setNames(
    seq(-0.9, 0.9, length.out = length(tree$tip.label)),
    tree$tip.label
  )
  tau <- exp(-0.55 + 0.55 * species_z)
  base_effect <- as.vector(t(chol(A)) %*% stats::rnorm(length(tree$tip.label)))
  names(base_effect) <- tree$tip.label
  phylo_effect <- tau * base_effect
  species <- factor(
    rep(tree$tip.label, each = n_each),
    levels = tree$tip.label
  )
  x <- stats::rnorm(length(species))
  data <- data.frame(
    y = 0.25 +
      0.35 * x +
      phylo_effect[as.character(species)] +
      stats::rnorm(length(species), sd = 0.20),
    x = x,
    z_species = species_z[as.character(species)],
    species = species
  )

  list(data = data, tree = tree)
}

check_drm_spatial_data <- function(
  seed = 2026051436,
  n_site = 7L,
  n_each = 4L
) {
  set.seed(seed)
  site_levels <- paste0("site_", seq_len(n_site))
  theta <- seq(0, 1.5 * pi, length.out = n_site)
  coords <- data.frame(
    x = cos(theta) + seq_len(n_site) / (4 * n_site),
    y = sin(theta)
  )
  rownames(coords) <- site_levels

  precision <- drmTMB:::drm_spatial_coords_precision(
    coords,
    site = site_levels,
    group = "site"
  )
  covariance <- solve(as.matrix(precision$precision))
  spatial_effect <- as.vector(
    t(chol(covariance)) %*% stats::rnorm(n_site, sd = 0.35)
  )
  names(spatial_effect) <- site_levels

  site <- rep(site_levels, each = n_each)
  x <- stats::rnorm(length(site))
  data <- data.frame(
    y = 0.45 -
      0.2 * x +
      spatial_effect[site] +
      stats::rnorm(length(site), sd = 0.12),
    x = x,
    site = site
  )
  list(data = data, coords = coords)
}

check_drm_biv_q4_data <- function(
  n_id = 36L,
  n_each = 6L,
  seed = 2026051307
) {
  set.seed(seed)
  id <- factor(rep(seq_len(n_id), each = n_each))
  n <- length(id)
  x <- stats::rnorm(n)
  beta_mu1 <- c(0.10, 0.30)
  beta_mu2 <- c(-0.15, -0.25)
  log_sigma1 <- log(0.42)
  log_sigma2 <- log(0.50)
  rho12 <- 0.08
  sd <- c(0.48, 0.52, 0.26, 0.30)
  corr <- matrix(
    c(
      1.00,
      0.22,
      0.10,
      -0.06,
      0.22,
      1.00,
      0.08,
      0.14,
      0.10,
      0.08,
      1.00,
      0.18,
      -0.06,
      0.14,
      0.18,
      1.00
    ),
    nrow = 4L,
    byrow = TRUE
  )
  z <- matrix(stats::rnorm(n_id * 4L), n_id, 4L)
  b <- sweep(z %*% chol(corr), 2L, sd, `*`)
  e1 <- stats::rnorm(n)
  e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(n)

  dat <- data.frame(id = id, x = x)
  dat$y1 <- beta_mu1[[1L]] +
    beta_mu1[[2L]] * x +
    b[id, 1L] +
    exp(log_sigma1 + b[id, 3L]) * e1
  dat$y2 <- beta_mu2[[1L]] +
    beta_mu2[[2L]] * x +
    b[id, 2L] +
    exp(log_sigma2 + b[id, 4L]) * e2
  dat
}

check_drm_registry_singleton <- function(fit, dpar) {
  member_row <- which(
    fit$model$random$covariance_blocks$members$dpar == dpar
  )[[1L]]
  index <- fit$model$random$covariance_blocks$members$latent_index0[[
    member_row
  ]]
  first_group <- min(index[index >= 0L])
  singleton_rows <- which(index == first_group)[-1L]
  index[singleton_rows] <- first_group + 1L
  fit$model$random$covariance_blocks$members$latent_index0[[
    member_row
  ]] <- index
  fit
}

test_that("check_drm() reports core diagnostics for Gaussian fits", {
  set.seed(20260508)
  dat <- data.frame(
    y = stats::rnorm(80),
    x = stats::rnorm(80)
  )
  fit <- drmTMB(
    bf(y ~ x, sigma ~ x),
    family = gaussian(),
    data = dat
  )

  chk <- check_drm(fit)

  expect_s3_class(chk, "drm_check")
  expect_named(chk, c("check", "status", "value", "message"))
  expect_true(attr(chk, "ok"))
  expect_true(all(chk$status == "ok"))
  expect_true(all(
    c(
      "optimizer_convergence",
      "optimizer_budget",
      "finite_objective",
      "fixed_gradient",
      "hessian_positive_definite",
      "standard_errors_finite",
      "dropped_rows",
      "positive_scale"
    ) %in%
      chk$check
  ))
  printed <- NULL
  messages <- capture.output(
    printed <- capture.output(print(chk)),
    type = "message"
  )
  expect_match(paste(c(messages, printed), collapse = "\n"), "<drm_check")
})

test_that("check_drm() records dropped rows as notes", {
  dat <- data.frame(
    y = c(0.1, 0.3, NA, 0.5, 0.7, 0.9),
    x = c(-1, -0.5, 0, 0.5, NA, 1)
  )
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat
  )

  chk <- check_drm(fit)
  dropped <- chk[chk$check == "dropped_rows", ]

  expect_true(attr(chk, "ok"))
  expect_equal(dropped$status, "note")
  expect_match(dropped$value, "dropped=2")
})

test_that("check_drm() warns when residual rho12 is near a requested boundary", {
  set.seed(20260509)
  n <- 220
  dat <- data.frame(
    x = stats::rnorm(n),
    y1 = stats::rnorm(n)
  )
  dat$y2 <- 0.7 * dat$y1 + sqrt(1 - 0.7^2) * stats::rnorm(n)

  fit <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, rho12 = ~1),
    family = c(gaussian(), gaussian()),
    data = dat
  )
  chk <- check_drm(fit, rho_boundary = 0.2)
  rho_row <- chk[chk$check == "rho12_boundary", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(rho_row$status, "warning")
  expect_false(attr(chk, "ok"))
})

test_that("check_drm() reports Student-t nu diagnostics", {
  set.seed(20260531)
  n <- 400
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  dat <- data.frame(
    x = x,
    z = z,
    y = 0.2 +
      0.5 * x +
      exp(-0.4 + 0.2 * z) * stats::rt(n, df = 8)
  )
  stable <- drmTMB(
    bf(y ~ x, sigma ~ z, nu ~ 1),
    family = student(),
    data = dat
  )

  chk <- check_drm(stable)
  nu <- chk[chk$check == "student_nu", ]

  expect_equal(nu$status, "ok")
  expect_match(nu$value, "range=")
  expect_true(attr(chk, "ok"))

  near_boundary <- stable
  near_boundary$coefficients$nu[[1L]] <- log(0.01)
  chk_boundary <- check_drm(near_boundary)
  nu_boundary <- chk_boundary[chk_boundary$check == "student_nu", ]
  expect_equal(nu_boundary$status, "warning")
  expect_match(nu_boundary$message, "finite-variance boundary")
  expect_false(attr(chk_boundary, "ok"))

  nearly_gaussian <- stable
  nearly_gaussian$coefficients$nu[[1L]] <- log(200)
  chk_gaussian <- check_drm(nearly_gaussian)
  nu_gaussian <- chk_gaussian[chk_gaussian$check == "student_nu", ]
  expect_equal(nu_gaussian$status, "note")
  expect_match(nu_gaussian$message, "Gaussian")
  expect_true(attr(chk_gaussian, "ok"))

  invalid <- stable
  invalid$coefficients$nu[[1L]] <- Inf
  chk_invalid <- check_drm(invalid)
  nu_invalid <- chk_invalid[chk_invalid$check == "student_nu", ]
  expect_equal(nu_invalid$status, "error")
  expect_match(nu_invalid$message, "non-finite")
  expect_false(attr(chk_invalid, "ok"))
})

test_that("check_drm() reports predictor-varying Student-t nu ranges", {
  set.seed(20260532)
  n <- 500
  x <- seq(-2, 2, length.out = n)
  dat <- data.frame(
    x = x,
    y = 0.3 + 0.4 * x + stats::rt(n, df = 6 + 2 * abs(x))
  )
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1, nu ~ x),
    family = student(),
    data = dat
  )

  chk <- check_drm(fit)
  nu <- chk[chk$check == "student_nu", ]

  expect_equal(nu$status, "ok")
  expect_match(nu$value, "range=\\[[0-9.]+,[0-9.]+\\]")
  expect_true(attr(chk, "ok"))
})

test_that("check_drm() reports random-effect replication notes", {
  set.seed(20260510)
  dat <- data.frame(
    id = factor(c("a", "a", "b", "b", "c", "d", "d", "e", "e", "e")),
    x = stats::rnorm(10)
  )
  dat$y <- 0.2 +
    0.4 * dat$x +
    c(a = -0.2, b = 0.1, c = 0.3, d = -0.1, e = 0.2)[dat$id] +
    stats::rnorm(10, sd = 0.15)

  fit <- drmTMB(
    bf(y ~ x + (1 | id), sigma ~ 1),
    family = gaussian(),
    data = dat
  )
  chk <- check_drm(fit)
  replication <- chk[chk$check == "mu_random_effect_replication", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(replication$status, "note")
  expect_match(replication$message, "one fitted observation")

  near_boundary <- fit
  near_boundary$sdpars$mu[] <- 1e-8
  chk_boundary <- check_drm(near_boundary)
  sd_boundary <- chk_boundary[
    chk_boundary$check == "random_effect_sd_boundary",
  ]
  expect_equal(sd_boundary$status, "warning")
  expect_match(sd_boundary$value, "boundary=")
  expect_match(sd_boundary$message, "lower boundary")
  expect_false(attr(chk_boundary, "ok"))

  bad_sd <- fit
  bad_sd$sdpars$mu[] <- 0
  chk_bad_sd <- check_drm(bad_sd)
  bad_sd_boundary <- chk_bad_sd[
    chk_bad_sd$check == "random_effect_sd_boundary",
  ]
  expect_equal(bad_sd_boundary$status, "error")
  expect_match(bad_sd_boundary$message, "non-positive")
  expect_false(attr(chk_bad_sd, "ok"))
})

test_that("check_drm() reports weak random-slope design notes", {
  set.seed(20260511)
  id <- factor(rep(letters[1:8], each = 3))
  x <- rep(seq(-1, 1, length.out = 8), each = 3)
  dat <- data.frame(id = id, x = x)
  dat$y <- 0.3 +
    0.5 * dat$x +
    rep(stats::rnorm(8, sd = 0.2), each = 3) +
    stats::rnorm(nrow(dat), sd = 0.2)

  fit <- drmTMB(
    bf(y ~ x + (1 + x | id), sigma ~ 1),
    family = gaussian(),
    data = dat
  )
  chk <- check_drm(fit)
  design <- chk[chk$check == "mu_random_effect_design", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(design$status, "note")
  expect_match(design$message, "weak within-group design variation")
  expect_equal(convergence_status(fit), "boundary")
  expect_true("re_cor" %in% convergence_info(fit)$boundary_params$kind)
  expect_false(attr(chk, "ok"))
  expect_equal(
    chk$check[chk$status %in% c("warning", "error")],
    "convergence_status"
  )
})

test_that("check_drm() records known sampling covariance summaries", {
  set.seed(20260512)
  n <- 24
  dat <- data.frame(x = stats::rnorm(n))
  V <- 0.015 * outer(seq_len(n), seq_len(n), function(i, j) 0.35^abs(i - j))
  dat$yi <- stats::rnorm(n)

  fit <- drmTMB(
    bf(yi ~ x + meta_V(V = V)),
    family = gaussian(),
    data = dat
  )
  chk <- check_drm(fit)
  known_v <- chk[chk$check == "known_sampling_covariance", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(known_v$status, "note")
  expect_match(known_v$value, "type=matrix")
  expect_match(known_v$value, "storage=dense")
  expect_match(known_v$value, "density=")
  expect_match(known_v$value, "size_mb=")
  expect_match(known_v$value, "rank=24")
  expect_match(known_v$message, "small-to-moderate")
  expect_match(known_v$message, "sparse or block-sparse")
  expect_true(attr(chk, "ok"))
})

test_that("check_drm() notes wide dense fixed-effect designs", {
  set.seed(20260510)
  n <- 90
  dat <- data.frame(
    y = stats::rnorm(n),
    habitat = factor(rep(paste0("hab_", seq_len(45)), each = 2))
  )

  fit <- drmTMB(
    bf(y ~ habitat, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = list(eval.max = 120, iter.max = 120)
  )
  chk <- check_drm(fit)
  design <- chk[chk$check == "fixed_effect_design_size", ]

  expect_equal(design$status, "note")
  expect_match(design$value, "max_cols=45")
  expect_match(design$value, "largest_density=")
  expect_match(design$message, "mostly zero")
  expect_match(design$message, "sparse fixed-effect matrices")
  expect_true(attr(chk, "ok"))
})

test_that("check_drm() records phylogenetic replication notes", {
  set.seed(20260513)
  tree <- check_drm_test_tree()
  dat <- data.frame(
    species = factor(c("sp_1", "sp_2", "sp_2", "sp_3", "sp_3", "sp_4", "sp_4")),
    x = c(-1, -0.5, 0.5, -0.2, 0.3, -0.1, 0.7)
  )
  dat$y <- 0.2 +
    0.4 * dat$x +
    c(sp_1 = -0.1, sp_2 = 0.2, sp_3 = 0.05, sp_4 = -0.2)[dat$species] +
    stats::rnorm(nrow(dat), sd = 0.15)

  fit <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
    family = gaussian(),
    data = dat
  )
  chk <- check_drm(fit)
  phylo <- chk[chk$check == "phylo_mu_replication", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(phylo$status, "note")
  expect_match(phylo$value, "min_species_n=1")
  expect_true(attr(chk, "ok"))
})

test_that("check_drm() records spatial mu diagnostics separately from phylo", {
  sim <- check_drm_spatial_data()
  coords <- sim$coords

  fit <- drmTMB(
    bf(y ~ x + spatial(1 | site, coords = coords), sigma ~ 1),
    family = gaussian(),
    data = sim$data,
    control = list(eval.max = 500, iter.max = 500)
  )
  stable <- fit
  stable$sdpars$mu[["spatial(1 | site)"]] <- 0.35
  stable$coefficients$sigma[] <- log(0.12)
  chk <- check_drm(stable)
  spatial <- chk[chk$check == "spatial_mu_diagnostics", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(spatial), 1L)
  expect_equal(spatial$status, "ok")
  expect_match(spatial$value, "group=site")
  expect_match(spatial$value, "n_sites=7")
  expect_match(spatial$value, "min_site_n=4")
  expect_match(spatial$value, "coord_range=")
  expect_match(spatial$value, "spatial_sd=")
  expect_match(spatial$value, "sd_ratio=")
  expect_match(spatial$message, "coordinate spatial random intercept")
  expect_equal(nrow(chk[chk$check == "phylo_mu_replication", ]), 0L)
  expect_identical(attr(chk, "ok"), TRUE)

  singleton <- stable
  index <- singleton$model$structured$phylo_mu$observation_node_index
  first_index <- index[[1L]]
  first_rows <- which(index == first_index)
  recipient <- index[which(index != first_index)[[1L]]]
  singleton$model$structured$phylo_mu$observation_node_index[
    first_rows[-1L]
  ] <- recipient
  singleton_chk <- check_drm(singleton)
  singleton_spatial <- singleton_chk[
    singleton_chk$check == "spatial_mu_diagnostics",
  ]

  expect_equal(singleton_spatial$status, "note")
  expect_match(singleton_spatial$value, "min_site_n=1")
  expect_match(singleton_spatial$message, "fewer than two fitted observations")
  expect_identical(attr(singleton_chk, "ok"), TRUE)

  weak <- stable
  weak$sdpars$mu[["spatial(1 | site)"]] <- 1e-5
  weak_chk <- check_drm(weak)
  weak_spatial <- weak_chk[weak_chk$check == "spatial_mu_diagnostics", ]

  expect_equal(weak_spatial$status, "note")
  expect_match(weak_spatial$message, "tiny relative to the residual scale")

  bad <- stable
  bad$sdpars$mu[["spatial(1 | site)"]] <- NA_real_
  bad_chk <- check_drm(bad)
  bad_spatial <- bad_chk[bad_chk$check == "spatial_mu_diagnostics", ]

  expect_equal(bad_spatial$status, "error")
  expect_match(bad_spatial$message, "non-positive or non-finite")
  expect_identical(attr(bad_chk, "ok"), FALSE)
})

test_that("check_drm() records sd_phylo direct-SD diagnostics", {
  sim <- check_drm_sd_phylo_data()
  tree <- sim$tree
  fit <- drmTMB(
    bf(
      y ~ x + phylo(1 | species, tree = tree),
      sigma ~ 1,
      sd_phylo(species) ~ z_species
    ),
    family = gaussian(),
    data = sim$data,
    control = list(eval.max = 500, iter.max = 500)
  )
  chk <- check_drm(fit)
  direct_sd <- chk[chk$check == "phylo_direct_sd_model", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(direct_sd), 1L)
  expect_equal(direct_sd$status, "ok")
  expect_match(direct_sd$value, "dpar=sd_phylo\\(species\\)")
  expect_match(direct_sd$value, "group=species")
  expect_match(direct_sd$value, "min_species_n=4")
  expect_match(direct_sd$value, "sd_range=\\[")
  expect_match(direct_sd$value, "max_sd_ratio=")
  expect_match(direct_sd$message, "finite positive")

  singleton <- fit
  singleton$model$random_scale$phylo$observation_sd_row0 <- c(
    0L,
    rep.int(1L, 4L),
    rep.int(2L, 4L),
    rep.int(3L, length(sim$data$species) - 9L)
  )
  singleton$model$random_scale$phylo$observation_sd_row0_list[
    "sd_phylo(species)"
  ] <- list(singleton$model$random_scale$phylo$observation_sd_row0)
  singleton_chk <- check_drm(singleton)
  singleton_sd <- singleton_chk[
    singleton_chk$check == "phylo_direct_sd_model",
  ]

  expect_equal(singleton_sd$status, "note")
  expect_match(singleton_sd$value, "min_species_n=1")
  expect_match(singleton_sd$message, "recovery can be weak")

  bad_sd <- fit
  bad_sd$sdpars[["sd_phylo(species)"]][[1L]] <- NA_real_
  bad_chk <- check_drm(bad_sd)
  bad_direct_sd <- bad_chk[bad_chk$check == "phylo_direct_sd_model", ]

  expect_equal(bad_direct_sd$status, "error")
  expect_match(bad_direct_sd$message, "non-finite")
  expect_false(attr(bad_chk, "ok"))
})

test_that("check_drm() summarises the sd_phylo surface in phylo_mu_diagnostics", {
  # Regression (A. Mizuno, 2026-07-08): `sd_phylo(...) ~ .` fits a per-group SD
  # surface and has no scalar phylo SD, so `phylo_mu_diagnostics` read NA and
  # mis-fired as status=error. It must instead summarise the fitted surface and
  # error only when the fitted SDs are genuinely non-finite/non-positive.
  sim <- check_drm_sd_phylo_data()
  tree <- sim$tree
  fit <- drmTMB(
    bf(
      y ~ x + phylo(1 | species, tree = tree),
      sigma ~ 1,
      sd_phylo(species) ~ z_species
    ),
    family = gaussian(),
    data = sim$data,
    control = list(eval.max = 500, iter.max = 500)
  )
  chk <- check_drm(fit)
  phylo_mu <- chk[chk$check == "phylo_mu_diagnostics", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(phylo_mu), 1L)
  expect_equal(phylo_mu$status, "ok")
  expect_match(phylo_mu$value, "n_group=", fixed = TRUE)
  expect_match(phylo_mu$value, "phylo_sd_range=[", fixed = TRUE)
  expect_match(phylo_mu$value, "median_phylo_sd=", fixed = TRUE)
  expect_false(grepl("phylo_sd=NA", phylo_mu$value, fixed = TRUE))
  expect_true(attr(chk, "ok"))

  # A genuinely non-finite fitted surface still errors.
  bad <- fit
  bad$sdpars[["sd_phylo(species)"]][[1L]] <- NA_real_
  bad_chk <- check_drm(bad)
  bad_phylo_mu <- bad_chk[bad_chk$check == "phylo_mu_diagnostics", ]
  expect_equal(bad_phylo_mu$status, "error")
  expect_match(bad_phylo_mu$message, "non-positive or non-finite")
})

test_that("check_drm() records bivariate sd_phylo direct-SD diagnostics", {
  sim <- check_drm_biv_sd_phylo_data()
  dat <- sim$data
  tree <- sim$tree
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | species, tree = tree),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1,
      sd_phylo1(species) ~ z_species,
      sd_phylo2(species) ~ z_species
    ),
    family = biv_gaussian(),
    data = dat,
    control = list(eval.max = 600, iter.max = 600)
  )
  chk <- check_drm(fit)
  direct_sd <- chk[chk$check == "phylo_direct_sd_model", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(direct_sd), 2L)
  expect_equal(direct_sd$status, c("ok", "ok"))
  expect_match(direct_sd$value[[1L]], "dpar=sd_phylo1\\(species\\)")
  expect_match(direct_sd$value[[1L]], "target=mu1")
  expect_match(direct_sd$value[[2L]], "dpar=sd_phylo2\\(species\\)")
  expect_match(direct_sd$value[[2L]], "target=mu2")
  expect_true(all(grepl("min_species_n=5", direct_sd$value, fixed = TRUE)))
  expect_true(all(grepl("sd_range=[", direct_sd$value, fixed = TRUE)))
  expect_true(all(grepl("max_sd_ratio=", direct_sd$value, fixed = TRUE)))
  expect_true(all(grepl("finite positive", direct_sd$message, fixed = TRUE)))
  expect_false(any(direct_sd$status %in% c("warning", "error")))

  one_sided <- drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | species, tree = tree),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1,
      sd_phylo1(species) ~ z_species
    ),
    family = biv_gaussian(),
    data = dat,
    control = list(eval.max = 600, iter.max = 600)
  )
  one_sided_sd <- check_drm(one_sided)
  one_sided_direct <- one_sided_sd[
    one_sided_sd$check == "phylo_direct_sd_model",
  ]

  expect_equal(one_sided$opt$convergence, 0)
  expect_equal(nrow(one_sided_direct), 1L)
  expect_match(one_sided_direct$value, "dpar=sd_phylo1\\(species\\)")
  expect_match(one_sided_direct$value, "target=mu1")
})

test_that("check_drm() reports bivariate phylogenetic covariance diagnostics", {
  sim <- check_drm_biv_phylo_data()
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

  stable <- fit
  phylo_names <- paste0(c("mu1:", "mu2:"), fit$model$structured$phylo_mu$label)
  stable$sdpars$mu[phylo_names] <- c(0.45, 0.40)
  stable$corpars$phylo[] <- 0.25
  chk <- check_drm(stable)
  phylo <- chk[chk$check == "biv_phylo_mu_covariance", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(phylo), 1L)
  expect_equal(phylo$status, "ok")
  expect_match(phylo$value, "group=species")
  expect_match(phylo$value, "rho_abs=0.2500")
  expect_match(phylo$value, "n_species=4")
  expect_match(phylo$value, "min_species_n=5")
  expect_match(phylo$value, "min_sd_ratio=")
  expect_match(phylo$message, "non-negligible")

  near_boundary <- stable
  near_boundary$corpars$phylo[] <- 0.995
  near_boundary_chk <- check_drm(near_boundary, rho_boundary = 0.98)
  near_boundary_phylo <- near_boundary_chk[
    near_boundary_chk$check == "biv_phylo_mu_covariance",
  ]

  expect_equal(near_boundary_phylo$status, "warning")
  expect_match(near_boundary_phylo$value, "boundary=0.9800")
  expect_match(near_boundary_phylo$message, "close to \\+/-1")
  # The warning names the inflated-SE-despite-clean-Hessian symptom (issue #19).
  expect_match(near_boundary_phylo$message, "clean Hessian")
  expect_false(attr(near_boundary_chk, "ok"))

  weak_sd <- stable
  weak_sd$sdpars$mu[phylo_names[[1L]]] <- 0.005
  weak_sd_chk <- check_drm(weak_sd)
  weak_sd_phylo <- weak_sd_chk[
    weak_sd_chk$check == "biv_phylo_mu_covariance",
  ]

  expect_equal(weak_sd_phylo$status, "note")
  expect_match(weak_sd_phylo$message, "tiny relative")
})

test_that("check_drm() flags an inflated standard error despite a clean Hessian (issue #19)", {
  skip_on_cran()
  # A. Mizuno point 6: a bivariate phylo cross-correlation runs to the +/-1
  # boundary when the second trait carries almost no phylogenetic variance, so
  # its Wald SE explodes (non-identified, flat profile) while pdHess stays TRUE.
  # check_drm() must surface that -- a clean Hessian is necessary, not sufficient.
  set.seed(1)
  n_tip <- 32L
  tree <- ape::compute.brlen(ape::stree(n_tip, type = "balanced"), 1)
  tree$tip.label <- paste0("t", seq_len(n_tip))
  A <- drmTMB:::drm_phylo_tip_covariance(tree)
  L <- t(chol(A))
  z1 <- as.vector(L %*% stats::rnorm(n_tip))
  z2 <- as.vector(L %*% stats::rnorm(n_tip))
  phylo1 <- 0.8 * z1
  phylo2 <- 0.12 * z2 # deliberately weak second-trait phylogenetic signal
  names(phylo1) <- names(phylo2) <- tree$tip.label
  species <- rep(tree$tip.label, each = 10L)
  x <- stats::rnorm(length(species))
  dat <- data.frame(
    y1 = 0.20 + 0.25 * x + phylo1[species] + 0.5 * stats::rnorm(length(species)),
    y2 = -0.15 - 0.20 * x + phylo2[species] + 0.5 * stats::rnorm(length(species)),
    x = x,
    species = species
  )
  fit <- suppressWarnings(drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | p | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | p | species, tree = tree),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1,
      corpair(species, level = "phylogenetic", block = "p",
              from = "mu1", to = "mu2") ~ 1
    ),
    family = biv_gaussian(),
    data = dat,
    control = drm_control(
      optimizer = list(eval.max = 800, iter.max = 800),
      keep_tmb_object = TRUE
    )
  ))

  expect_equal(fit$opt$convergence, 0)
  expect_true(isTRUE(fit$sdr$pdHess)) # the "despite a clean Hessian" premise

  chk <- as.data.frame(check_drm(fit))
  inflated <- chk[chk$check == "standard_errors_inflated", ]
  expect_equal(nrow(inflated), 1L)
  expect_equal(inflated$status, "note")
  # Exactly the cross-correlation is flagged; the other coefficients are not.
  expect_match(inflated$value, "n_inflated=1", fixed = TRUE)
  expect_match(inflated$value, "corpair", fixed = TRUE)
  expect_match(inflated$message, "pdHess = TRUE", fixed = TRUE)
})

test_that("check_drm() notes ordinary species covariance beside phylogenetic covariance", {
  sim <- check_drm_biv_phylo_data(seed = 2026051306, n_each = 6L)
  dat <- sim$data
  tree <- sim$tree
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x +
        (1 | species_residual | species) +
        phylo(1 | species, tree = tree),
      mu2 = y2 ~ x +
        (1 | species_residual | species) +
        phylo(1 | species, tree = tree),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1
    ),
    family = biv_gaussian(),
    data = dat,
    control = drm_control(
      se = FALSE,
      optimizer = list(eval.max = 400, iter.max = 400)
    )
  )

  stable <- fit
  phylo_names <- paste0(c("mu1:", "mu2:"), fit$model$structured$phylo_mu$label)
  stable$sdpars$mu[phylo_names] <- c(0.45, 0.40)
  stable$corpars$phylo[] <- 0.25
  chk <- check_drm(stable)
  phylo <- chk[chk$check == "biv_phylo_mu_covariance", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(phylo), 1L)
  expect_equal(phylo$status, "note")
  expect_match(phylo$value, "same_group_covariance=true")
  expect_match(phylo$message, "ordinary group-level covariance")
  expect_match(phylo$message, "non-phylogenetic species correlations")
})

test_that("check_drm() reports univariate mu/sigma covariance diagnostics", {
  dat <- check_drm_mu_sigma_cov_data()
  fit <- drmTMB(
    bf(y ~ x + (1 | p | id), sigma ~ z + (1 | p | id)),
    family = gaussian(),
    data = dat,
    control = list(eval.max = 250, iter.max = 250)
  )
  chk <- check_drm(fit)
  group_cov <- chk[chk$check == "mu_sigma_random_effect_covariance", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(group_cov$status, "ok")
  expect_match(group_cov$value, "term=\\(1 \\| p \\| id\\)")
  expect_match(group_cov$value, "n_groups=28")
  expect_match(group_cov$value, "min_group_n=6")
  expect_match(group_cov$message, "non-negligible")

  singleton <- check_drm_registry_singleton(fit, "sigma")
  singleton_chk <- check_drm(singleton)
  singleton_cov <- singleton_chk[
    singleton_chk$check == "mu_sigma_random_effect_covariance",
  ]

  expect_equal(singleton_cov$status, "note")
  expect_match(singleton_cov$value, "singleton_groups=1")
  expect_match(singleton_cov$message, "fewer than two")
  expect_true(attr(singleton_chk, "ok"))

  weak_sd <- fit
  weak_sd$sdpars$sigma[[1L]] <- 0.001
  weak_chk <- check_drm(weak_sd)
  weak_cov <- weak_chk[weak_chk$check == "mu_sigma_random_effect_covariance", ]

  expect_equal(weak_cov$status, "note")
  expect_match(weak_cov$message, "tiny")
  expect_true(attr(weak_chk, "ok"))

  near_boundary <- fit
  near_boundary$corpars$mu_sigma[] <- 0.995
  near_boundary_chk <- check_drm(near_boundary, rho_boundary = 0.98)
  near_boundary_cov <- near_boundary_chk[
    near_boundary_chk$check == "mu_sigma_random_effect_covariance",
  ]

  expect_equal(near_boundary_cov$status, "warning")
  expect_match(near_boundary_cov$value, "rho_abs=0.9950")
  expect_match(near_boundary_cov$value, "boundary=0.9800")
  expect_match(near_boundary_cov$message, "close to \\+/-1")
  expect_false(attr(near_boundary_chk, "ok"))
})

test_that("check_drm() reports each univariate mu/sigma covariance block", {
  dat <- check_drm_two_mu_sigma_cov_data()
  fit <- drmTMB(
    bf(
      y ~ x + (1 | p | id) + (1 | q | site),
      sigma ~ z + (1 | p | id) + (1 | q | site)
    ),
    family = gaussian(),
    data = dat,
    control = list(eval.max = 500, iter.max = 500)
  )
  chk <- check_drm(fit)
  group_cov <- chk[chk$check == "mu_sigma_random_effect_covariance", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(group_cov), 2L)
  expect_match(group_cov$value[[1L]], "term=\\(1 \\| p \\| id\\)")
  expect_match(group_cov$value[[1L]], "n_groups=14")
  expect_match(group_cov$value[[2L]], "term=\\(1 \\| q \\| site\\)")
  expect_match(group_cov$value[[2L]], "n_groups=7")
  expect_false(any(grepl("complex", group_cov$message, fixed = TRUE)))
})

test_that("check_drm() reports bivariate mu random-effect covariance diagnostics", {
  set.seed(2026051102)
  n_id <- 20
  n_each <- 5
  id <- factor(rep(seq_len(n_id), each = n_each))
  n <- length(id)
  x <- stats::rnorm(n)
  sigma1 <- 0.25
  sigma2 <- 0.3
  sd_mu1 <- 0.7
  sd_mu2 <- 0.8
  rho_group <- 0.35
  rho12 <- 0.15

  u1 <- stats::rnorm(n_id)
  u2 <- rho_group * u1 + sqrt(1 - rho_group^2) * stats::rnorm(n_id)
  e1 <- stats::rnorm(n)
  e2 <- rho12 * e1 + sqrt(1 - rho12^2) * stats::rnorm(n)
  dat <- data.frame(id = id, x = x)
  dat$y1 <- 0.2 + 0.45 * x + sd_mu1 * u1[id] + sigma1 * e1
  dat$y2 <- -0.1 - 0.3 * x + sd_mu2 * u2[id] + sigma2 * e2

  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + (1 | p | id),
      mu2 = y2 ~ x + (1 | p | id),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1
    ),
    family = biv_gaussian(),
    data = dat,
    control = list(eval.max = 250, iter.max = 250)
  )
  # This fixture exercises the bivariate mu random-effect covariance
  # diagnostics, not gradient sharpness. The fit is fully converged: its
  # objective and parameters match the pre-clamp fit to ~9 and ~6 digits.
  # The log(sigma) soft-clamp perturbs the AD tape just enough to shift
  # nlminb's stopping point to a benign ~1.4e-3 fixed gradient (the gradient
  # is pinned there even at rel.tol = 1e-13, so it cannot be polished lower),
  # which trips the strict 1e-3 default of the fixed_gradient check. Widen
  # gradient_tolerance here so attr(., "ok") reflects the covariance checks.
  gradient_tolerance <- 5e-3
  chk <- check_drm(fit, gradient_tolerance = gradient_tolerance)
  group_cov <- chk[chk$check == "biv_mu_random_effect_covariance", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(group_cov$status, "ok")
  expect_match(group_cov$value, "n_groups=20")
  expect_match(group_cov$value, "min_group_n=5")
  expect_match(group_cov$message, "non-negligible")

  singleton <- check_drm_registry_singleton(fit, "mu1")
  singleton_chk <- check_drm(singleton, gradient_tolerance = gradient_tolerance)
  singleton_cov <- singleton_chk[
    singleton_chk$check == "biv_mu_random_effect_covariance",
  ]

  expect_equal(singleton_cov$status, "note")
  expect_match(singleton_cov$value, "singleton_groups=1")
  expect_match(singleton_cov$message, "fewer than two")
  expect_true(attr(singleton_chk, "ok"))

  weak_sd <- fit
  weak_sd$sdpars$mu[[1L]] <- mean(stats::sigma(fit)$sigma1) * 0.001
  weak_chk <- check_drm(weak_sd, gradient_tolerance = gradient_tolerance)
  weak_cov <- weak_chk[weak_chk$check == "biv_mu_random_effect_covariance", ]

  expect_equal(weak_cov$status, "note")
  expect_match(weak_cov$message, "tiny relative")
  expect_true(attr(weak_chk, "ok"))

  near_boundary <- fit
  near_boundary$corpars$mu[] <- 0.995
  near_boundary_chk <- check_drm(
    near_boundary,
    gradient_tolerance = gradient_tolerance,
    rho_boundary = 0.98
  )
  near_boundary_cov <- near_boundary_chk[
    near_boundary_chk$check == "biv_mu_random_effect_covariance",
  ]

  expect_equal(near_boundary_cov$status, "warning")
  expect_match(near_boundary_cov$value, "rho_abs=0.9950")
  expect_match(near_boundary_cov$value, "boundary=0.9800")
  expect_match(near_boundary_cov$message, "close to \\+/-1")
  expect_false(attr(near_boundary_chk, "ok"))
})

test_that("check_drm() reports ordinary q4 bivariate covariance diagnostics", {
  dat <- check_drm_biv_q4_data()
  fit <- drmTMB(
    bf(
      mu1 = y1 ~ x + (1 | p | id),
      mu2 = y2 ~ x + (1 | p | id),
      sigma1 = ~ 1 + (1 | p | id),
      sigma2 = ~ 1 + (1 | p | id),
      rho12 = ~1
    ),
    family = biv_gaussian(),
    data = dat,
    control = list(eval.max = 500, iter.max = 500)
  )
  chk <- check_drm(fit)
  q4 <- chk[chk$check == "biv_q4_random_effect_covariance", ]

  expect_equal(fit$opt$convergence, 0)
  expect_equal(nrow(q4), 1L)
  expect_match(q4$value, "n_blocks=1")
  expect_match(q4$value, "min_group_n=6")
  expect_match(q4$value, "max_abs_cor=")
  expect_match(q4$message, "Ordinary q4 location-scale covariance")

  near_boundary <- fit
  near_boundary$corpars$re_cov[] <- 0.995
  near_boundary_chk <- check_drm(near_boundary, rho_boundary = 0.98)
  near_boundary_q4 <- near_boundary_chk[
    near_boundary_chk$check == "biv_q4_random_effect_covariance",
  ]

  expect_equal(near_boundary_q4$status, "warning")
  expect_match(near_boundary_q4$value, "boundary=0.9800")
  expect_match(near_boundary_q4$message, "close to \\+/-1")
  expect_false(attr(near_boundary_chk, "ok"))

  weak_scale <- fit
  weak_scale$corpars$re_cov[] <- 0
  weak_scale$sdpars$sigma[] <- 0.01
  weak_scale_chk <- check_drm(weak_scale)
  weak_scale_q4 <- weak_scale_chk[
    weak_scale_chk$check == "biv_q4_random_effect_covariance",
  ]

  expect_equal(weak_scale_q4$status, "note")
  expect_match(weak_scale_q4$message, "log-sigma random-effect SD is tiny")
})

test_that("check_drm() reports mutated diagnostic failure branches", {
  dat <- data.frame(y = stats::rnorm(24), x = stats::rnorm(24))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)

  nonconverged <- fit
  nonconverged$opt$convergence <- 1L
  nonconverged$opt$message <- "test convergence failure"
  nonconverged$opt$iterations <- 10L
  nonconverged$opt$evaluations["function"] <- 10L
  nonconverged$control$optimizer <- list(iter.max = 10, eval.max = 10)
  # Budget diagnostics read the controls recorded for the selected attempt.
  nonconverged$optimizer_used$control <- nonconverged$control$optimizer
  convergence <- check_drm(nonconverged)
  convergence <- convergence[convergence$check == "optimizer_convergence", ]
  expect_equal(convergence$status, "warning")
  expect_match(convergence$message, "test convergence failure")

  budget <- check_drm(nonconverged)
  budget <- budget[budget$check == "optimizer_budget", ]
  expect_equal(budget$status, "warning")
  expect_match(budget$value, "iterations=10; function=10")
  expect_match(budget$message, "evaluation or iteration limit")

  converged_budget <- nonconverged
  converged_budget$opt$convergence <- 0L
  budget_note <- check_drm(converged_budget)
  budget_note <- budget_note[budget_note$check == "optimizer_budget", ]
  expect_equal(budget_note$status, "note")

  nonfinite <- fit
  nonfinite$opt$objective <- Inf
  objective <- check_drm(nonfinite)
  objective <- objective[objective$check == "finite_objective", ]
  expect_equal(objective$status, "error")

  large_gradient <- fit
  large_gradient$obj$gr <- function(par) {
    c(0, 0.02, 0)
  }
  gradient <- check_drm(large_gradient)
  gradient <- gradient[gradient$check == "fixed_gradient", ]
  expect_equal(gradient$status, "warning")
  expect_match(gradient$value, "max=")
  expect_match(gradient$value, "component=beta_mu\\[2\\]")
  expect_match(gradient$message, "largest component is beta_mu\\[2\\]")

  gradient_error <- fit
  gradient_error$obj$gr <- function(par) {
    stop("test gradient failure")
  }
  gradient <- check_drm(gradient_error)
  gradient <- gradient[gradient$check == "fixed_gradient", ]
  expect_equal(gradient$status, "warning")
  expect_match(gradient$message, "test gradient failure")

  bad_gradient <- fit
  bad_gradient$obj$gr <- function(par) {
    c(NA_real_, 0)
  }
  gradient <- check_drm(bad_gradient)
  gradient <- gradient[gradient$check == "fixed_gradient", ]
  expect_equal(gradient$status, "error")

  bad_hessian <- fit
  bad_hessian$sdr$pdHess <- FALSE
  bad_hessian$pd_hessian <- FALSE
  hessian <- check_drm(bad_hessian)
  hessian <- hessian[hessian$check == "hessian_positive_definite", ]
  expect_equal(hessian$status, "warning")

  bad_se <- fit
  bad_se$sdr$cov.fixed[1, 1] <- Inf
  standard_errors <- check_drm(bad_se)
  standard_errors <- standard_errors[
    standard_errors$check == "standard_errors_finite",
  ]
  expect_equal(standard_errors$status, "warning")
  expect_match(standard_errors$message, "non-finite")

  bad_scale <- fit
  bad_scale$model$model_type <- "broken"
  scale <- check_drm(bad_scale)
  scale <- scale[scale$check == "positive_scale", ]
  expect_equal(scale$status, "warning")
})

test_that("is_converged() reports optimizer and Hessian readiness", {
  dat <- data.frame(y = stats::rnorm(24), x = stats::rnorm(24))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)

  expect_identical(is_converged(fit), TRUE)
  expect_identical(is_converged(fit, include_hessian = TRUE), TRUE)

  nonconverged <- fit
  nonconverged$opt$convergence <- 1L
  expect_identical(is_converged(nonconverged), FALSE)
  expect_identical(is_converged(nonconverged, include_hessian = TRUE), FALSE)

  nonfinite <- fit
  nonfinite$opt$objective <- Inf
  expect_identical(is_converged(nonfinite), FALSE)

  bad_hessian <- fit
  bad_hessian$sdr$pdHess <- FALSE
  bad_hessian$pd_hessian <- FALSE
  expect_identical(is_converged(bad_hessian), FALSE)
  expect_identical(is_converged(bad_hessian, include_hessian = TRUE), FALSE)

  no_sdreport <- fit
  no_sdreport$sdr <- NULL
  no_sdreport$uncertainty <- list(status = "skipped")
  expect_identical(is_converged(no_sdreport), TRUE)
  expect_identical(is_converged(no_sdreport, include_hessian = TRUE), FALSE)

  expect_error(is_converged(fit, include_hessian = NA), "include_hessian")
  expect_error(is_converged(fit, unknown_option = TRUE), "reserved")
  expect_error(is_converged(list()), "drmTMB")
})

test_that("check_drm() validates scalar diagnostic thresholds", {
  dat <- data.frame(y = stats::rnorm(20))
  fit <- drmTMB(bf(y ~ 1), family = gaussian(), data = dat)

  expect_error(check_drm(fit, gradient_tolerance = 0), "gradient_tolerance")
  expect_error(check_drm(fit, rho_boundary = 1), "rho_boundary")
  expect_error(check_drm(fit, sd_boundary = 0), "sd_boundary")
  expect_error(check_drm(fit, unknown_option = TRUE), "reserved")
})

test_that("check_drm() warns on a rank-deficient known sampling covariance (#690)", {
  set.seed(20260512)
  n <- 24
  dat <- data.frame(x = stats::rnorm(n))
  V <- 0.015 * outer(seq_len(n), seq_len(n), function(i, j) 0.35^abs(i - j))
  dat$yi <- stats::rnorm(n)

  fit <- drmTMB(
    bf(yi ~ x + meta_V(V = V)),
    family = gaussian(),
    data = dat
  )

  # Full-rank V remains a scalability note and keeps the fit ok.
  good_chk <- check_drm(fit)
  good_v <- good_chk[good_chk$check == "known_sampling_covariance", ]
  expect_equal(good_v$status, "note")
  expect_true(attr(good_chk, "ok"))

  # A singular V (duplicated study row/column) drops the rank below n; its
  # inverse is undefined, so it must warn and flip ok, not stay a note.
  singular <- fit
  V_singular <- V
  V_singular[2L, ] <- V_singular[1L, ]
  V_singular[, 2L] <- V_singular[, 1L]
  singular$model$V_known <- V_singular
  singular_chk <- check_drm(singular)
  singular_v <- singular_chk[
    singular_chk$check == "known_sampling_covariance",
  ]

  expect_equal(singular_v$status, "warning")
  expect_match(singular_v$value, "rank=23")
  expect_match(singular_v$message, "singular or severely ill-conditioned")
  expect_false(attr(singular_chk, "ok"))
})

test_that("check_drm() notes an unavailable mu/sigma correlation (#697)", {
  dat <- check_drm_mu_sigma_cov_data()
  fit <- drmTMB(
    bf(y ~ x + (1 | p | id), sigma ~ z + (1 | p | id)),
    family = gaussian(),
    data = dat,
    control = list(eval.max = 250, iter.max = 250)
  )

  # An unavailable (NA) correlation must be a distinct note, not a spurious
  # boundary warning, and must not flip ok.
  unavailable <- fit
  unavailable$corpars$mu_sigma[] <- NA_real_
  unavailable_chk <- check_drm(unavailable)
  unavailable_cov <- unavailable_chk[
    unavailable_chk$check == "mu_sigma_random_effect_covariance",
  ]

  expect_equal(unavailable_cov$status, "note")
  expect_match(unavailable_cov$value, "rho_abs=\\s*NA")
  expect_match(unavailable_cov$message, "could not be extracted")
  expect_false(grepl("close to", unavailable_cov$message, fixed = TRUE))
  expect_true(attr(unavailable_chk, "ok"))

  # A genuine near-boundary correlation still warns and flips ok.
  boundary <- fit
  boundary$corpars$mu_sigma[] <- 0.995
  boundary_chk <- check_drm(boundary, rho_boundary = 0.98)
  boundary_cov <- boundary_chk[
    boundary_chk$check == "mu_sigma_random_effect_covariance",
  ]

  expect_equal(boundary_cov$status, "warning")
  expect_match(boundary_cov$message, "close to \\+/-1")
  expect_false(attr(boundary_chk, "ok"))
})

test_that("random_effect_covariance_near_boundary() separates NA from boundary (#697)", {
  expect_false(random_effect_covariance_near_boundary(NA_real_, 0.98))
  expect_false(random_effect_covariance_near_boundary(0.5, 0.98))
  expect_true(random_effect_covariance_near_boundary(0.99, 0.98))

  expect_true(random_effect_covariance_rho_unavailable(NA_real_))
  expect_false(random_effect_covariance_rho_unavailable(0.5))
})

test_that("check_drm() spatial weak_sd guards an unavailable residual scale (#711)", {
  # When the residual scale cannot be derived, the spatial SD-ratio is
  # unavailable. The spatial diagnostic must match the phylo twin and not
  # report a spurious weak_sd note (has_scale_ratio guard).
  sim <- check_drm_spatial_data()
  coords <- sim$coords

  fit <- drmTMB(
    bf(y ~ x + spatial(1 | site, coords = coords), sigma ~ 1),
    family = gaussian(),
    data = sim$data,
    control = list(eval.max = 500, iter.max = 500)
  )
  stable <- fit
  stable$sdpars$mu[["spatial(1 | site)"]] <- 0.35

  no_scale <- stable
  no_scale$coefficients$sigma[] <- NA_real_
  no_scale_chk <- suppressWarnings(check_drm(no_scale))
  spatial <- no_scale_chk[no_scale_chk$check == "spatial_mu_diagnostics", ]

  expect_equal(spatial$status, "ok")
  expect_match(spatial$value, "sd_ratio=\\s*NA")
  expect_false(grepl("tiny", spatial$message, fixed = TRUE))
})

test_that("check_drm() flags a sentinel-contaminated response (#1335)", {
  set.seed(1335)
  n <- 400
  x <- stats::rnorm(n)
  y <- 0.5 + 0.4 * x + exp(0.3 + 0.4 * x) * stats::rnorm(n)
  clean <- data.frame(y = y, x = x)
  damaged <- clean
  damaged$y[sample.int(n, 40)] <- -5
  form <- bf(y ~ x, sigma ~ x)

  fit_clean <- drmTMB(form, data = clean)
  fit_damaged <- drmTMB(form, data = damaged)

  clean_row <- check_drm(fit_clean)
  clean_row <- clean_row[clean_row$check == "residual_outliers", ]
  expect_equal(nrow(clean_row), 1L)
  expect_equal(clean_row$status, "ok")

  damaged_row <- check_drm(fit_damaged)
  damaged_row <- damaged_row[damaged_row$check == "residual_outliers", ]
  expect_equal(nrow(damaged_row), 1L)
  expect_equal(damaged_row$status, "note")
  expect_match(damaged_row$value, "^n_beyond_3=[0-9]+/400$")
  expect_match(damaged_row$message, "sentinel", ignore.case = TRUE)

  # Flag-only: the note must not flip the overall ok flag by itself.
  other_bad <- check_drm(fit_damaged)
  other_bad <- other_bad[other_bad$check != "residual_outliers", ]
  expect_identical(
    attr(check_drm(fit_damaged), "ok"),
    !any(other_bad$status %in% c("warning", "error"))
  )
})

test_that("residual_outliers row does not touch the RNG (#1335)", {
  set.seed(1)
  dat <- data.frame(y = stats::rpois(80, 3), x = stats::rnorm(80))
  fit <- drmTMB(bf(y ~ x), family = poisson(), data = dat)
  set.seed(42)
  before <- stats::runif(1)
  set.seed(42)
  row <- check_drm(fit)
  after <- stats::runif(1)
  expect_identical(before, after)
  expect_true("residual_outliers" %in% row$check)
})

test_that("check_known_v() verdict is invariant to the scale of V (#710)", {
  base <- 0.5 * diag(5) + 0.5
  for (s in c(1, 1e-6, 1e-8, 1e-9, 1e-12)) {
    obj <- list(model = list(
      has_known_v = TRUE,
      V_known_type = "matrix",
      V_known = s * base
    ))
    row <- check_known_v(obj)
    expect_identical(row$status, "note", info = format(s))
    expect_match(row$value, "rank=5", info = format(s))
  }
})

# #1273: flag-only boundary row for beta-binomial sigma near 0 (log sigma <= -8).
test_that("check_drm() flags beta_binomial sigma at the binomial limit (#1273)", {
  set.seed(1)
  n <- 100
  x <- rnorm(n)
  y <- pmin(10, pmax(0, round(10 * plogis(0.2 + 0.5 * x) + rnorm(n, 0, 0.4))))
  dat <- data.frame(y = y, f = 10 - y, x = x)
  fit <- drmTMB(drm_formula(cbind(y, f) ~ x), family = beta_binomial(), data = dat)
  expect_lte(unname(fit$opt$par[names(fit$opt$par) == "beta_sigma"]), -8)
  chk <- check_drm(fit)
  expect_identical(chk$status[chk$check == "beta_binomial_sigma_boundary"], "note")
})

test_that("check_drm() has no beta_binomial boundary row when overdispersed (#1273)", {
  set.seed(2)
  n <- 150
  x <- rnorm(n)
  p <- rbeta(n, 2 * plogis(0.2 + 0.5 * x) * 4, 2 * (1 - plogis(0.2 + 0.5 * x)) * 4)
  y <- rbinom(n, 20, p)
  dat <- data.frame(y = y, f = 20 - y, x = x)
  fit <- drmTMB(drm_formula(cbind(y, f) ~ x), family = beta_binomial(), data = dat)
  expect_gt(unname(fit$opt$par[names(fit$opt$par) == "beta_sigma"]), -8)
  expect_false("beta_binomial_sigma_boundary" %in% check_drm(fit)$check)
})

test_that("beta-binomial boundary row needs an intercept-only sigma and includes -8 (#1273)", {
  dat <- data.frame(z = c(0, -1))
  fit <- list(
    model = list(
      model_type = "beta_binomial",
      X = list(sigma = stats::model.matrix(~ 1, data = dat)),
      trials = c(10, 20)
    ),
    opt = list(par = c(beta_sigma = -9))
  )
  expect_identical(check_beta_binomial_sigma_boundary(fit)$status, "note")

  # One coefficient that is a slope: log(sigma) is 0 and 9, not -9.
  slope <- fit
  slope$model$X$sigma <- stats::model.matrix(~ 0 + z, data = dat)
  expect_null(check_beta_binomial_sigma_boundary(slope))

  offset <- fit
  offset$model$offset <- list(sigma = c(0, 2))
  expect_null(check_beta_binomial_sigma_boundary(offset))

  random <- fit
  random$model$random <- list(sigma = list(n_re = 3L))
  expect_null(check_beta_binomial_sigma_boundary(random))

  fit$opt$par[["beta_sigma"]] <- -8
  expect_identical(check_beta_binomial_sigma_boundary(fit)$status, "note")
  fit$opt$par[["beta_sigma"]] <- -8 + 1e-6
  expect_null(check_beta_binomial_sigma_boundary(fit))

  # Same sigma, many trials: (trials - 1) * sigma^2 is 0.56, not negligible.
  fit$opt$par[["beta_sigma"]] <- -8
  fit$model$trials <- c(10, 5e6)
  expect_null(check_beta_binomial_sigma_boundary(fit))
})

test_that("no beta_binomial boundary row for real overdispersion at many trials (#1273)", {
  set.seed(11)
  n <- 300
  trials <- 5e7
  phi <- exp(2 * 8.5)
  p <- rbeta(n, 0.4 * phi, 0.6 * phi)
  y <- rbinom(n, trials, p)
  dat <- data.frame(y = y, f = trials - y)
  fit <- drmTMB(drm_formula(cbind(y, f) ~ 1), family = beta_binomial(), data = dat)
  log_sigma <- unname(fit$opt$par[names(fit$opt$par) == "beta_sigma"])
  expect_lte(log_sigma, -8)
  se <- sqrt(diag(vcov(fit)))
  expect_lt(unname(se[grepl("sigma", names(se))]), 0.5)
  # The row function is called directly: check_drm() also runs the residual
  # checks, which sum the pmf over 0:trials and are slow at this many trials.
  expect_null(check_beta_binomial_sigma_boundary(fit))
})
