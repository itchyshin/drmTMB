# After-task: hurdle NB2 fitted evidence on the Julia bridge

## Task goal

Check whether the ledger row `hurdle_nbinom2` still describes a real `fitted()` and `residuals()` gap on `engine = "julia"`, and update the evidence if not.

## Files created or changed

- `R/julia-bridge.R`: the `hurdle_nbinom2` row's claim boundary and next action (text only).
- `tests/testthat/test-julia-family-hurdle_nbinom2.R`: the "declared gap" test is now an agreement test.
- `news/julia-hurdle-nbinom2-fitted-evidence.md`, `docs/dev-log/check-log.d/2026-12-31-hurdle-nbinom2-fitted-evidence.md`.

## Checks run

See the check-log shard.

## Consistency audit

Searched `R/` and `tests/` for the phrases "fitted() and residuals() DIVERGE", "zi_nbinom2 leaf" and "FITTED_MAXDIFF". Only the row and this test used them. The row stays `partial`: bridge-side inference (G3) and the permissive `nbinom2() + hu` spelling are unchanged.

## Tests of the tests

The old test would fail against current DRModels.jl (it asserted a gap above 1e-3). The new test asserts agreement to 1e-6 and that the old count-component mean is still far from the fitted values.

## What did not go smoothly

The ledger text was edited after the first Totoro sync, so the first run failed two text expectations; a second run after syncing passed.

## Team learning

Sync every edited file before a remote run, not only the first batch.

## Design-doc updates

None.

## pkgdown and documentation updates

None.

## GitHub issue maintenance

None.

## Known limitations and next actions

- The row's generated copies (DRModels.jl `docs/dev-log/evidence/parity-fixtures.tsv`) are not touched here.
- Row promotion beyond `partial` stays blocked on G3.
