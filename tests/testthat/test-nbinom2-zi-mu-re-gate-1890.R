test_that("ZINB mu RE with sigma ~ 1 is not converged and check_drm warns (#1890)", {
  set.seed(11261126)
  M <- 8
  ne <- 12
  id <- factor(rep(seq_len(M), each = ne))
  n <- length(id)
  x <- stats::rnorm(n)
  mu <- exp(0.3 + 0.2 * x)
  y <- stats::rnbinom(n, mu = mu, size = 4)
  y[stats::runif(n) < 0.12] <- 0L
  dat <- data.frame(y = y, x = x, id = id)

  fit <- suppressWarnings(drmTMB(
    bf(y ~ x + (1 | id), sigma ~ 1, zi ~ 1),
    family = nbinom2(),
    data = dat
  ))
  expect_false(is_converged(fit))
  expect_true(convergence_status(fit) %in% c("degenerate", "boundary"))
  chk <- check_drm(fit)
  expect_false(isTRUE(attr(chk, "ok")))

  expect_no_error(
    fit_sigma <- drmTMB(
      bf(y ~ x, sigma ~ 1 + (1 | id), zi ~ 1),
      family = nbinom2(),
      data = dat,
      control = drm_control(optimizer = list(iter.max = 80, eval.max = 80))
    )
  )
  # Four fixed coefficients plus the SD of the sigma intercept for id.
  expect_equal(attr(stats::logLik(fit_sigma), "df"), 5L)
})
