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

## Result

Five consecutive runs: all complete with `══ DONE ══` and no failures (full `test-convergence-status-twin.R` file).

## Change

Aliased-design fixture uses rank-exact `x2 <- x` instead of `x + 1e-4 * rnorm(n)` so `y * 1e-6` fits still reach the degenerate classification instead of intermittent `not_converged` from nlminb.