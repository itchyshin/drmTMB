# 2026-12-25 beta-binomial phylo/relmat q1 intercepts (#1282)

## Goal

Admit one unlabelled q1 `phylo()` or `relmat()` `mu` intercept on `beta_binomial()` so drmTMB matches the DRM.jl BetaBinomial phylo cell.

## Commands

```sh
OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 Rscript -e 'pkgload::load_all("."); TMB::openmp(1); ...'
```

Targeted `testthat::test_file()` runs for the new #1282 file, the rewritten structured-refusal pin, the remaining beta-binomial test files, `test-binomial-phylo.R`, and `test-beta-relmat.R`.

## Results

On `origin/main` `99bb72f65`, both intercept formulas aborted at the phase-1 structured-marker gate. After the extractor change they fit. Targeted tests: 296 pass, 0 fail, 0 skip, 0 error.

## Claim boundary

Point-fit admission of one unlabelled q1 `phylo()` or `relmat()` intercept on beta-binomial `mu`. No interval, coverage, slope, label, spatial, simultaneous-provider, or Julia-bridge claim.
