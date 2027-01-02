# After-Task: `fe_beta_binomial` G3 bridge inference receipt

## Task goal

Bank a live `engine = "julia"` versus `engine = "tmb"` G3 inference receipt
(`confint()` Wald, profile, and bootstrap `R = 99`, plus `predict()`,
`fitted()`, and `residuals()`) for fixed-effect `beta_binomial()`
(`inst/extdata/julia-capabilities.tsv` row 25, `partial / partial`).

## Files created or changed

- `tests/testthat/test-julia-beta-binomial-g3-bridge.R` (new standalone offline
  and live test file).
- `docs/dev-log/evidence/julia-r-parity/beta-binomial-g3/receipt.md` (new
  measured receipt).
- `docs/dev-log/check-log.d/2027-01-02-beta-binomial-g3-bridge.md` (new shard).
- `docs/dev-log/after-task/2027-01-02-beta-binomial-g3-bridge.md` (this file).
- `inst/extdata/env-skip-census.tsv` (regenerated in this isolated worktree so
  the new `drm_skip_live_julia()` call site is counted).

No production `R/` or `src/` file was changed.

## Checks run and exact outcomes

All live runs executed on Totoro (`R 4.6.1`, `Julia 1.10.12`, `drmTMB cdf52b1c5`,
`DRModels.jl 831dc4790` / `0.9.0`, `taskset -c 9`, single-thread env vars,
`TMB::openmp(1L, DLL = "drmTMB")`).

- Probe `probe2_beta_binomial_g3.R`: exit `0`, `62.60 s` fit time; `logLik`
  diff `1.364e-12`, Wald `4/4` shared max `|diff| = 1.211e-08`, profile `4/4`
  `profile_ready = TRUE` and max `|diff| = 3.652e-10` on `mu:x` and `sigma:z`,
  bootstrap `R = 99` `overlap = TRUE` on both targets, `predict`/`fitted`/
  `residuals` max `|diff| <= 6.441e-12`.
- Static guards: `write-env-skip-census.R --check` passed (`2294` sites, `+1` row for `test-julia-beta-binomial-g3-bridge.R`); `run-source-tree-tests.R --check` passed.
- `tests/testthat/test-julia-beta-binomial-g3-bridge.R`: offline `3/0/0/0/1` (`pass/fail/err/warn/skip`), live Julia `1.10.12` `28/0/0/0/0` (`3` offline + `25` live assertions; wrapper `sprintf` threw after testthat finished because `df$error` was omitted from `as.data.frame()` summary columns, zero test failures or skips).

## Consistency audit

`fe_beta_binomial` stays `r_bridge_status = "partial"` and
`claim_status = "partial"`. No `julia-capabilities.tsv` row was edited.

## Tests of the tests

The offline test verifies `success + failure == trials` and that
`fe_beta_binomial` remains at `partial`. The live test fails if any shared
Wald/profile endpoint drifts beyond `1e-4`, if bootstrap intervals fail to
overlap, or if `predict()`, `fitted()`, or `residuals()` drift beyond `1e-6`.

## What did not go smoothly

The first Totoro probe run omitted `:/home/snakagaw/R/lib` from `R_LIBS`, so
`TMB` could not be loaded under `Rscript --vanilla`. Appending the shared
dependency library resolved it.

## Team learning and process improvements

Keep new G3 bridge receipts in standalone `test-julia-*-g3-bridge.R` files so
they avoid conflicts with `test-julia-family-*.R` edits.

## Design-doc updates

None needed; evidence only.

## pkgdown/documentation updates

None needed; no exported API changed.

## GitHub issue maintenance

Refs #544. No GitHub write was performed in this local-only job.

## Known limitations and next actions

- Single fixture, single seed; not an interval-coverage claim.
- Bootstrap intervals compare overlap only across independent RNG streams.
- Random effects, `phylo()`, and REML remain outside this fixed-effect receipt.
- Promotion beyond `partial` can be considered separately alongside the
  companion `DRModels.jl` interval receipt.
