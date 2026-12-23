test_that("spatial parser records a mesh object but fitting remains a bounded route", {
  parsed <- drmTMB:::parse_structured_marker_call(
    quote(spatial(1 | site, mesh = mesh)), "spatial", "mu"
  )
  expect_identical(parsed$type, "spatial")
  expect_identical(parsed$structure, "mesh")
  expect_identical(parsed$object, "mesh")

  expect_error(
    drmTMB:::parse_structured_marker_call(
      quote(spatial(1 | site, coords = coords, mesh = mesh)), "spatial", "mu"
    ),
    "exactly one"
  )
})

test_that("mesh syntax remains rejected outside the Gaussian mu intercept slice", {
  dat <- data.frame(y = c(0, 1, 2), site = c("a", "b", "c"))
  mesh <- structure(list(), class = "drmTMBmesh")
  expect_error(
    drmTMB(bf(y ~ spatial(1 + y | site, mesh = mesh)), gaussian(), dat),
    "intercept"
  )
  expect_error(
    drmTMB(bf(y ~ 1, sigma ~ spatial(1 | site, mesh = mesh)), gaussian(), dat),
    "mesh"
  )
})

test_that("fixed-kappa mesh Gaussian fits use the projection field and public extractors", {
  skip_if_not_installed("sf")
  skip_if_not_installed("fmesher")
  dat <- data.frame(
    y = c(1.1, 1.7, 2.4, 2.0),
    lon = c(-123.10, -123.05, -123.00, -123.07),
    lat = c(49.20, 49.23, 49.21, 49.25),
    site = letters[1:4]
  )
  xy <- spatial_coords(dat, lon, lat, crs_out = 32610)
  mesh <- make_mesh(xy, kappa = 1 / 10000)
  fit <- drmTMB(
    bf(y ~ spatial(1 | site, mesh = mesh), sigma ~ 1),
    family = gaussian(), data = dat,
    control = drm_control(se = FALSE)
  )
  fixed_gradient <- fit$obj$gr(fit$opt$par)

  expect_true(isTRUE(fit$model$structured$mesh_spatial_mu$has))
  expect_true(all(is.finite(fixed_gradient)))
  expect_lt(max(abs(fixed_gradient)), 1e-3)
  expect_equal(nrow(fit$model$structured$mesh_spatial_mu$projection), nrow(dat))
  expect_true("spatial(1 | site)" %in% names(fit$sdpars$mu))
  expect_named(fit$random_effects, "spatial_mu")
  expect_length(fit$random_effects$spatial_mu$projected, nrow(dat))
  expect_identical(fit$random_effects$spatial_mu$kappa_fixed, 1 / 10000)
  expect_length(ranef(fit, "spatial_mu")$projected, nrow(dat))
  mesh_check <- check_drm(fit)
  mesh_check <- mesh_check[mesh_check$check == "mesh_spatial_mu_diagnostics", , drop = FALSE]
  expect_equal(nrow(mesh_check), 1L)
  expect_match(mesh_check$value, "kappa_fixed=")
  expect_match(mesh_check$message, "point-recovery evidence only")
  expect_match(mesh_check$message, "n=128 and n=256")
  target <- profile_targets(fit)
  target <- target[target$parm == "sd:mu:spatial(1 | site)", , drop = FALSE]
  expect_identical(target$tmb_parameter, "log_sd_phylo2")
  expect_false(target$profile_ready)
  expect_identical(target$profile_note, "mesh_field_scale_intervals_unvalidated")

  latent <- fit$random_effects$spatial_mu$latent
  Q <- fit$model$structured$mesh_spatial_mu$precision$precision
  A <- fit$model$structured$mesh_spatial_mu$projection
  report <- fit$obj$report()
  expect_equal(
    as.numeric(A %*% latent), as.numeric(report$mesh_effect), tolerance = 1e-10
  )
  # Gaussian integration gives an independent dense marginal likelihood:
  # y ~ N(X beta, sigma^2 I + s^2 A Q^-1 A').  This does not reuse TMB's
  # random-effect objective or its sparse factorization.
  field_scale <- fit$sdpars$mu[["spatial(1 | site)"]]
  residual_sd <- exp(unname(fit$coefficients$sigma[["(Intercept)"]]))
  marginal_cov <- residual_sd^2 * diag(nrow(A)) +
    field_scale^2 * as.matrix(A) %*% solve(as.matrix(Q), t(as.matrix(A)))
  residual <- dat$y - unname(fit$coefficients$mu[["(Intercept)"]])
  dense_nll <- 0.5 * (
    length(residual) * log(2 * pi) +
      as.numeric(determinant(marginal_cov, logarithm = TRUE)$modulus) +
      drop(crossprod(residual, solve(marginal_cov, residual)))
  )
  expect_equal(fit$opt$objective, dense_nll, tolerance = 1e-7)
  expect_error(
    drmTMB(
      bf(y ~ spatial(1 | site, mesh = mesh), sigma ~ 1),
      family = gaussian(), data = dat, REML = TRUE
    ),
    "REML = FALSE"
  )
  expect_error(
    drmTMB(
      bf(y ~ spatial(1 | site, mesh = mesh)),
      family = poisson(), data = dat
    ),
    "Gaussian"
  )
  expect_error(
    drmTMB(
      bf(y ~ spatial(1 | p | site, mesh = mesh), sigma ~ 1),
      family = gaussian(), data = dat
    ),
    "unlabelled"
  )
  expect_error(
    drmTMB(
      bf(y ~ spatial(1 | site, mesh = mesh, coords = xy), sigma ~ 1),
      family = gaussian(), data = dat
    ),
    "exactly one"
  )
  expect_error(
    drmTMB(
      bf(y ~ spatial(1 | missing_site, mesh = mesh), sigma ~ 1),
      family = gaussian(), data = dat
    ),
    "grouping variable.*missing_site.*not found"
  )
  missing_dat <- dat
  missing_dat$y[1] <- NA_real_
  expect_error(
    drmTMB(
      bf(y ~ spatial(1 | site, mesh = mesh), sigma ~ 1),
      family = gaussian(), data = missing_dat,
      missing = miss_control(response = "include")
    ),
    "missing-data"
  )
})

