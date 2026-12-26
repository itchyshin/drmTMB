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

Follow-up on the same branch: the constant structured SD was applied twice in the C++ block, and `fitted()`, `predict()` and residuals left the structured effect out, both also for `animal()` on main. After the fix, 99 test files (every file naming `beta_binomial`, the binomial structured files, `test-beta-relmat.R` and the skip census) ran with 0 failures and 0 errors; 31 tests skipped, mostly because they need Julia. A `phylo()` fit with constant `sigma` agrees with DRModels.jl (log-likelihood -144.883262 in both).

After review: `check_drm()` now gives the phylogenetic rows for `beta_binomial()` with `phylo()`, two refusal messages and the wording on term limits were corrected, and 187 related test files ran with 0 failures, 0 errors and 45 skips (mostly tests that need Julia).

After a second review: the refusal of an SD formula for an ordinary effect next to `phylo()` or `relmat()` names the right target, and NEWS states every result that was wrong for constant-SD `animal()` fits (SD, its standard error and intervals, `ranef()`, `simulate()`, fitted values). 190 related test files ran with 0 failures, 0 errors and 45 skips.

After a third review (text only): NEWS adds the bootstrap intervals and `anova(test = "bootstrap")` p-values of `animal()` fits to the wrong results, each reproduced on main, and names the families in which `emmeans()` refuses structured `mu` effects. The `phylo()` and `relmat()` rows of `vignettes/structural-dependence.Rmd` name the beta-binomial intercepts.

## Claim boundary

Point-fit admission of one unlabelled q1 `phylo()` or `relmat()` intercept on beta-binomial `mu`. No interval, coverage, slope, label, spatial, simultaneous-provider, or Julia-bridge claim.
