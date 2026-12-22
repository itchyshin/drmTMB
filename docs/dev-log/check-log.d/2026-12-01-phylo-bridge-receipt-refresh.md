# Phylogenetic bridge receipt refresh

## Claim

The merged-main prior-table source no longer matches the saved no-prior bridge receipt. A source-pinned rerun restores the receipt-staleness guard without changing model code.

## Source and execution

- drmTMB: `209c61abbc913ce286348dde16d60ff56df6a270`.
- DRM.jl: `5b5b7e25ea228d3f1ed121045e493f656d99dba3` in a clean isolated clone.
- R 4.6.0; Julia 1.13.4; bridge runner elapsed 57.159 seconds.
- Eight checks passed for 12 labels and 72 rows. Receipt self-test rejected all 12 deliberate mutations.
- Exact run details: `docs/dev-log/priors-lane-20261105/release-default-bridge-recheck/refresh-20261201-run.json`.

## Follow-up checks

- `DRM_JL_PATH=/Users/z3437171/.codex/evidence/psi-validation-20261201/drmjl-source-5b5b7e25 bash tools/ci-receipt-staleness.sh`: PASS for 68/68 R hashes, 127/127 DRM.jl hashes, the runner, and the current receipt.
- The ordinary GitHub job has no `DRM_JL_PATH`, so its output marks the Julia-side entries unverified; the explicit local run supplies the pinned clean clone and verifies all of them.
- `Rscript tools/check-julia-phylo-labels-receipt.R docs/dev-log/priors-lane-20261105/release-default-bridge-recheck/current.json --current --self-test`: PASS; 12/12 deliberate mutations rejected.
- The receipt comparison retained the previous R 4.6.1 result. Fixture-input differences were at most `4.45e-16`; fitted-output differences were at most `7.11e-14`.
- `git diff --check`: PASS.

This is a receipt refresh for one no-prior bridge fixture. It does not establish broad R/Julia parity or Psi-prior support. No model code, release, or foreign worktree was changed.