test_that("native normalized mesh GMRF matches the manual density and gradients", {
  skip_if_not_installed("sf")
  skip_if_not_installed("fmesher")
  dat <- data.frame(
    y = c(1.1, 1.7, 2.4, 2.0),
    lon = c(-123.10, -123.05, -123.00, -123.07),
    lat = c(49.20, 49.23, 49.21, 49.25),
    site = letters[1:4]
  )
  xy <- spatial_coords(dat, lon, lat, crs_out = 32610)
  mesh <- make_mesh(xy, kappa = 1 / 10000)
  fit <- drmTMB(
    bf(y ~ spatial(1 | site, mesh = mesh), sigma ~ 1),
    family = gaussian(), data = dat,
    control = drm_control(se = FALSE)
  )

  parameters <- fit$obj$env$parList(fit$tmb_state$opt.par)
  joint <- TMB::MakeADFun(
    data = fit$obj$env$data,
    parameters = parameters,
    map = fit$obj$env$map,
    random = NULL,
    DLL = fit$obj$env$DLL,
    silent = TRUE
  )
  par <- joint$par
  u_index <- which(names(par) == "u_phylo2")
  log_s_index <- which(names(par) == "log_sd_phylo2")
  fitted_mesh <- fit$model$structured$mesh_spatial_mu
  Q <- as.matrix(fitted_mesh$precision$precision)
  A <- as.matrix(fitted_mesh$projection)
  m <- nrow(Q)
  z <- sin(seq_len(m)) + seq_len(m) / (10 * m)
  omega <- 1e-4 * as.vector(backsolve(chol(Q), z))
  beta <- 1.3
  residual_sd <- 0.4
  par[names(par) == "beta_mu"] <- beta
  par[names(par) == "beta_sigma"] <- log(residual_sd)
  par[u_index] <- omega
  log_det_Q <- as.numeric(determinant(Q, logarithm = TRUE)$modulus)
  eta <- beta + as.vector(A %*% omega)
  likelihood_nll <- -sum(stats::dnorm(dat$y, eta, residual_sd, log = TRUE))
  quadratic <- drop(crossprod(omega, Q %*% omega))

  for (log_s in log(c(5e-5, 1e-4, 4e-4))) {
    par[log_s_index] <- log_s
    scale_inv_sq <- exp(-2 * log_s)
    manual_prior <- 0.5 * (
      m * log(2 * pi) + 2 * m * log_s - log_det_Q +
        scale_inv_sq * quadratic
    )
    expect_equal(
      joint$fn(par), likelihood_nll + manual_prior,
      tolerance = 1e-8
    )

    gradient <- joint$gr(par)
    likelihood_gradient_u <- as.vector(
      crossprod(A, (eta - dat$y) / residual_sd^2)
    )
    expect_equal(
      unname(gradient[u_index]),
      likelihood_gradient_u + scale_inv_sq * as.vector(Q %*% omega),
      tolerance = 1e-7
    )
    expect_equal(
      unname(gradient[log_s_index]),
      m - scale_inv_sq * quadratic,
      tolerance = 1e-8
    )
    expect_true(all(is.finite(gradient[c(u_index, log_s_index)])))
  }
})

