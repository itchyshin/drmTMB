# 2026-11-29 — rule A on #1712

## Task goal

Leave `nobs()` counting every likelihood row, including zero-weight rows, and
keep `BIC()` on the count of rows with weight > 0.

## Files created or changed

- `R/methods.R` — `nobs()` is `object$nobs` again. `BIC()` calls `drm_bic_nobs()`.
- `R/model-comparison.R` — `aicc()` again passes `object$nobs`.
- `NEWS.md` and `man/model-fit-extractors.Rd` — the old "nobs drops zero weights" sentence is gone.
- `tests/testthat/test-fix-1699-nobs-zero-weight.R`
- `docs/dev-log/check-log.d/2026-11-29-nobs-all-rows-bic-count-1712.md`

## Checks run and exact outcomes

`test-fix-1699-nobs-zero-weight.R`: 8 tests, 85 expectations, 0 failures,
2 optimizer-preset warnings. `test-model-comparison.R`: 68 expectations
passed, 0 failures, 2 Julia skips. Full `devtools::test()` was not run.

## Consistency audit

`drm_bic_nobs()` matches the helper on #1984. `nobs()` matches `main`.
A masked missing response stays out of `nobs()` (likelihood rows only); a
zero-weight observed row stays in.

## Tests of the tests

A weight of 0.5 counts as one BIC row, not as 0.5. `AICc` follows `nobs()`,
so a zero-weight row changes `AICc` when `AIC` matches. The include-missing
case expects 19 likelihood rows, not 20 retained rows.

## What did not go smoothly

The include-missing test expected `nobs() == 20`. The stored likelihood-row
count is 19: the masked response is not a likelihood row, and the five
zero-weight observed rows are. The expectation now matches that count.

## Team learning and process improvements

None.

## Design-doc updates

None. Missing-response `nobs()` stays the likelihood-row count already
described in `docs/design/149-missing-data-design.md`.

## pkgdown/documentation updates

`?model-fit-extractors` and the 0.8.1 `NEWS` bullet now state rule A.
`devtools::document()` was not run; the Rd paragraph was edited to match the roxygen.

## GitHub issue maintenance

Comment on #1712 after push. Do not close #1699 or #1895. Recommend that
#1984 carry the BIC change and that Shinichi close this PR later.

## Known limitations and next actions

#1878 still changes `nobs()`. The ledger files already committed on this
branch were left untouched.
