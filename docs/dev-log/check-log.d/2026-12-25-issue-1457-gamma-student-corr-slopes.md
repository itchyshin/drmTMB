# Check log: Gamma and Student-t ordinary correlated slopes (refs #1457)

**Date:** 2026-12-25  
**Slice:** ordinary unlabelled `(1 + x | g)` for `Gamma(link = "log")` and `student()`

## Goal

Admit one complete-data unlabelled correlated intercept-slope block for
`gamma()` and `student()`, matching the lognormal design-17 map already used
in drmTMB and the ChickWeight Gamma fit reported by glmmTMB / DRM.jl.

## Commands

Reproduction on `origin/main` (`99bb72f65`), installed to `/tmp/drmTMB-main-lib`:

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
# ChickWeight Gamma and Student (1 + time | chick) both aborted with
# "Only independent ... random intercepts and slopes"
# Gamma independent fallback logLik = -2306.176
```

Targeted tests after the change, `pkgload::load_all()`, `NOT_CRAN=true`,
`TMB::openmp(1)`:

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 NOT_CRAN=true
# testthat::test_file() on:
#   test-gamma-student-corr-slopes-1457.R
#   test-gamma-location-scale.R
#   test-student-location-scale.R
#   test-gamma-sd-regression.R
#   test-student-sd-regression.R
#   test-lognormal-ordinary-correlated-q2.R
#   test-poisson-ordinary-correlated-q2.R
#   test-nbinom2-ordinary-correlated-q2.R
#   test-binomial-correlated-re-mspl-prereq.R
#   test-gamma-iid-structured-sd-regression.R
```

## Results

- Before: Gamma and Student ChickWeight correlated slopes aborted; Gamma
  independent fallback logLik `-2306.176`.
- After: Gamma correlated logLik `-2302.587` (matches the issue's glmmTMB
  value), independent still `-2306.176`. Student correlated converged with
  `pdHess = TRUE`, logLik `-2365.137`, and `rho_re` at the `-1` boundary.
- Targeted suite: 49 tests, 468 passed, 0 failed, 0 errors, 0 skips, 0 warnings.
- New file alone: 6 tests, 41 passed.

## Claim boundary

This slice admits one complete-data unlabelled ordinary `(1 + x | id)` block
for Gamma and Student-t ML-Laplace point fits. Labelled blocks, mixed
`(1 | g) + (1 + x | g)`, missing-response integration, `sd()` formulas on the
correlated block, REML, intervals, and coverage stay closed. Group-level
correlation is `rho_re`, never residual `rho12`.
