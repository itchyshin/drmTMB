# After-task: skew_normal bare-nu live evidence on the Julia bridge

## Task goal

Re-measure live the `skew_normal` shape with `nu` omitted, which the ledger row said had been blocked, and record it.

## Files created or changed

- `R/julia-bridge.R`: the `fe_skew_normal` row's claim boundary (one sentence replaced).
- `inst/extdata/julia-capabilities.tsv`, `docs/dev-log/dashboard/julia-capabilities.tsv`: regenerated with `tools/write-julia-capability-comparison.R`.
- `tests/testthat/test-julia-family-skew_normal.R`: live bare-nu block and a ledger-wording block.
- `news/julia-skew-normal-bare-nu-evidence.md`, `docs/dev-log/check-log.d/2026-12-31-skew-normal-bare-nu-evidence.md`.

## Checks run

See the check-log shard and the pull request body.

## Consistency audit

Searched `R/` and `tests/` for "attempted here and BLOCKED" and "bare-nu": only the row used the first phrase. The existing offline payload block already pins the `nu` label entry.

## Tests of the tests

The ledger-wording block fails against the old row text. The live block compares against native values computed in the same session.

## What did not go smoothly

Nothing beyond remote environment setup, already recorded for the sibling cumulative_logit entry.

## Team learning

An offline payload check is not the live check; the row had carried that gap since September.

## Design-doc updates

None.

## pkgdown and documentation updates

None.

## GitHub issue maintenance

None.

## Known limitations and next actions

- Row status unchanged; skew-normal random effects stay out of scope.
- This and the cumulative_logit pull request edit adjacent lines of `R/julia-bridge.R`; the second to merge needs a trivial rebase and a TSV regeneration.
