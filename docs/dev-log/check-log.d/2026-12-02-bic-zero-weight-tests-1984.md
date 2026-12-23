# 2026-12-02 — extra regression tests for BIC zero-weight rows (#1984, refs #1699)

## Scope

Test-only addition to PR #1984. No source change. The new tests in
`tests/testthat/test-fix-1129-bic-effective-n.R` cover the exact #1699
reproduction (5 leading zero-weight rows of 20), zero-weight rows combined
with missing responses, `BIC(fit_a, fit_b)` on two weighted fits, and a
bivariate Gaussian fit with zero-weight rows. Each checks that `BIC()` of the
weighted fit equals `BIC()` of the fit with those rows dropped, while
`nobs()` still counts every row.

## Evidence

Ubuntu 24.04, R 4.3.3, TMB 1.9.10, `OPENBLAS_NUM_THREADS=1`,
`OMP_NUM_THREADS=1`, `TMB::openmp(1)`, `pkgload::load_all()`.
`test-fix-1129-bic-effective-n.R`: 32 expectations, 0 failures.
`test-model-comparison.R`: 68 passed, 0 failures, 2 Julia skips.
Forty further test files that call `BIC(` or `nobs(`: 0 failures except
`test-comparators.R` (2 failures at lines 780 and 831, sigma coefficients
differ from this VM's older glmmTMB dispersion parameterisation; unrelated to
BIC and not touched here).
