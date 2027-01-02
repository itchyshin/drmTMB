# itchyshin/DRModels.jl issue #1972. The bridge key `converged` is the public verdict
# (`is_converged()`), so it is FALSE for a Julia `boundary` or `degenerate` fit.
# The optimiser slot of the R fit must still say that the optimiser finished,
# and only a Julia `not_converged` (or a failed fit) may become optimiser code 1.

drm_opt_slot_result <- function(converged, status = NULL, fit_failed = NULL) {
  result <- list(converged = converged, iterations = 12L)
  if (!is.null(status)) result[["convergence_status"]] <- status
  if (!is.null(fit_failed)) result[["fit_failed"]] <- fit_failed
  result
}

# All-zero counts: the DRModels.jl test_poisson_mle_existence.jl r03 draw.
drm_opt_slot_allzero <- function() {
  data.frame(
    y = rep(0, 8),
    x = c(
      -0.0292785730789077, -2.07527755306188, -1.26224739973712,
      -0.135456173606004, -1.05584042635037, 0.218711141103825,
      0.915790979674801, 0.0391185640938337
    )
  )
}

test_that("a Julia boundary or degenerate verdict is not an optimiser failure", {
  for (status in c("boundary", "degenerate")) {
    slot <- drmTMB:::drm_julia_opt_slot(
      drm_opt_slot_result(FALSE, status)
    )
    expect_identical(slot$convergence, 0L, info = status)
    expect_false(slot$fit_failed, info = status)
    expect_match(slot$message, status, fixed = TRUE)
    expect_match(slot$message, "optimiser finished", fixed = TRUE)
  }
  # The healthy case keeps its message.
  ok <- drmTMB:::drm_julia_opt_slot(drm_opt_slot_result(TRUE, "converged"))
  expect_identical(ok$convergence, 0L)
  expect_match(ok$message, "converged, non-degenerate optimum", fixed = TRUE)
})

test_that("true optimiser failure keeps code 1", {
  # Julia's own failure verdict.
  slot <- drmTMB:::drm_julia_opt_slot(
    drm_opt_slot_result(FALSE, "not_converged")
  )
  expect_identical(slot$convergence, 1L)
  # A bridge that sends no status and converged = FALSE (an older DRModels.jl).
  slot <- drmTMB:::drm_julia_opt_slot(drm_opt_slot_result(FALSE))
  expect_identical(slot$convergence, 1L)
  # A failed fit wins over every status string.
  for (status in c("converged", "boundary", "degenerate")) {
    slot <- drmTMB:::drm_julia_opt_slot(
      drm_opt_slot_result(status == "converged", status, fit_failed = TRUE)
    )
    expect_identical(slot$convergence, 1L, info = status)
    expect_true(slot$fit_failed, info = status)
  }
})

test_that("the R verdict follows the Julia verdict for all four outcomes", {
  stub <- function(converged, status) {
    V <- diag(c(0.04, 0.01, 0.02))
    dimnames(V) <- rep(list(c("mu:(Intercept)", "mu:x", "sigma:(Intercept)")), 2L)
    bridge <- list(loglik = -12.3, converged = converged)
    bridge[["convergence_status"]] <- status
    structure(
      list(
        bridge = bridge,
        logLik = -12.3,
        vcov = V,
        sdpars = list(),
        opt = drmTMB:::drm_julia_opt_slot(drm_opt_slot_result(converged, status))
      ),
      class = "drmTMB_julia"
    )
  }
  expect_identical(convergence_status(stub(TRUE, "converged")), "converged")
  expect_identical(convergence_status(stub(FALSE, "boundary")), "boundary")
  expect_identical(convergence_status(stub(FALSE, "degenerate")), "degenerate")
  expect_identical(
    convergence_status(stub(FALSE, "not_converged")),
    "not_converged"
  )
  expect_false(is_converged(stub(FALSE, "boundary")))
  expect_false(is_converged(stub(FALSE, "degenerate")))
})

test_that("engine = 'julia' reports Julia's verdict, with the optimiser finished", {
  skip_on_cran()
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  drmTMB:::drm_julia_setup()

  # All-zero counts: Julia says degenerate, and `converged` is FALSE.
  allzero <- suppressWarnings(
    drmTMB(
      bf(y ~ x), family = poisson(), data = drm_opt_slot_allzero(),
      engine = "julia"
    )
  )
  expect_identical(allzero$bridge[["convergence_status"]], "degenerate")
  expect_false(allzero$bridge[["converged"]])
  expect_identical(as.integer(allzero$opt$convergence), 0L)
  expect_identical(convergence_status(allzero), "degenerate")

  # Residual correlation at the boundary: Julia says boundary.
  set.seed(20261018)
  n <- 200
  x <- rnorm(n)
  z1 <- rnorm(n)
  z2 <- 0.995 * z1 + sqrt(1 - 0.995^2) * rnorm(n)
  dat <- data.frame(y1 = 0.5 + 0.3 * x + z1, y2 = -0.2 + 0.1 * x + z2, x = x)
  boundary <- suppressWarnings(
    drmTMB(
      bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
      family = biv_gaussian(), data = dat, engine = "julia"
    )
  )
  expect_identical(boundary$bridge[["convergence_status"]], "boundary")
  expect_identical(as.integer(boundary$opt$convergence), 0L)
  expect_identical(convergence_status(boundary), "boundary")

  # A regular fit.
  set.seed(1)
  reg <- data.frame(x = rnorm(80))
  reg$y <- 1 + 0.5 * reg$x + rnorm(80)
  healthy <- drmTMB(bf(y ~ x, sigma ~ 1), data = reg, engine = "julia")
  expect_identical(healthy$bridge[["convergence_status"]], "converged")
  expect_true(healthy$bridge[["converged"]])
  expect_identical(as.integer(healthy$opt$convergence), 0L)
  expect_identical(convergence_status(healthy), "converged")
})
