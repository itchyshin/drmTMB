# #1496: an nbinom2 fit in which one sigma group sits at the Poisson limit is
# a boundary fit that names the sigma coefficients the other rows do not
# determine, and their Wald intervals are flagged.

test_that("a Poisson-limit row needs a small sigma and a negligible excess (#1496)", {
  rows <- drmTMB:::drm_nb2_poisson_limit_rows
  expect_true(rows(-9, log(5)))
  # mu = 1e8 at log(sigma) = -9: sigma^2 * mu is 1.5, real overdispersion.
  expect_false(rows(-9, log(1e8)))
  expect_false(rows(-7.9, log(1e-3)))
  expect_identical(rows(c(-8, -8 + 1e-6, NA), rep(0, 3)), c(TRUE, FALSE, FALSE))
})

test_that("undetermined design columns are read from the null space (#1496)", {
  cols <- drmTMB:::drm_design_undetermined_columns
  g <- factor(rep(c("a", "b", "c"), each = 2))
  X <- stats::model.matrix(~g)
  expect_identical(unname(cols(X)), c(FALSE, FALSE, FALSE))
  expect_identical(unname(cols(X[g != "c", , drop = FALSE])), c(FALSE, FALSE, TRUE))
  X_sum <- stats::model.matrix(~g, contrasts.arg = list(g = "contr.sum"))
  expect_identical(
    unname(cols(X_sum[g != "c", , drop = FALSE])),
    c(TRUE, TRUE, TRUE)
  )
  expect_identical(unname(cols(X[0L, , drop = FALSE])), c(TRUE, TRUE, TRUE))
})

test_that("InsectSprays sigma ~ spray is boundary and names sigma:sprayE (#1496)", {
  d <- datasets::InsectSprays
  fit <- suppressWarnings(
    drmTMB(bf(count ~ spray, sigma ~ spray), family = nbinom2(), data = d)
  )
  info <- convergence_info(fit)
  expect_identical(info$convergence_status, "boundary")
  expect_identical(info$boundary_params$name, "sigma:sprayE")
  expect_identical(info$boundary_params$kind, "dispersion")
  expect_false(is_converged(fit))

  expect_warning(
    ci <- stats::confint(fit, method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  status <- stats::setNames(ci$conf.status, ci$parm)
  expect_identical(status[["fixef:sigma:sprayE"]], "wald_at_boundary")
  expect_true(all(status[names(status) != "fixef:sigma:sprayE"] == "wald"))
})

test_that("sum contrasts name every sigma coefficient (#1496)", {
  d <- datasets::InsectSprays
  stats::contrasts(d$spray) <- stats::contr.sum(6)
  fit <- suppressWarnings(
    drmTMB(bf(count ~ spray, sigma ~ spray), family = nbinom2(), data = d)
  )
  info <- convergence_info(fit)
  expect_identical(info$convergence_status, "boundary")
  expect_identical(
    info$boundary_params$name,
    paste0("sigma:", colnames(fit$model$X$sigma))
  )
  expect_true(all(info$boundary_params$kind == "dispersion"))
})

test_that("an overdispersed nbinom2 fit stays converged (#1496)", {
  set.seed(1496)
  dat <- data.frame(g = factor(rep(c("a", "b"), each = 200)))
  dat$y <- stats::rnbinom(400, mu = 1e4, size = exp(9))
  fit <- drmTMB(bf(y ~ g, sigma ~ g), family = nbinom2(), data = dat)
  expect_identical(convergence_status(fit), "converged")
  expect_equal(nrow(convergence_info(fit)$boundary_params), 0L)
})

test_that("a group of all zeros stays degenerate (#1496)", {
  set.seed(1496)
  dat <- data.frame(g = factor(rep(c("a", "b", "c"), each = 30)))
  dat$y <- stats::rnbinom(90, mu = 4, size = 2)
  dat$y[dat$g == "c"] <- 0
  fit <- suppressWarnings(
    drmTMB(bf(y ~ g, sigma ~ g), family = nbinom2(), data = dat)
  )
  expect_identical(convergence_status(fit), "degenerate")
  expect_equal(nrow(convergence_info(fit)$boundary_params), 0L)
})

test_that("the sigma ~ 1 coefficient row is flagged at the Poisson limit (#1496)", {
  # Underdispersed counts: the variance is below the mean.
  set.seed(1496)
  dat <- data.frame(y = stats::rbinom(200, size = 10, prob = 0.6))
  fit <- suppressWarnings(
    drmTMB(bf(y ~ 1, sigma ~ 1), family = nbinom2(), data = dat)
  )
  expect_identical(convergence_info(fit)$boundary_params$name, "sigma")
  ci <- NULL
  w <- testthat::capture_warnings(ci <- stats::confint(fit, method = "wald"))
  expect_true(any(grepl("fixef:sigma:(Intercept)", w, fixed = TRUE)))
  status <- stats::setNames(ci$conf.status, ci$parm)
  expect_identical(status[["fixef:sigma:(Intercept)"]], "wald_at_boundary")
  expect_identical(status[["fixef:mu:(Intercept)"]], "wald")
  expect_false(identical(status[["sigma"]], "wald_at_boundary"))

  # An overdispersed sigma ~ 1 fit keeps its ordinary label.
  dat$y <- stats::rnbinom(200, mu = 6, size = 2)
  fit <- drmTMB(bf(y ~ 1, sigma ~ 1), family = nbinom2(), data = dat)
  expect_no_warning(ci <- stats::confint(fit, method = "wald"))
  expect_true(all(ci$conf.status == "wald"))
})
