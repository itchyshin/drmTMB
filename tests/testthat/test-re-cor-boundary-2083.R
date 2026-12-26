# Issue #2083: a random-effect correlation in `fit$corpars` pegged at +/-1
# (|cor| >= 0.98, the DRModels.jl twin cut) must read "boundary", appear in
# convergence_info()$boundary_params with kind "re_cor", and make check_drm()
# report ok = FALSE through a `re_cor_boundary` row.

re_cor_2083_fit <- function(seed, n_groups = 30L, n_per = 12L, rho = 0.6) {
  set.seed(seed)
  g <- factor(rep(seq_len(n_groups), each = n_per))
  sd_u <- c(1, 0.7)
  z <- matrix(stats::rnorm(n_groups * 2L), ncol = 2L)
  u <- cbind(
    sd_u[[1L]] * z[, 1L],
    sd_u[[2L]] * (rho * z[, 1L] + sqrt(1 - rho^2) * z[, 2L])
  )
  x <- stats::rnorm(length(g))
  dat <- data.frame(
    y = u[g, 1L] + u[g, 2L] * x + stats::rnorm(length(g), sd = 0.5),
    x = x,
    g = g
  )
  drmTMB(bf(y ~ x + (1 + x | g), sigma ~ 1), data = dat)
}

re_cor_2083_set <- function(fit, value) {
  stopifnot(length(fit$corpars$mu) >= 1L)
  fit$corpars$mu[[1L]] <- value
  fit
}

test_that("RE correlation near +1 is a boundary fit (issue #2083, seed 2)", {
  fit <- re_cor_2083_fit(2L)
  expect_true(length(fit$corpars$mu) >= 1L)

  pegged <- re_cor_2083_set(fit, 0.99999999)
  expect_identical(convergence_status(pegged), "boundary")
  expect_false(is_converged(pegged))
  expect_false(converged(pegged))

  info <- convergence_info(pegged)
  expect_identical(info$convergence_status, "boundary")
  expect_named(info$boundary_params, c("name", "kind"))
  expect_true("re_cor" %in% info$boundary_params$kind)
  expect_true(
    names(pegged$corpars$mu)[[1L]] %in%
      info$boundary_params$name[info$boundary_params$kind == "re_cor"]
  )

  chk <- check_drm(pegged)
  expect_false(isTRUE(attr(chk, "ok")))
  expect_identical(chk$status[chk$check == "re_cor_boundary"], "warning")
  expect_identical(chk$status[chk$check == "convergence_status"], "warning")
})

test_that("RE correlation near -1 is a boundary fit", {
  fit <- re_cor_2083_fit(20830L)
  pegged <- re_cor_2083_set(fit, -0.99999999)
  expect_identical(convergence_status(pegged), "boundary")
  expect_false(is_converged(pegged))
  info <- convergence_info(pegged)
  expect_true("re_cor" %in% info$boundary_params$kind)
  chk <- check_drm(pegged)
  expect_false(isTRUE(attr(chk, "ok")))
  expect_identical(chk$status[chk$check == "re_cor_boundary"], "warning")

  # The cut is |cor| >= 0.98, inclusive; just inside it stays interior.
  expect_identical(
    convergence_status(re_cor_2083_set(fit, -0.98)),
    "boundary"
  )
  inside <- convergence_info(re_cor_2083_set(fit, -0.97))
  expect_false("re_cor" %in% inside$boundary_params$kind)
})

test_that("a strong interior RE correlation stays converged", {
  fit <- re_cor_2083_fit(20831L, rho = 0.6)
  expect_true(all(abs(fit$corpars$mu) < 0.98))
  expect_identical(convergence_status(fit), "converged")
  expect_true(is_converged(fit))
  info <- convergence_info(fit)
  expect_false("re_cor" %in% info$boundary_params$kind)
  chk <- check_drm(fit)
  expect_identical(chk$status[chk$check == "re_cor_boundary"], "ok")

  interior <- re_cor_2083_set(fit, 0.7)
  expect_identical(convergence_status(interior), "converged")
  expect_false("re_cor" %in% convergence_info(interior)$boundary_params$kind)
})
