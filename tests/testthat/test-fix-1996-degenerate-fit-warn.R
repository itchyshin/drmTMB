test_that("degenerate fit with optimizer code 0 warns at fit time (#1996)", {
  set.seed(20261016)
  x <- rnorm(50)
  d <- data.frame(y = as.integer(x > 0), x = x)
  expect_warning(
    fit <- drmTMB(bf(y ~ x), family = binomial(), data = d),
    class = "drmTMB_degenerate_status_warning"
  )
  expect_identical(convergence_status(fit), "degenerate")
  expect_identical(as.integer(fit$opt$convergence), 0L)
  expect_false(is_converged(fit))
})

test_that("converged Gaussian fit does not emit degenerate status warning (#1996)", {
  set.seed(1996)
  d <- data.frame(y = rnorm(30), x = rnorm(30))
  expect_no_warning(
    fit <- drmTMB(
      bf(y ~ x, sigma ~ 1),
      family = gaussian(),
      data = d
    )
  )
  expect_true(is_converged(fit))
})