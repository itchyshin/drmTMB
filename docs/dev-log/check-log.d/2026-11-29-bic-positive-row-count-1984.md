# 2026-11-29 — BIC effective n is the positive-row count (#1984)

## Scope

Shinichi's 29 Nov rule A, on PR #1984. `nobs()` still counts every model-frame
row, including zero-weight rows. `BIC()` now uses the count of rows with
weight > 0, not the sum of those weights. Weights stay prior weights.

## Evidence

`R_LIBS_USER=/tmp/r-lib Rscript -e 'pkgload::load_all(".", compile=FALSE, quiet=TRUE); testthat::test_file("tests/testthat/test-fix-1129-bic-effective-n.R")'`

Result: 3 tests, 17 expectations, 0 failures, 2 optimizer-preset warnings on
the `y = 1:10` fits. No `tools/recertify-c17.py` run. No ledger edits.

Tag: cursor-cloud-1129.
