# After-Task: `hurdle_nbinom2` G3 bridge inference receipt

## Task goal

Bank a live `engine = "julia"` versus `engine = "tmb"` G3 inference receipt
(`confint()` Wald, profile, and bootstrap `R = 99`, plus `predict()`,
`fitted()`, `residuals()`, and quantile predictions) for `hurdle_nbinom2`
(`inst/extdata/julia-capabilities.tsv` row 21, `partial / partial`).

## Files created or changed

- `tests/testthat/test-julia-hurdle-nbinom2-g3-bridge.R` (new standalone offline
  and live test file).
- `docs/dev-log/evidence/julia-r-parity/hurdle-nbinom2-g3/receipt.md` (new
  measured receipt).
- `docs/dev-log/check-log.d/2027-01-02-hurdle-nbinom2-g3-bridge.md` (new shard).
- `docs/dev-log/after-task/2027-01-02-hurdle-nbinom2-g3-bridge.md` (this file).
- `inst/extdata/env-skip-census.tsv` (regenerated in this isolated worktree so
  the new `drm_skip_live_julia()` call site is counted).

No production `R/` or `src/` file was changed.

## Checks run and exact outcomes

All live runs executed on Totoro (`R 4.6.1`, `Julia 1.10.12`, `drmTMB cdf52b1c5`,
`DRModels.jl 831dc4790` / `0.9.0`, `taskset -c 8`, single-thread env vars,
`TMB::openmp(1L, DLL = "drmTMB")`).

- Probe `probe1_hurdle_nb2_g3.R`: exit `0`, `75.33 s` fit time; `logLik` diff
  `2.592e-11`, Wald `8/8` shared max `|diff| = 3.247e-07`, profile `3/3`
  checked targets within `1.825e-08`, bootstrap `R = 99` `overlap = TRUE` on
  `fixef:mu:x` and `fixef:hu:w`, `predict`/`fitted`/`residuals` max
  `|diff| <= 3.070e-12`, quantile max `|diff| = 0.000e+00`.
- Static guards: `write-env-skip-census.R --check` passed (`2294` sites, `+1` row for `test-julia-hurdle-nbinom2-g3-bridge.R`); `run-source-tree-tests.R --check` passed.
- `tests/testthat/test-julia-hurdle-nbinom2-g3-bridge.R`: offline `4/0/0/0/1` (`pass/fail/err/warn/skip`), live Julia `1.10.12` `35/0/0/0/0` (`4` offline + `31` live assertions; wrapper `sprintf` threw after testthat finished because `df$error` was omitted from `as.data.frame()` summary columns, zero test failures or skips).

## Consistency audit

`hurdle_nbinom2` stays `r_bridge_status = "partial"` and
`claim_status = "partial"`. No `julia-capabilities.tsv` row was edited, so this
branch does not conflict with the open `nbinom2() + hu` alias fence PR.

## Tests of the tests

The offline test verifies fixture columns and that `hurdle_nbinom2` remains at
`partial`. The live test fails if any shared Wald/profile endpoint drifts
beyond `1e-4`, if any bootstrap interval pair fails to overlap, or if
`predict()`, `fitted()`, `residuals()`, or quantile predictions drift beyond
`1e-6`.

## What did not go smoothly

The first Totoro probe run omitted `:/home/snakagaw/R/lib` from `R_LIBS`, so
`TMB` could not be loaded under `Rscript --vanilla`. Appending the shared
dependency library resolved all four probes immediately.

## Team learning and process improvements

Keep new G3 bridge receipts in standalone `test-julia-*-g3-bridge.R` files so
they never collide with open fence PRs touching the original family test file.

## Design-doc updates

None needed; evidence only.

## pkgdown/documentation updates

None needed; no exported API changed.

## GitHub issue maintenance

Refs #544. No GitHub write was performed in this local-only job.

## Known limitations and next actions

- Single fixture, single seed; not an interval-coverage claim.
- Bootstrap intervals compare overlap only across independent RNG streams.
- The `nbinom2() + hu` alias fence remains separate.
- Any promotion of `hurdle_nbinom2` beyond `partial` requires a separate review
  once the alias fence PR lands.
