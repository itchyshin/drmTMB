# After Task: OpenMP Makevars and control surface (#1250)

## Goal

Give drmTMB the glmmTMB-style OpenMP build and control surface from issue
#1250, while keeping a default single-thread fit that honours
`OMP_NUM_THREADS=1` and `TMB::openmp(1)`.

## Implemented

`src/Makevars` and `src/Makevars.win` now compile and link with
`$(SHLIB_OPENMP_CXXFLAGS)`. On this Linux builder that expands to `-fopenmp`.
When the toolchain leaves those variables empty, the package still builds
serially.

`drm_openmp()` wraps `TMB::openmp()` with `DLL = "drmTMB"`.
`drm_omp_available()` reports whether this build defined `_OPENMP`.
`drm_control()` gained `threads = 1L` and `autopar = NULL`. `drm_fit_spec()`
sets the requested thread state around tape construction, optimization, and
`sdreport()`, then restores the previous state. `OMP_NUM_THREADS` caps the
fit thread count. Combining `threads > 1` with `multi_start > 1` and
`parallel = "multicore"` or `"cluster"` is refused.

## Mathematical Contract

No likelihood, formula grammar, or `sigma` / `rho12` parameterization changed.
Thread count is a runtime evaluation setting. Default estimates remain the
serial fit.

## Files Changed

- `src/Makevars`, `src/Makevars.win`, `src/openmp.cpp`, `src/init.c`
- `R/openmp.R`, `R/control.R`, `R/drmTMB.R`, `R/parallel-docs.R`
- `man/drm_openmp.Rd`, `man/drm_control.Rd`, `man/drmTMB-parallel.Rd`
- `NAMESPACE`, `_pkgdown.yml`, `vignettes/large-data.Rmd`
- `tests/testthat/test-openmp-control-1250.R`
- Julia control probe tables and `tests/testthat/test-parallel-thread-policy.R`
- this report and `docs/dev-log/check-log.d/2026-12-25-openmp-control-1250.md`

## Checks Run

Environment: `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, and
`TMB::openmp(1, DLL = "drmTMB")`. Linux x86_64, R 4.3.3, TMB 1.9.27.
`SHLIB_OPENMP_CXXFLAGS` expanded to `-fopenmp`. `drm_omp_available()` returned
`TRUE`.

- `tests/testthat/test-openmp-control-1250.R`: 31 passes, 0 failures
- `tests/testthat/test-parallel-thread-policy.R`: 6 passes, 0 failures
- `tests/testthat/test-julia-optimizer-controls.R`: 64 passes, 0 failures
- `tests/testthat/test-julia-control-default-types.R`: 145 passes, 0 failures
- `tests/testthat/test-julia-control-refusal-names.R`: 129 passes, 0 failures
- `tests/testthat/test-control.R`: 146 passes, 0 failures, 4 skips, 2 warnings

No full `devtools::check()` and no timing campaign. Default remains one thread
until a later benchmark supports a different default.

## Tests Of The Tests

The new file checks Makevars contents, default `threads = 1`, invalid `threads`
and nested multi-start refusal, `drm_openmp()` validation, and a default
Gaussian fit that leaves the DLL at one thread. Those assertions would have
failed on `origin/main`, which had no `src/Makevars` and no `threads` field.

## Consistency Audit

Reader: applied ecology users and package contributors.

Stale-wording searches:

- `rg "built without OpenMP|Fit-level threading is deferred" R man vignettes tests`
- `rg "meta_gaussian|tau ~" R man vignettes`

The first search is now empty in those trees. Help, the large-data vignette,
and `?drmTMB-parallel` now say a fit uses one OpenMP thread by default.
`NEWS.md` and `AGENTS.md` were left unchanged for this slice.

## GitHub Issue Maintenance

This work addresses the engineering surface in issue #1250. The pull request
uses `refs #1250`. No issue comment was posted.

## What Did Not Go Smoothly

The first native registration used the same name as the R helper
`drm_omp_available()`, which produced a duplicate-symbol warning. The C entry
point is now `drm_omp_compiled()`. `roxygen2` 8.1.2 also rewrote unrelated Rd
files and `NAMESPACE` wrapping; those unrelated diffs were restored.

## Team Learning

Keep C registration names distinct from exported R helpers. After
`roxygen2::roxygenise()`, inspect `git diff --stat` before accepting generated
documentation.

## Known Limitations

No speed comparison was run for `threads > 1`. macOS builds without an OpenMP
runtime stay serial. Extra threads remain opt-in. Nested multi-start workers
still require `threads = 1`.

## Next Actions

Benchmark autopar on Gaussian location-scale random-effect, Poisson
random-effect, and phylogenetic cells before changing the default thread
count. Estimates should be compared at about `1e-8` because reduction order
can change the last bits.
