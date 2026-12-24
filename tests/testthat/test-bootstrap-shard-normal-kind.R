# W7D-W17-F1: a retained-bootstrap replicate's simulated data must depend
# only on the shard seed and replicate index, not on the caller's
# normal.kind / sample.kind. The replicate stream pins both (R defaults), so
# a caller using Box-Muller normals gets the same replicate data.

test_that("replicate simulation ignores the caller's normal.kind", {
  set.seed(20261213)
  x <- stats::rnorm(30)
  dat <- data.frame(y = 0.2 + 0.5 * x + stats::rnorm(30, sd = 0.7), x = x)
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)

  saved_kind <- RNGkind()
  on.exit(RNGkind(saved_kind[[1L]], saved_kind[[2L]], saved_kind[[3L]]), add = TRUE)

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(1)
  ref <- drm_bootstrap_replicate_simulation(fit, 42L, 1L, NULL)

  RNGkind("Mersenne-Twister", "Box-Muller", "Rejection")
  set.seed(1)
  before <- get(".Random.seed", envir = globalenv())
  bm <- drm_bootstrap_replicate_simulation(fit, 42L, 1L, NULL)
  # The caller's stream is restored exactly.
  expect_identical(get(".Random.seed", envir = globalenv()), before)
  # The caller's kinds are still restored afterwards.
  expect_identical(RNGkind()[[2L]], "Box-Muller")
  expect_identical(bm, ref)

  # "Rounding" warns by design whenever it is selected or restored.
  suppressWarnings(RNGkind("Mersenne-Twister", "Inversion", "Rounding"))
  set.seed(1)
  rd <- suppressWarnings(drm_bootstrap_replicate_simulation(fit, 42L, 1L, NULL))
  expect_identical(RNGkind()[[3L]], "Rounding")
  expect_identical(rd, ref)
})
