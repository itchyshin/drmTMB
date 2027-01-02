# After-Task: refresh stale phylo REML rows in `bridge-parity-smoke-status.tsv`

## Task goal

Replace stale June 2026 notes on the three Ayumi phylo REML rows of
`docs/dev-log/dashboard/bridge-parity-smoke-status.tsv` with live same-target
`engine = "tmb"` versus `engine = "julia"` measurements on `drmTMB cdf52b1c5`
and `DRModels.jl 831dc4790` (`0.9.0`).

## Files created or changed

- `docs/dev-log/dashboard/bridge-parity-smoke-status.tsv` (updated factual
  columns on rows `ayumi_bridge_gaussian_phylo_mean_reml`,
  `ayumi_bridge_gaussian_sigma_phylo_reml`, and
  `ayumi_bridge_gaussian_mu_sigma_phylo_reml`; all `bridge_status` remain
  `experimental`).
- `tests/testthat/test-julia-smoke-phylo-reml-parity.R` (new standalone
  offline and live test file).
- `docs/dev-log/evidence/julia-r-parity/reml/bridge-smoke-reml-q1-receipt.md`
  (new receipt covering all 6 ML and REML cells).
- `docs/dev-log/check-log.d/2027-01-02-bridge-smoke-status-reml-q1.md` (new
  shard).
- `docs/dev-log/after-task/2027-01-02-bridge-smoke-status-reml-q1.md` (this
  file).
- `inst/extdata/env-skip-census.tsv` (regenerated in this isolated worktree).
- `tools/source-tree-tests.txt` (updated via `tools/run-source-tree-tests.R --update`, `+1` line for `test-julia-smoke-phylo-reml-parity.R`).

No production `R/` or `src/` file was changed.

## Checks run and exact outcomes

All live runs executed on Totoro (`R 4.6.1`, `Julia 1.10.12`, `drmTMB cdf52b1c5`,
`DRModels.jl 831dc4790` / `0.9.0`, `taskset -c 11`, single-thread env vars,
`TMB::openmp(1L, DLL = "drmTMB")`).

- Probe `probe4_smoke_reml_q1.R`: exit `0`; all 6 phylo ML/REML cells matched
  within `|d_logLik| <= 1.315e-10`, `max|d_coef| <= 8.654e-07`,
  `max rel SE <= 1.312e-06`, exact `df`, `sdpars`, and `corpars`.
- Static guards: `write-env-skip-census.R --check` passed (`2296` sites, `+3` rows); `run-source-tree-tests.R --check` passed (`54` files, `+1` line).
- `tests/testthat/test-julia-smoke-phylo-reml-parity.R`: offline `4/0/0/0/1` (`pass/fail/err/warn/skip`), live Julia `1.10.12` `26/0/0/0/0` (`119 s`, `4` offline + `22` live assertions).

## Consistency audit

All three updated rows retain `bridge_status = "experimental"`. The obsolete
`r_bridge_warns_and_forwards_ML` text on `ayumi_bridge_gaussian_phylo_mean_reml`
and `live_bridge_smoke_green_native_same_target_parity_missing` text on the two
sigma-phylo REML rows now reflect current `origin/main` behaviour.

## Tests of the tests

The offline test reads `bridge-parity-smoke-status.tsv` when present (skipping
cleanly in build tarballs where `docs/` is ignored) and verifies the three rows
keep `bridge_status = "experimental"`. The live test enforces `|d_logLik| < 1e-6`,
`max|d_coef| < 1e-4`, `max rel SE < 1e-4`, and the `#2311` bootstrap refusal.

## What did not go smoothly

The coupled `mu_sigma_phylo_{ml,reml}` route returned population-level
`fitted()` and `residuals()` (differences `1.554` and `1.557` vs native TMB),
and `DRModels.jl` emitted a warning on all three REML fits that stored profile
intervals evaluate the ML likelihood rather than the REML likelihood. Both are
recorded explicitly in the receipt and TSV notes.

## Team learning and process improvements

Periodic refreshes of `bridge-parity-smoke-status.tsv` catch stale blocker
labels after major bridge merges like `#2318` and `#2311`.

## Design-doc updates

None needed; evidence and dashboard notes only.

## pkgdown/documentation updates

None needed; no exported API changed.

## GitHub issue maintenance

Refs #544, #2311. No GitHub write was performed in this local-only job.

## Known limitations and next actions

- Single fixture per model shape; not an interval-coverage claim.
- Aligning conditional `fitted()` semantics on coupled `mu_sigma_phylo` and
  implementing DRModels.jl coupled bootstrap remain future engine work.
- `bridge_status` stays `experimental` across all three rows.
