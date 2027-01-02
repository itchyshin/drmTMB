# After-task: cumulative_logit predict evidence on the Julia bridge

## Task goal

Check whether the ledger row `fe_cumulative_logit` still describes a real `predict()` gap on `engine = "julia"`, and correct the evidence if not.

## Files created or changed

- `R/julia-bridge.R`: the `fe_cumulative_logit` row's claim boundary and next action (text only).
- `inst/extdata/julia-capabilities.tsv`, `docs/dev-log/dashboard/julia-capabilities.tsv`: regenerated with `tools/write-julia-capability-comparison.R`.
- `tests/testthat/test-julia-cumlogit-predict.R`: live block also compares explicit `dpar = "mu"` and `fitted()`; new block pins the corrected ledger wording.
- `news/julia-cumulative-logit-predict-evidence.md`, `docs/dev-log/check-log.d/2026-12-31-cumulative-logit-predict-evidence.md`.

## Checks run

See the check-log shard.

## Consistency audit

Searched `R/`, `tests/` and `docs/` for "KNOWN GAP, TRACKED NOT FIXED HERE", "declared, unclaimed gap" and "re-verify the fix landed". Only the `fe_cumulative_logit` row used them in code or tests; `docs/design/parity-matrix.md` and `parity-scoreboard.md` are generated and were not regenerated here.

## Tests of the tests

The offline red-control block in the existing file still fails when the intercept is not dropped. The new ledger-wording block fails against the old row text.

## What did not go smoothly

DRModels.jl dependencies were not instantiated on the remote host, so the first live run errored before reaching the test; `Pkg.instantiate()` fixed it.

## Team learning

A fresh DRModels.jl archive on a remote host needs `Pkg.instantiate()` before the first bridge test.

## Design-doc updates

None.

## pkgdown and documentation updates

None.

## GitHub issue maintenance

None.

## Known limitations and next actions

- Row stays `partial`: no profile or bootstrap interval receipt (G3, G4) for this family.
- `type = "quantile"` (#1198) was not re-measured.
