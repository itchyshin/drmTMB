# Issue #2335 (from #1249): record BLAS and OpenMP/TMB thread counts on native
# drmTMB fits and confint() results (wald, profile, bootstrap) without changing
# existing confint() column names or relying on optional packages.

native_threads_2335_data <- function() {
  set.seed(2335L)
  n <- 60L
  x <- stats::rnorm(n)
  data.frame(
    y = 0.4 + 0.7 * x + stats::rnorm(n, sd = 0.5),
    y2 = -0.2 + 0.3 * x + stats::rnorm(n, sd = 0.6),
    yc = stats::rpois(n, lambda = exp(0.3 + 0.4 * x)),
    x = x
  )
}

check_thread_record <- function(rec) {
  expect_true(is.list(rec))
  expect_true(all(c(
    "tmb_openmp", "blas_threads", "blas_source",
    "omp_threads", "omp_source", "env"
  ) %in% names(rec)))
  expect_true(is.integer(rec$tmb_openmp) && length(rec$tmb_openmp) == 1L)
  expect_false(is.na(rec$tmb_openmp))
  expect_gte(rec$tmb_openmp, 1L)
  expect_true(is.integer(rec$blas_threads) && length(rec$blas_threads) == 1L)
  expect_true(is.na(rec$blas_threads) || rec$blas_threads >= 1L)
  expect_true(is.character(rec$blas_source) && length(rec$blas_source) == 1L && nzchar(rec$blas_source))
  expect_true(is.integer(rec$omp_threads) && length(rec$omp_threads) == 1L)
  expect_true(is.na(rec$omp_threads) || rec$omp_threads >= 1L)
  expect_true(is.character(rec$omp_source) && length(rec$omp_source) == 1L && nzchar(rec$omp_source))
  expect_true(is.list(rec$env))
  expect_true(all(c(
    "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS",
    "OMP_NUM_THREADS", "TMB_NTHREADS"
  ) %in% names(rec$env)))
}

test_that("native drmTMB() fits record thread counts across families (#2335)", {
  d <- native_threads_2335_data()
  fg <- drmTMB(bf(y ~ x, sigma ~ 1), family = stats::gaussian(), data = d)
  fp <- drmTMB(bf(yc ~ x), family = stats::poisson(), data = d)
  fb <- drmTMB(
    bf(mu1 = y ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
    family = biv_gaussian(),
    data = d
  )

  check_thread_record(fg$threads)
  check_thread_record(fp$threads)
  check_thread_record(fb$threads)
})

test_that("native confint() records thread counts on wald, profile, and bootstrap results (#2335)", {
  d <- native_threads_2335_data()
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = stats::gaussian(), data = d)

  ci_w <- confint(fit, method = "wald")
  ci_p <- confint(fit, parm = "fixef:mu:x", method = "profile")
  ci_b <- confint(fit, parm = "fixef:mu:x", method = "bootstrap", R = 5L, seed = 1L)
  ci_nd <- confint(fit, parm = "sigma", newdata = data.frame(x = 0), method = "profile")

  check_thread_record(attr(ci_w, "threads"))
  check_thread_record(attr(ci_p, "threads"))
  check_thread_record(attr(ci_b, "threads"))
  check_thread_record(attr(ci_nd, "threads"))
  expect_identical(
    confint(fit, parm = character(0), method = "wald"),
    drmTMB:::empty_confint_table(method = "wald")
  )
})

test_that("thread environment parser handles valid, empty, and non-integer values cleanly (#2335)", {
  old_openblas <- Sys.getenv("OPENBLAS_NUM_THREADS", unset = NA_character_)
  old_omp <- Sys.getenv("OMP_NUM_THREADS", unset = NA_character_)
  old_tmb <- Sys.getenv("TMB_NTHREADS", unset = NA_character_)
  on.exit({
    if (is.na(old_openblas)) Sys.unsetenv("OPENBLAS_NUM_THREADS") else Sys.setenv(OPENBLAS_NUM_THREADS = old_openblas)
    if (is.na(old_omp)) Sys.unsetenv("OMP_NUM_THREADS") else Sys.setenv(OMP_NUM_THREADS = old_omp)
    if (is.na(old_tmb)) Sys.unsetenv("TMB_NTHREADS") else Sys.setenv(TMB_NTHREADS = old_tmb)
  }, add = TRUE)

  Sys.setenv(OPENBLAS_NUM_THREADS = "1", OMP_NUM_THREADS = "2", TMB_NTHREADS = "not-a-number")
  rec <- drmTMB:::drm_native_thread_counts()
  check_thread_record(rec)
  expect_identical(rec$env$OPENBLAS_NUM_THREADS, 1L)
  expect_identical(rec$env$OMP_NUM_THREADS, 2L)
  expect_identical(rec$env$TMB_NTHREADS, NA_integer_)
})
