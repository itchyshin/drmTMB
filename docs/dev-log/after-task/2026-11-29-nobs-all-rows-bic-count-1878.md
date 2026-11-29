# 2026-11-29 — rule A on #1878

## Task goal

Remove this branch's change that made `nobs()` skip zero-weight rows, and
keep `BIC()` on the count of rows with weight > 0.

## Files created or changed

- `R/methods.R` — `nobs()` is `object$nobs`. `BIC()` calls `drm_bic_nobs()`.
- `R/model-comparison.R` — `aicc()` again passes `object$nobs`.
- `man/model-fit-extractors.Rd`, `man/weights.drmTMB.Rd`
- `tests/testthat/test-fix-1863-weights-not-frequency.R`
- `tests/testthat/test-fix-1699-nobs-zero-weight.R`
- `docs/dev-log/check-log.d/2026-11-29-nobs-all-rows-bic-count-1878.md`

## Checks run and exact outcomes

`test-fix-1863-weights-not-frequency.R`: 2 tests, 13 expectations, 0 failures.
`test-fix-1699-nobs-zero-weight.R`: 8 tests, 85 expectations, 0 failures,
2 optimizer-preset warnings. Full `devtools::test()` was not run.

## Consistency audit

`drm_bic_nobs()` matches #1984 and #1712. Help text no longer says `nobs()`
drops zero-weight rows. Weights stay prior weights, not frequency weights.

## Tests of the tests

A uniform weight of 2 recovers BIC n = 30, not 60. A zero-weight block keeps
`nobs()` at 20 and still matches the dropped-row fit on `BIC()`.

## What did not go smoothly

The previous tests asserted that `nobs()` and `AICc` omit zero-weight rows.
Those expectations now follow rule A.

## Team learning and process improvements

None.

## Design-doc updates

None. The likelihood and the weight are unchanged.

## pkgdown/documentation updates

The two Rd files were edited to match the roxygen. `devtools::document()` was
not run.

## GitHub issue maintenance

Comment on #1878 after push. Do not close #1863. Recommend that #1984 carry
the BIC change and that Shinichi close this PR later.

## Known limitations and next actions

The 26 Nov check-log on this branch still describes the old `nobs()` rule.
That note was true when it was written. This report supersedes it.
