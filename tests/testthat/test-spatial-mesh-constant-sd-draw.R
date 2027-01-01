# Regression tests for Gaussian mesh spatial marginal draw using the fitted
# constant spatial SD (refs DRModels.jl#2138, #968).

test_that("drm_mesh_spatial_mu_random_effect_draws() uses fitted constant spatial SD for Gaussian mesh fits", {
  # Build a minimal valid mesh precision + projection structure (no fmesher needed).
  Q <- Matrix::sparseMatrix(
    i = c(1L, 2L, 3L, 1L, 2L, 2L, 3L),
    j = c(1L, 2L, 3L, 2L, 1L, 3L, 2L),
    x = c(2.5, 3.0, 2.5, -0.4, -0.4, -0.4, -0.4),
    dims = c(3L, 3L)
  )
  Q <- Matrix::forceSymmetric(Q)
  A <- Matrix::sparseMatrix(
    i = c(1L, 1L, 2L, 2L, 3L, 4L, 4L),
    j = c(1L, 2L, 2L, 3L, 3L, 1L, 3L),
    x = c(0.6, 0.4, 0.5, 0.5, 1.0, 0.3, 0.7),
    dims = c(4L, 3L)
  )
  ch <- Matrix::expand(Matrix::Cholesky(Q, LDL = FALSE, perm = TRUE))
  sd_const <- 1.75
  val <- c(1, 1, 1, 1)

  mock_fit <- list(
    sdpars = list(mu = c("spatial(1 | site)" = sd_const)),
    model = list(
      model_type = "gaussian",
      structured = list(
        mesh_spatial_mu = list(
          has = TRUE,
          label = "spatial(1 | site)",
          n_re = 3L,
          projection = A,
          value = val,
          precision = list(precision = Q, cholesky = ch)
        )
      ),
      random_scale = list(phylo = list(n_models = 0L, dpars = character(0)))
    )
  )

  set.seed(20270101L)
  draw <- drmTMB:::drm_mesh_spatial_mu_random_effect_draws(mock_fit)
  expect_named(draw, "mu")
  expect_length(draw$mu, 4L)

  set.seed(20270101L)
  z <- stats::rnorm(3L)
  permuted <- as.numeric(Matrix::solve(Matrix::t(ch$L), z))
  latent <- as.numeric(Matrix::t(ch$P) %*% permuted)
  expected <- val * as.numeric(A %*% latent) * sd_const
  expect_equal(draw$mu, expected, tolerance = 1e-12)

  # Missing or non-positive constant spatial SD is refused cleanly.
  bad_fit <- mock_fit
  bad_fit$sdpars$mu <- numeric(0)
  expect_error(
    drmTMB:::drm_mesh_spatial_mu_random_effect_draws(bad_fit),
    "positive fitted constant spatial SD"
  )
})

test_that("simulate() on a fitted Gaussian mesh spatial model uses the fitted constant spatial SD", {
  skip_if_not_installed("sf")
  skip_if_not_installed("fmesher")
  dat <- data.frame(
    y = c(1.1, 1.7, 2.4, 2.0, 1.5, 2.2),
    lon = c(-123.10, -123.05, -123.00, -123.07, -123.02, -123.08),
    lat = c(49.20, 49.23, 49.21, 49.25, 49.22, 49.24),
    site = letters[1:6]
  )
  xy <- spatial_coords(dat, lon, lat, crs_out = 32610)
  mesh <- make_mesh(xy, kappa = 1 / 10000)
  fit <- drmTMB(
    bf(y ~ spatial(1 | site, mesh = mesh), sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  expect_true(isTRUE(fit$model$structured$mesh_spatial_mu$has))
  sd_const <- unname(fit$sdpars$mu[[fit$model$structured$mesh_spatial_mu$label]])
  expect_true(is.finite(sd_const) && sd_const > 0)

  set.seed(20270102L)
  draw <- drmTMB:::drm_ordinary_random_effect_draws(fit)$mu
  expect_length(draw, nrow(dat))
  expect_true(all(is.finite(draw)))

  sims <- simulate(fit, nsim = 2L, seed = 20270103L)
  expect_equal(nrow(sims), nrow(dat))
  expect_equal(ncol(sims), 2L)
  expect_true(all(is.finite(as.matrix(sims))))
})
