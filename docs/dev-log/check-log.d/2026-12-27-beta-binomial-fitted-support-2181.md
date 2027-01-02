# 2026-12-27: beta-binomial fitted mass outside count support (refs #2181)

- **Goal:** make beta-binomial `fitted_distribution()` assign zero mass outside the integer count support `0, 1, ..., trials`, including `-Inf` on the log scale, and keep `p()`/`q()` aligned with `pbinom()`/`qbinom()`.
- **Where:** local Ubuntu 24.04 VM, R 4.3.3, `OMP_NUM_THREADS=1`, `OPENBLAS_NUM_THREADS=1`, `TMB::openmp(1)`. Base `origin/main` at `953403b65`.
- **Reproduction on `origin/main`:** the issue fixture (`cbind(k, fail) ~ x`, `sigma ~ 1`, `family = beta_binomial()`, 96 rows, 9 trials) returned first-row masses `0.022982`, `0.064297`, and `0.018168` at counts `-0.3`, `0.7`, and `9.3`. Valid counts `0`, `1`, and `9` were positive. `fd$d(..., log = TRUE)` was an unused argument. Scalar `p()`/`q()` returned length 1. `p(NA)` errored. `q(-0.1)` returned 0 and `q(1.1)` returned `NA`.
- **Change:** `drm_beta_binomial_dpmf()` now masks non-integer, negative, non-finite, and above-trial counts. `p()` recycles a scalar count, returns `NA` for `NA`, and keeps the existing `floor()` CDF. `q()` recycles a scalar probability, returns `NaN` outside `[0, 1]`, and returns `NA` for `NA`. `fitted_distribution()$d()` accepts `log = FALSE`.
- **Red then green:** `tests/testthat/test-beta-binomial-fitted-support-2181.R` on `origin/main` `R/family-dpq.R` gave 26 passes, 10 failures, and 4 errors (testthat stopped at 10 recorded problems). On this branch the same file gave 82 passes, 0 failures, 0 errors, 0 skips.
- **Targeted tests:** `test-beta-binomial-fitted-support-2181.R` 82 passes; `test-family-dpq-batchB.R` 67 passes and 1 skip (`mvtnorm` is not installed); `test-large-argument-kernels.R` with `NOT_CRAN=true` 225 passes. Totals: 374 passes, 0 failures, 0 errors, 1 skip.
- **Not run:** full `devtools::test()`, `R CMD check`, pkgdown, Julia live engine.
- **Guard:** `tools/wrong_close_guard.py` is absent from this checkout.
- **Issue tracker:** this slice leaves #2181 open. No issue comment was posted.
