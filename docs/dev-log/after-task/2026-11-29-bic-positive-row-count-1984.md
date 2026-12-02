# 2026-11-29 — BIC positive-row count on #1984

## Task goal

Switch PR #1984 from a Schwarz sample size equal to the sum of positive
likelihood weights to the count of rows with weight > 0. Leave `nobs()` as
the full row count.

## Files created or changed

- `R/methods.R` — `drm_bic_nobs()` returns `sum(w > 0)` on the likelihood rows.
- `tests/testthat/test-fix-1129-bic-effective-n.R` — expectations follow rule A.
- `docs/dev-log/check-log.d/2026-11-29-bic-positive-row-count-1984.md`

## Checks run and exact outcomes

Touched file: 3 tests, 17 expectations, 0 failures, 2 optimizer-preset
warnings. Full `devtools::test()` was not run.

## Consistency audit

`nobs()` is unchanged. `BIC()` no longer treats a weight of 2 as two rows.
The same count is the BIC rule to keep on #1712 and #1878. This PR should
carry the BIC change; the other two can be closed later.

## Tests of the tests

The uniform-weight case expects `BIC` to disagree with a duplicated-row fit,
and the recovered effective n is 30 rather than `sum(weights) = 60`. A
non-unit weight of 0.5 still counts as one row.

## What did not go smoothly

Nothing in the fit path. The previous test expected weight 2 to match
replication on `BIC`, which is the sum-of-weights rule this decision replaces.

## Team learning and process improvements

None.

## Design-doc updates

None. This does not change the likelihood, the formula grammar, or the
meaning of a weight. It changes only the BIC penalty's n.

## pkgdown/documentation updates

No user-facing prose change on this branch. `nobs()` and `BIC()` help text
on #1712 and #1878 is updated there.

## GitHub issue maintenance

Comment on #1984 after push. Do not close #1699, #1863, or #1895.

## Known limitations and next actions

#1712 and #1878 still need the same BIC count, with their `nobs()` changes
removed. Shinichi chooses which PR to merge. Recommend keeping #1984.
