# Student nu -> 2 is the lower boundary of nu: the t variance diverges and the
# likelihood is flat in the nu coefficients (#2291).
student_nu_floor_data <- function() {
  i <- 1:120
  x <- sin(i)
  p <- ((49 * i) %% 120 + 0.5) / 120
  y <- 0.3 * x + stats::qt(p, df = 2.01)
  y[c(7, 79)] <- c(80, -80)
  data.frame(x, y)
}

test_that("a Student fit with nu at its floor of 2 is boundary", {
  dat <- student_nu_floor_data()
  fit <- suppressWarnings(drmTMB(
    bf(y ~ x),
    family = student(),
    data = dat,
    control = drm_control(se = FALSE)
  ))
  nu <- predict(fit, dpar = "nu")
  expect_true(all(nu > 2))
  expect_true(all(nu - 2 < 1e-6))
  expect_identical(convergence_status(fit), "boundary")
  expect_false(is_converged(fit))
  expect_identical(
    convergence_info(fit)$boundary_params,
    data.frame(name = "nu", kind = "finite_variance_boundary")
  )
})

test_that("a bivariate Student fit with nu at its floor is boundary", {
  dat <- student_nu_floor_data()
  dat$y2 <- dat$y[c(61:120, 1:60)]
  fit <- suppressWarnings(drmTMB(
    bf(
      mu1 = y ~ x, mu2 = y2 ~ x,
      sigma1 = ~1, sigma2 = ~1, nu = ~1, rho12 = ~1
    ),
    family = biv_student(),
    data = dat,
    control = drm_control(se = FALSE)
  ))
  expect_true(all(predict(fit, dpar = "nu") - 2 < 1e-6))
  expect_identical(convergence_status(fit), "boundary")
  expect_false(is_converged(fit))
  expect_true(
    "finite_variance_boundary" %in% convergence_info(fit)$boundary_params$kind
  )
})

test_that("nu is published above 2 and every row must be at the floor", {
  inverse <- drmTMB:::drm_logm2_inverse
  expect_true(all(inverse(c(-40, -100, -800)) > 2))
  expect_identical(inverse(c(-Inf, 0, Inf, NA_real_)), c(2, 3, Inf, NA_real_))

  at_floor <- drmTMB:::drm_student_nu_all_at_floor
  expect_true(at_floor(c(2 + 1e-9, 2 + 5e-7)))
  expect_false(at_floor(c(2 + 1e-9, 2 + 2e-6)))
  expect_false(at_floor(5))
  expect_false(at_floor(NA_real_))
})
