# Regression tests for drmTMB#1250: OpenMP Makevars plus the drm_openmp() /
# drm_control(threads=) surface. Fits stay serial unless the caller opts in.

drm_1250_pkg_file <- function(...) {
  drm_pkg_path(...)
}

test_that("src/Makevars and src/Makevars.win request CRAN-portable OpenMP flags", {
  unix_mv <- drm_1250_pkg_file("src/Makevars")
  win_mv <- drm_1250_pkg_file("src/Makevars.win")
  expect_true(file.exists(unix_mv))
  expect_true(file.exists(win_mv))
  unix_txt <- paste(readLines(unix_mv, warn = FALSE), collapse = "\n")
  win_txt <- paste(readLines(win_mv, warn = FALSE), collapse = "\n")
  for (txt in list(unix_txt, win_txt)) {
    expect_match(txt, "PKG_CXXFLAGS = $(SHLIB_OPENMP_CXXFLAGS)", fixed = TRUE)
    expect_match(txt, "PKG_LIBS = $(SHLIB_OPENMP_CXXFLAGS)", fixed = TRUE)
  }
})

test_that("drm_control() defaults to one OpenMP thread and validates threads", {
  ctrl <- drm_control()
  expect_identical(ctrl$threads, 1L)
  expect_null(ctrl$autopar)
  expect_identical(drm_control(threads = 2)$threads, 2L)
  expect_true(drm_control(autopar = TRUE)$autopar)
  expect_error(drm_control(threads = 0), "threads")
  expect_error(drm_control(threads = 1.5), "threads")
  expect_error(drm_control(autopar = "yes"), "autopar")
  err <- tryCatch(drm_control(threads = 0), error = function(e) e)
  expect_match(conditionMessage(err), "serial fit")
})

test_that("threads > 1 is refused with nested multi-start workers", {
  expect_error(
    drm_control(threads = 2L, multi_start = 3L, parallel = "multicore"),
    "threads"
  )
  expect_error(
    drm_control(threads = 2L, multi_start = 3L, parallel = "cluster"),
    "threads"
  )
  expect_s3_class(
    drm_control(threads = 2L, multi_start = 1L, parallel = "multicore"),
    "drm_control"
  )
  expect_s3_class(
    drm_control(threads = 1L, multi_start = 3L, parallel = "multicore"),
    "drm_control"
  )
})

test_that("drm_openmp() validates n and queries the drmTMB DLL", {
  expect_error(drm_openmp(0), "n")
  expect_error(drm_openmp(c(1, 2)), "n")
  current <- drm_openmp()
  expect_named(current, c("n", "autopar"))
  expect_true(is.integer(current$n) || is.numeric(current$n))
  expect_type(drm_omp_available(), "logical")
})

test_that("a default fit honours OMP_NUM_THREADS=1 and TMB::openmp(1)", {
  old <- drm_openmp()
  on.exit(drm_openmp(max(1L, old$n), autopar = old$autopar), add = TRUE)
  TMB::openmp(1L, DLL = "drmTMB")
  drm_openmp(1L)

  dat <- data.frame(
    y = c(-0.2, 0.0, 0.3, 0.6, 0.8, 1.2),
    x = c(-1, -0.5, 0, 0.5, 1, 1.5)
  )
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit, "drmTMB")
  expect_identical(fit$control$threads, 1L)
  after <- drm_openmp()
  expect_equal(after$n, 1L)
  tmb_after <- TMB::openmp(NULL, DLL = "drmTMB")
  expect_equal(as.integer(unname(c(tmb_after))), 1L)
})

test_that("drm_fit_spec() restores the previous OpenMP thread state", {
  old <- drm_openmp()
  on.exit(drm_openmp(max(1L, old$n), autopar = old$autopar), add = TRUE)
  drm_openmp(1L)

  dat <- data.frame(
    y = c(-0.2, 0.0, 0.3, 0.6, 0.8, 1.2),
    x = c(-1, -0.5, 0, 0.5, 1, 1.5)
  )
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(threads = 1L, se = FALSE)
  )
  expect_true(is.finite(as.numeric(stats::logLik(fit))))
  restored <- drm_openmp()
  expect_equal(restored$n, 1L)
})

test_that("the drmTMB-parallel help topic documents the default serial OpenMP fit", {
  rd_path <- drm_pkg_path("man/drmTMB-parallel.Rd")
  rd <- paste(readLines(rd_path, warn = FALSE), collapse = "\n")
  expect_true(grepl("one OpenMP thread by default", rd, fixed = TRUE))
  expect_true(grepl("drm_openmp", rd, fixed = TRUE))
})
