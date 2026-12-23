# Check log: issue #2021 convergence-status-twin flake

**Date:** 2026-12-13  
**Slice:** `tests/testthat/test-convergence-status-twin.R` (inflated-SE unit-free test)

## Command

```sh
export OMP_NUM_THREADS=8 OPENBLAS_NUM_THREADS=8
for i in 1 2 3 4 5; do
  Rscript -e 'library(testthat); library(drmTMB); testthat::test_file("tests/testthat/test-convergence-status-twin.R", reporter="summary")'
done
```

## Result (first version)

Five consecutive runs: all complete with `══ DONE ══` and no failures (full `test-convergence-status-twin.R` file).

## Change (first version)

Aliased-design fixture uses rank-exact `x2 <- x` instead of `x + 1e-4 * rnorm(n)` so `y * 1e-6` fits still reach the degenerate classification instead of intermittent `not_converged` from nlminb.

## Follow-up, 2026-12-22

The near-duplicate predictor is restored, fitted once, and rescaled with y; the rank-exact alias stays as a separate refitted check. Run on Totoro, one thread:

- Test file: 13 tests, 113 expectations, 0 failed, 0 skipped.
- With the y-unit scaling removed from `check_standard_errors_inflated()`, the file fails 2 expectations, including the rescaled inflated-SE check at `k = 1e-6`.
- Seeds 1 to 100, refitted at `1e-6 y`: near-duplicate `not_converged` in 5 of 100, rank-exact alias `degenerate` in 100 of 100.
