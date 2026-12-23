multistart_mock_1800 <- function(bad_gradient = FALSE, bad_hessian = FALSE) {
  obj <- list(
    par = c(0, 0),
    fn = function(par) {
      if (par[[1L]] == 0) 90.4 else 79.7
    },
    gr = function(par) {
      if (bad_gradient && par[[1L]] != 0) c(5, 0) else c(0, 0)
    },
    he = function(par) {
      if (bad_hessian && par[[1L]] != 0) diag(c(1, -1)) else diag(2)
    }
  )
  optimizer <- function(start, objective, gradient, control) {
    list(par = start, objective = objective(start), convergence = 0L)
  }
  drmTMB:::drm_optimize_multistart(
    obj = obj,
    optimizer = optimizer,
    control_opt = list(),
    n_start = 2L,
    starts = list(c(0, 0), c(1, 0))
  )
}

test_that("multi_start prefers a PD optimum over a lower indefinite optimum (#1800)", {
  opt <- multistart_mock_1800(bad_hessian = TRUE)
  expect_equal(opt$par, c(0, 0))
  expect_equal(opt$objective, 90.4)
  expect_identical(opt$convergence, 0L)

  attempts <- attr(opt, "drm_start_attempts")
  expect_identical(
    names(attempts),
    c("start", "status", "convergence", "objective", "elapsed_sec", "selected")
  )
  expect_identical(attempts$convergence, c(0L, 0L))
  expect_equal(attempts$objective, c(90.4, 79.7))
  expect_identical(attempts$selected, c(TRUE, FALSE))
})

test_that("multi_start rejects false convergence with a large gradient (#1800)", {
  opt <- multistart_mock_1800(bad_gradient = TRUE)
  expect_equal(opt$par, c(0, 0))
  expect_equal(opt$objective, 90.4)
  expect_identical(opt$convergence, 0L)
  attempts <- attr(opt, "drm_start_attempts")
  expect_identical(attempts$convergence, c(0L, 0L))
  expect_identical(attempts$selected, c(TRUE, FALSE))
})

test_that("multi_start uses the lowest objective among verified starts (#1800)", {
  opt <- multistart_mock_1800()
  expect_equal(opt$par, c(1, 0))
  expect_equal(opt$objective, 79.7)
  expect_identical(attr(opt, "drm_start_attempts")$selected, c(FALSE, TRUE))
})

test_that("candidate verification checks numerical curvature (#1800)", {
  verify <- drmTMB:::drm_multistart_candidate_verified
  res <- list(par = c(0, 0))
  obj <- list(
    fn = function(par) sum(par^2),
    gr = function(par) 2 * par
  )
  expect_true(verify(obj, res))

  obj$fn <- function(par) par[[1L]]^2 - par[[2L]]^2
  obj$gr <- function(par) c(2, -2) * par
  expect_false(verify(obj, res))
})

test_that("random effects use numerical marginal curvature (#1800)", {
  verify <- drmTMB:::drm_multistart_candidate_verified
  env <- new.env(parent = emptyenv())
  env$random <- 3L
  env$last.par <- c(0, 0, 1)
  env$last.par.best <- c(0, 0, 2)
  env$value.best <- 4
  obj <- list(
    env = env,
    par = c(0, 0),
    fn = function(par) sum(par^2),
    gr = function(par) {
      env$last.par <- c(par, 9)
      env$last.par.best <- c(par, 9)
      env$value.best <- -1
      2 * par
    },
    he = function(par) stop("Analytic Hessian unavailable")
  )
  res <- list(par = c(0, 0), objective = 0, convergence = 0L)
  expect_true(verify(obj, res))
  expect_identical(env$last.par, c(0, 0, 1))
  expect_identical(env$last.par.best, c(0, 0, 2))
  expect_identical(env$value.best, 4)
})

test_that("candidate verification rejects malformed derivatives and parameters (#1800)", {
  verify <- drmTMB:::drm_multistart_candidate_verified
  obj <- list(
    gr = function(par) 0,
    he = function(par) matrix(1, 1L, 1L)
  )
  expect_false(verify(obj, list(par = c(0, 0))))
  expect_false(verify(obj, list(par = NULL)))
  expect_false(verify(obj, list(par = numeric())))
  expect_false(verify(obj, list(par = NA_real_)))
  expect_false(verify(obj, list(par = Inf)))

  obj$gr <- function(par) c(0, 0)
  expect_false(verify(obj, list(par = c(0, 0))))
  obj$he <- function(par) matrix(c(1, 0, 0, NA_real_), 2L)
  expect_false(verify(obj, list(par = c(0, 0))))
})

test_that("multi_start fits a Gaussian model cleanly (#1800)", {
  set.seed(1800)
  dat <- data.frame(x = seq(-2, 2, length.out = 100L))
  dat$y <- 1 + 0.5 * dat$x + stats::rnorm(nrow(dat), sd = 0.5)
  expect_no_warning(
    fit <- drmTMB(
      y ~ x,
      data = dat,
      family = stats::gaussian(),
      control = drm_control(multi_start = 3L)
    )
  )
  expect_s3_class(fit, "drmTMB")
  expect_true(is.finite(as.numeric(stats::logLik(fit))))
})
