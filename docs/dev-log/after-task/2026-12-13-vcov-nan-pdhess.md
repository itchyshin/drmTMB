# After Task: Abort vcov() when pdHess is TRUE and the covariance is NaN

Reader: an applied user who calls `vcov()` or `summary()` on a small beta fit, and a package contributor reviewing issue #1987.

## Goal

`vcov()` on a three-point beta regression returned a 3 by 3 matrix of `NaN` and no error while `pdHess` was `TRUE`. The goal is to abort that call with class `drmTMB_vcov_nonfinite`, matching the existing abort for a non-positive-definite Hessian (#1470).

## Implemented

`vcov.drmTMB()` now checks the coefficient covariance it is about to return. Any `NaN` entry raises `drmTMB_vcov_nonfinite` and points to `check_drm()`. A finite matrix is returned as before. `summary()` still reports `NA` standard errors when `vcov()` errors, and it stores the error text on `std_error.message`.

## Mathematical Contract

No likelihood, link, or estimator changed. Location is `mu`, scale is `sigma`. The beta fit is still estimated. Only the public covariance extractor refuses a non-numeric `NaN` matrix that TMB labelled with `pdHess = TRUE`.

## Files Changed

- `R/methods.R` aborts in `vcov.drmTMB()` and documents the class.
- `man/model-fit-extractors.Rd` is the roxygen 8.0.0 rendering of that paragraph.
- `tests/testthat/test-vcov-nonfinite-nan.R` is the regression file.
- `NEWS.md` records the user-visible error.
- This report and `docs/dev-log/check-log.d/2026-12-13-vcov-nan-pdhess.md`.

## Checks Run

Local R 4.3.3, Ubuntu 24.04, source loaded with `pkgload::load_all()`.

- Before the edit, the issue script returned a 3 by 3 `NaN` matrix, `pdHess` `TRUE`, and `summary()` standard errors `NA, NA, NA`.
- `tests/testthat/test-vcov-nonfinite-nan.R`: `FAIL 0 | WARN 0 | SKIP 0 | PASS 8`.
- `tests/testthat/test-dinnage-audit-wave2b.R` (existing `vcov()` error classes): `FAIL 0 | WARN 0 | SKIP 0 | PASS 23`.

## Tests Of The Tests

The first test requires a finite covariance on an ordinary four-point Gaussian fit, then replaces `sdr$cov.fixed` with `NaN` and requires the new class. That injection fails on the previous `vcov.drmTMB()`, which returned the `NaN` matrix. The second test is the reported beta data. On this machine `cov.fixed` is all `NaN` and `pdHess` is `TRUE`, so the test requires `drmTMB_vcov_nonfinite`. The same test rejects a returned `NaN` matrix if a platform no longer hits that Hessian state.

## Consistency Audit

```sh
rg "meta_gaussian|tau ~|rho ~" NEWS.md R/methods.R tests/testthat/test-vcov-nonfinite-nan.R docs/dev-log/after-task/2026-12-13-vcov-nan-pdhess.md docs/dev-log/check-log.d/2026-12-13-vcov-nan-pdhess.md
```

No matches. README status, the roadmap, known limitations, formula grammar, and pkgdown navigation do not describe this extractor hole, so they were left unchanged. A local `roxygen2` 8.0.0 run also rewrote `man/associate_pairs.Rd` and `man/convergence_status.Rd`. Those diffs are not from this change and were not kept.

## GitHub Issue Maintenance

Issue #1987 is the report. This change addresses it. The issue was not closed, commented, or assigned from this branch. Draft PR #1986 proposed the same error class and was not merged.

## What Did Not Go Smoothly

`graft` is not installed in this environment, so the `vcov.drmTMB()` span was read from `R/methods.R` directly. R was not preinstalled; the reproduction used a local R 4.3.3 build of the package.

## Team Learning

`pdHess = TRUE` only means TMB stored a covariance matrix. Callers that treat the flag as "entries are finite" will publish `NaN` standard errors. Check the returned matrix, not only the flag.

## Known Limitations

Wald intervals already drop non-finite standard errors inside `drm_wald_confint()` and were not changed. This slice does not recompute a finite covariance for the three-point beta fit. A `NaN` entry still means the coefficient is too weakly identified for a Wald standard error.

## Next Actions

Review the draft pull request. Do not merge it from this task, and do not change the convergence rule in `check_drm()`.