test_that("mesh projection follows retained model-row identifiers after permutation", {
  skip_if_not_installed("sf")
  skip_if_not_installed("fmesher")
  dat <- data.frame(
    y = c(1.1, 1.7, 2.4, 2.0, 1.5, 2.2, 1.9, 2.7),
    lon = c(-123.10, -123.05, -123.00, -123.07,
            -123.12, -123.02, -123.09, -122.98),
    lat = c(49.20, 49.23, 49.21, 49.25,
            49.27, 49.18, 49.16, 49.26),
    site = letters[1:8]
  )
  mesh <- make_mesh(spatial_coords(dat, lon, lat, crs_out = 32610), kappa = 1 / 10000)
  shuffled <- dat[c(8, 2, 5, 1, 7, 3, 6, 4), ]
  fit <- drmTMB(
    bf(y ~ spatial(1 | site, mesh = mesh), sigma ~ 1),
    family = gaussian(), data = shuffled
  )

  expect_identical(
    fit$model$structured$mesh_spatial_mu$observation_ids,
    rownames(shuffled)
  )
  expect_identical(names(fit$random_effects$spatial_mu$projected), rownames(shuffled))
})

test_that("fixed-kappa mesh smoke recovers an interior GMRF field scale", {
  skip_if_not_installed("sf")
  skip_if_not_installed("fmesher")
  set.seed(20260802)
  n_site <- 64L
  coords <- cbind(runif(n_site, 0, 100000), runif(n_site, 0, 100000))
  rownames(coords) <- as.character(seq_len(n_site))
  attr(coords, "crs") <- sf::st_crs(3857)
  class(coords) <- c("drmTMB_coords", class(coords))
  mesh <- make_mesh(
    coords, kappa = 1 / 20000,
    max.edge = c(12000, 25000), offset = c(10000, 20000),
    cutoff = 100, max.n = 160L
  )
  Q <- as.matrix(
    (1 / 20000)^4 * mesh$spde$c0 +
      2 * (1 / 20000)^2 * mesh$spde$g1 + mesh$spde$g2
  )
  field_scale <- 1e-4
  omega <- field_scale * as.vector(backsolve(chol(Q), rnorm(ncol(Q))))
  dat <- data.frame(
    y = 1.2 + as.vector(mesh$A_st %*% omega) + rnorm(n_site, sd = 0.25),
    site = paste0("obs", seq_len(n_site))
  )
  fit <- drmTMB(
    bf(y ~ spatial(1 | site, mesh = mesh), sigma ~ 1),
    family = gaussian(), data = dat
  )
  estimate <- fit$sdpars$mu[["spatial(1 | site)"]]

  expect_true(isTRUE(fit$sdr$pdHess))
  expect_gt(estimate, 1e-6)
  expect_lt(estimate, 4e-4)
})

test_that("mesh field-scale start calibration bounds projection solves", {
  Q <- Matrix::Diagonal(4L)
  A <- Matrix::sparseMatrix(
    i = seq_len(80L), j = rep(seq_len(4L), length.out = 80L), x = 1,
    dims = c(80L, 4L)
  )
  mesh <- list(projection = A, precision = list(precision = Q))
  expect_equal(
    drmTMB:::mesh_spatial_field_scale_start(mesh, rep(c(0, 1), 40L)),
    0.25 * stats::sd(rep(c(0, 1), 40L)), tolerance = 1e-12
  )
})

test_that("predict(newdata) on a mesh fit says what a new site label gets", {
  skip_if_not_installed("sf")
  skip_if_not_installed("fmesher")
  dat <- data.frame(
    y = c(1.1, 1.7, 2.4, 2.0, 1.5, 1.9),
    x = c(0.1, 0.5, -0.3, 0.2, 0.9, -1),
    lon = c(-123.10, -123.05, -123.00, -123.07, -123.02, -123.08),
    lat = c(49.20, 49.23, 49.21, 49.25, 49.22, 49.24),
    site = letters[1:6]
  )
  xy <- spatial_coords(dat, lon, lat, crs_out = 32610)
  mesh <- make_mesh(xy, kappa = 1 / 10000)
  fit <- drmTMB(
    bf(y ~ x + spatial(1 | site, mesh = mesh), sigma ~ 1),
    family = gaussian(), data = dat,
    control = drm_control(se = FALSE, keep_data = FALSE)
  )
  expect_identical(fit$model$structured$mesh_spatial_mu$group_levels, letters[1:6])
  population <- predict(fit, newdata = data.frame(x = 0), dpar = "mu")
  # The field is indexed by mesh vertex, not by site: a new label is not an
  # unknown level, and it gets the fixed-effect value with a message.
  expect_message(
    new_site <- predict(
      fit, newdata = data.frame(x = 0, site = "zz"), dpar = "mu"
    ),
    regexp = "without the spatial field",
    class = "drmTMB_newdata_mesh_label_message"
  )
  expect_identical(new_site, population)
  expect_no_message(
    known <- predict(fit, newdata = data.frame(x = 0, site = "a"), dpar = "mu"),
    class = "drmTMB_newdata_mesh_label_message"
  )
  expect_identical(known, population)
  expect_no_message(
    predict(fit, newdata = data.frame(x = 0, site = "zz"), dpar = "sigma"),
    class = "drmTMB_newdata_mesh_label_message"
  )
})
