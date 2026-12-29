test_that("the drmTMB-parallel help topic documents nested thread pinning", {
  rd_path <- drm_pkg_path("man/drmTMB-parallel.Rd")
  rd <- paste(readLines(rd_path, warn = FALSE), collapse = "\n")
  for (needle in c(
    "OPENBLAS_NUM_THREADS",
    "MKL_NUM_THREADS",
    "TMB_NTHREADS",
    "OMP_NUM_THREADS",
    "TMB::openmp(1L)",
    "Do not nest parallel layers",
    "built without OpenMP",
    "Use outer parallel workers or internal threads, not both",
    "does not change BLAS, OpenMP, or TMB thread counts"
  )) {
    expect_true(grepl(needle, rd, fixed = TRUE), info = needle)
  }
})

test_that("control, confint, and profile help pages document thread pinning", {
  needles <- c(
    "OMP_NUM_THREADS=1",
    "OPENBLAS_NUM_THREADS=1",
    "MKL_NUM_THREADS=1",
    "TMB_NTHREADS=1",
    "TMB::openmp(1L)",
    "drmTMB-parallel"
  )
  for (rel in c(
    "man/drm_control.Rd",
    "man/confint.drmTMB.Rd",
    "man/profile.drmTMB.Rd"
  )) {
    rd <- paste(readLines(drm_pkg_path(rel), warn = FALSE), collapse = "\n")
    for (needle in needles) {
      expect_true(
        grepl(needle, rd, fixed = TRUE),
        info = paste(rel, "missing", needle)
      )
    }
  }
})

test_that("large-data and julia-engine vignettes document the full thread pin", {
  needles <- c(
    "OMP_NUM_THREADS=1",
    "OPENBLAS_NUM_THREADS=1",
    "MKL_NUM_THREADS=1",
    "TMB_NTHREADS=1",
    "TMB::openmp(1L)",
    "drmTMB-parallel"
  )
  for (rel in c("vignettes/large-data.Rmd", "vignettes/julia-engine.Rmd")) {
    path <- tryCatch(drm_pkg_path(rel), error = function(e) "")
    skip_if(!nzchar(path), paste(rel, "is unavailable in this test layout"))
    text <- paste(readLines(path, warn = FALSE), collapse = "\n")
    for (needle in needles) {
      expect_true(
        grepl(needle, text, fixed = TRUE),
        info = paste(rel, "missing", needle)
      )
    }
  }
})
