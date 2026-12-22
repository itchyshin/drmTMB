# Undeclared `rlang` call in the #1996 fit-time warning test

## Claim

`tests/testthat/test-fix-1996-degenerate-fit-warn.R` called `rlang::cnd_message()` while `rlang` is not in `DESCRIPTION`. `R CMD check` then warned on every shard: `::` or `:::` import not declared from `rlang`. The test now reads the same warning text with base `conditionMessage()`.

## Evidence

- `git diff origin/main -- tests/` contains no `rlang::` or `rlang:::` call.
- On a `cli::cli_warn()` of class `drmTMB_degenerate_status_warning`, `identical(conditionMessage(cnd), rlang::cnd_message(cnd))` was `TRUE` (one character string). The bullet assertions were not edited.
- `DESCRIPTION` was not changed. `cli` stays in Imports and `withr` stays in Suggests; both were already declared and still used by the test.
- Command: `OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1` with `library(drmTMB); TMB::openmp(1)` then `testthat::test_file("tests/testthat/test-fix-1996-degenerate-fit-warn.R")`.
- Result: 3 tests, 16 expectations passed, 0 failed, 0 skipped, 0 errors, 0 warnings. `TMB::openmp(NULL)` reported 1 thread.

This slice does not change the degenerate-status warning, the likelihood, or the optimizer.
