# After-Task Report: Wave-1 Bridge-Axis Promotion for `gaussian_phylo_mean`

## Task goal

Lift `gaussian_phylo_mean` (`bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1), family = gaussian(), engine = "julia"`) on the bridge axis from `r_bridge_status = "experimental"` to `"partial"` (`docs/design/192`), updating the stale Sept 2026 `3.491e-03` SE failure boundary with converged 64-tip `SE_PASS`, unopted non-interactive `Rscript`, and `fixef:mu:x` profile/bootstrap parity evidence (`Refs #544`).

## Files created or changed

- `R/julia-bridge.R`: updated `gaussian_phylo_mean` `r_bridge_status` (`"experimental"` to `"partial"`), `claim_boundary`, and `next_action` while keeping `claim_status = "covered"` and `"NOT interval coverage"` intact.
- `inst/extdata/julia-capabilities.tsv` and `docs/dev-log/dashboard/julia-capabilities.tsv`: regenerated from `drm_julia_capability_comparison()`.
- `tests/testthat/test-julia-gaussian-phylo-mean-bridge.R`: added offline status lock and live unopted non-interactive `Rscript`, 64-tip point/SE/`sdpars`/`fitted`/`residuals`, profile CI, and bootstrap CI parity checks.
- `inst/extdata/env-skip-census.tsv`: regenerated via `tools/write-env-skip-census.R`.
- `news/bridge-gaussian-phylo-mean-0102.md` and `docs/dev-log/check-log.d/2027-01-02-bridge-gaussian-phylo-mean.md`: recorded news bullet and check-log shard.

## Checks run and exact outcomes

- TDD RED phase on Totoro against `origin/main` (`eaf5c5f59`): `test-julia-gaussian-phylo-mean-bridge.R` failed `5` assertions (`0` errors).
- TDD GREEN phase on Totoro (`R 4.6.1`, Julia `1.10.12`, `OPENBLAS_NUM_THREADS=1`, 1 core): offline 5-file suite (`367` passed, `0` failed, `6` skipped in `1.35s`, including `test-julia-gate-vs-engine.R` Phase 1.5 lock) and live `test-julia-gaussian-phylo-mean-bridge.R` (`23` passed, `0` failed, `0` errors in `111.00s`) passed (`fixef` `2.485e-09`, `logLik` `1.705e-13`, SE `2.621e-07` rel, `sdpars` `0.40507`, `fitted`/`residuals` `2.590e-09`, profile CI `2.143e-08` rel, bootstrap overlap `TRUE`).
- Static guards: `tools/write-julia-capability-comparison.R` byte-equality check across both TSV copies, `tools/write-env-skip-census.R --check`, and `tools/run-source-tree-tests.R --check` all exited `0`.

## Consistency audit

Checked `test-julia-gate-vs-engine.R` Phase 1.5 assertions (`all(phase15$claim_status == "covered")`, `!any(phase15$r_bridge_status == "intentional_error")`) and `tools/write-parity-matrix.R` `tsv_line("gaussian_phylo_mean")` citation anchor; all remain intact. Verified zero stale syntax matches (`rg "meta_gaussian|tau ~|rho ~|meta_known_V" R/julia-bridge.R tests/testthat/test-julia-gaussian-phylo-mean-bridge.R`).

## Tests of the tests

Verified `5` RED failures prior to updating `R/julia-bridge.R`, and verified unit-height tree scaling (`max(diag(ape::vcv.phylo(tr64))) == 1`) so raw branch-length SD and correlation-scale phylo SD test identical estimands.

## What did not go smoothly

Stored conditional `predict()` without `newdata` intentionally errors on structured bridge fits because random-effect payloads are not retained; documented that boundary in `claim_boundary` and compared `fitted()` and `residuals()` instead.

## Team learning and process improvements

`docs/design/capability-status.md` and `R/julia-bridge.R` can drift when an engine conditioning fix turns a historical `SE_FAIL` receipt into `SE_PASS`; update both surfaces with re-runnable tests.

## Design-doc updates

None required; preserves existing `docs/design/192-capability-comparison-regeneration.md` and `docs/dev-log/plan/2026-09-01-bridge-promotion-wave1.md` rules.

## pkgdown/documentation updates

No roxygen or `_pkgdown.yml` changes required; added `news/bridge-gaussian-phylo-mean-0102.md`.

## GitHub issue maintenance

Local-only hold in effect (`Refs #544`); zero GitHub writes performed.

## Known limitations and next actions

`r_bridge_status` stops at `"partial"` (not `"supported"`) because `confint(method = "wald")` on `engine = "julia"` omits `sd:mu:phylo(1 | species)` (`only_tmb = 1`, awaiting the structured Wald SD target decision). Small-`ntip` interval failure-rate caveats and `"NOT interval coverage"` remain unchanged.
