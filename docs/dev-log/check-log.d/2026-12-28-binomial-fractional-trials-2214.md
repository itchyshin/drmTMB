# 2026-12-28: reject fractional Binomial trials on fresh distribution tables (refs #2214)

- **Goal:** stop `fitted_distribution()` and `exceedance()` from accepting a positive fractional Binomial trial total such as `3.5` on `newdata`.
- **Reproduction on `origin/main` (`01818d55`):** the issue probe stored `trials = 3.5`. `$d(2)`, `$p(2)`, and `exceedance(fit, 2, newdata = nd)` returned `NaN` with `non-integer n` / `NaNs produced` warnings. `$q(.81)` returned `2` with no quantile warning.
- **Change:** `drm_newdata_trials()` now requires positive whole numbers, using the same `sqrt(.Machine$double.eps)` integer tolerance as `prepare_binomial_response()`. Numeric `10` and integer `10L` remain valid. The shared helper also covers `beta_binomial` `newdata`.
- **Red then green:** `tests/testthat/test-binomial-fractional-trials-2214.R` on the unfixed installed package gave 4 failures (fractional Binomial and beta-binomial `newdata` were accepted). After the validator change, the same file gave 15 passes.
- **Targeted tests** (`OMP_NUM_THREADS=1`, `OPENBLAS_NUM_THREADS=1`, `TMB::openmp(1)`, `pkgload::load_all(compile = FALSE)`):
  - `test-binomial-fractional-trials-2214.R`: 15 passed, 0 failed, 0 skipped
  - `test-family-dpq-batchA.R`: 131 passed, 0 failed, 0 skipped
  - `test-family-dpq-batchB.R`: 67 passed, 0 failed, 1 skipped
  - `test-distributional-outputs.R`: 25 passed, 0 failed, 2 skipped
  - `test-cov-1125x7-postfit-distributional.R`: 13 passed, 0 failed, 0 skipped
  - `test-family-dpq.R`: 28 passed, 0 failed, 0 skipped
  - Total: 279 passed, 0 failed, 0 errors, 0 warnings, 3 skipped
- **Not run:** full `R CMD check`, pkgdown, Julia engine.
- **Issue:** leaves #2214 open.
