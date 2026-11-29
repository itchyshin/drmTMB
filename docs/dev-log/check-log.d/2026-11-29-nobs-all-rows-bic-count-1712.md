# 2026-11-29 — #1712 keeps BIC count, nobs() stays the row count

## Scope

Shinichi's 29 Nov rule A, on PR #1712. Removed the remaining `nobs()` wrappers
that this branch had layered on the row count. `nobs()`, the `logLik` `nobs`
attribute, `df.residual()`, `aicc()`, and `print()` again use `object$nobs`
(every likelihood row, including zero-weight rows). `BIC()` uses
`drm_bic_nobs()`, the count of those rows with weight > 0, not `sum(weights)`.

## Evidence

`R_LIBS_USER=/tmp/r-lib Rscript -e 'pkgload::load_all(".", compile=FALSE, quiet=TRUE); testthat::test_file("tests/testthat/test-fix-1699-nobs-zero-weight.R")'`

Result: 8 tests, 85 expectations, 0 failures, 2 optimizer-preset warnings on
the `y = 1:10` fits.

`test-model-comparison.R`: 68 expectations passed, 0 failures, 2 skips
(Julia engine unavailable). No `tools/recertify-c17.py` run. The capability
ledger already on this branch was not edited.

Tag: cursor-cloud-1129.
