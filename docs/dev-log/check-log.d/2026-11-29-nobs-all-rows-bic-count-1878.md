# 2026-11-29 — #1878 drops the nobs() change and keeps the BIC count

## Scope

Shinichi's 29 Nov rule A, on PR #1878. `nobs()`, the `logLik` `nobs`
attribute, `df.residual()`, `aicc()`, and `print()` again use `object$nobs`,
so zero-weight rows stay in the public count. `BIC()` uses `drm_bic_nobs()`,
the count of likelihood rows with weight > 0, not `sum(weights)`.

## Evidence

`test-fix-1863-weights-not-frequency.R`: 2 tests, 13 expectations, 0 failures.

`test-fix-1699-nobs-zero-weight.R`: 8 tests, 85 expectations, 0 failures,
2 optimizer-preset warnings on the `y = 1:10` fits.

No `tools/recertify-c17.py` run. No ledger edits.

Tag: cursor-cloud-1129.
