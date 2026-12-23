# DRModels.jl #1689, reference revision 45c69da2da2190913d841ac37da3d7a3a238399e.
# tools/drmjl-parity/make-reference-jo-boot-surface.jl regenerates the reference.
# Both fits use the scorecard Gaussian location-scale ML model and data.

jo_boot_surface_fixture <- function(file) {
  utils::read.csv(testthat::test_path(
    "fixtures", "drmjl-parity", "reference-jo-boot-surface", file
  ))
}

jo_boot_surface_fit <- function() {
  dat <- jo_boot_surface_fixture("gaussian.csv")
  dat$f <- factor(dat$f, levels = c("a", "b"))
  stats::contrasts(dat$f) <- stats::contr.treatment(levels(dat$f), base = 1L)
  drmTMB(
    bf(y ~ x + f, sigma ~ z),
    family = gaussian(),
    data = dat,
    REML = FALSE,
    engine = "tmb",
    control = drm_control(keep_tmb_object = TRUE)
  )
}

test_that("Gaussian ML estimates match DRModels.jl bootstrap_summary point estimates", {
  fit <- jo_boot_surface_fit()
  expect_true(is_converged(fit))
  reference <- jo_boot_surface_fixture("bootstrap.csv")
  expect_identical(reference$parameter, c(rep("mu", 3), rep("sigma", 2)))
  expect_identical(reference$term, c("(Intercept)", "x", "f: b", "(Intercept)", "z"))
  terms <- sub("^f: b$", "fb", reference$term)
  targets <- paste("fixef", reference$parameter, terms, sep = ":")
  intervals <- confint(fit, parm = targets, method = "bootstrap", R = 10L, seed = 20261203L)
  expect_setequal(intervals$parm, targets)
  expect_identical(intervals$method, rep("bootstrap", length(targets)))
  expect_true(all(is.finite(intervals$lower) & is.finite(intervals$upper)))
  expect_true(all(intervals$lower < intervals$upper))

  coefficients <- fixef(fit)
  actual <- vapply(seq_along(terms), function(i) {
    coefficients[[reference$parameter[[i]]]][[terms[[i]]]]
  }, numeric(1))
  expect_true(all(is.finite(actual)))
  # The summary estimate comes from the original fit. Bootstrap SEs and
  # percentile limits depend on the draws and are outside this comparison.
  expect_lte(max(abs(actual - reference$estimate)), 1e-5)
})

test_that("objective_at profiles match the DRModels.jl two-coefficient surface", {
  fit <- jo_boot_surface_fit()
  expect_true(is_converged(fit))
  reference <- jo_boot_surface_fixture("surface.csv")
  expect_equal(nrow(reference), 9L)
  expect_equal(length(unique(reference$mu_intercept)), 3L)
  expect_equal(length(unique(reference$mu_x)), 3L)
  expect_identical(anyDuplicated(reference[c("mu_intercept", "mu_x")]), 0L)

  coefficients <- fixef(fit)
  nuisance <- c(
    "fixef:mu:fb" = unname(coefficients$mu[["fb"]]),
    "fixef:sigma:(Intercept)" = unname(coefficients$sigma[["(Intercept)"]]),
    "fixef:sigma:z" = unname(coefficients$sigma[["z"]])
  )
  profile_loglik <- vapply(seq_len(nrow(reference)), function(i) {
    axes <- list(
      "fixef:mu:(Intercept)" = reference$mu_intercept[[i]],
      "fixef:mu:x" = reference$mu_x[[i]]
    )
    profile <- stats::optim(
      nuisance,
      function(parameters) objective_at(fit, c(axes, as.list(parameters))),
      method = "BFGS",
      control = list(reltol = 1e-12, ndeps = rep(1e-5, length(nuisance)))
    )
    expect_identical(profile$convergence, 0L)
    -profile$value
  }, numeric(1))
  deviance <- 2 * (as.numeric(logLik(fit)) - profile_loglik)
  expect_true(all(is.finite(profile_loglik)))
  expect_lte(max(abs(profile_loglik - reference$profile_loglik)), 1e-6)
  expect_lte(max(abs(deviance - reference$deviance)), 1e-6)
})
