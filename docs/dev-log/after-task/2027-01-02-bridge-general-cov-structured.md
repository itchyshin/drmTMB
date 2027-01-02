# After-Task Report: Wave-1 Bridge Promotion for `general_covariance_structured`

## Task goal

Promote `general_covariance_structured` on the `r_bridge_status` axis from `"experimental"` to `"partial"` under `docs/design/192-capability-comparison-regeneration.md`, backed by an unopted non-interactive `Rscript` check and live `engine = "tmb"` vs `engine = "julia"` `relmat(1 | id, K = K)` receipts across Gaussian, Poisson, NB2, and Gamma (`Refs #544`).

## Files created or changed

- `R/julia-bridge.R`: set `r_bridge_status = "partial"` for `general_covariance_structured`, appended the 2027-01-02 Wave-1 receipt to `claim_boundary`, and updated `next_action`.
- `tests/testthat/test-julia-general-cov-bridge.R`: added offline registry/TSV contract locks, unopted non-interactive `Rscript` launch check, and live Gaussian, Poisson, NB2, and Gamma `relmat(1 | id, K = K)` parity checks (`coef`, `logLik`, `vcov` SE, `sdpars`, population-level `fitted()`/`residuals()`/`predict()`).
- `docs/dev-log/dashboard/julia-capabilities.tsv`, `inst/extdata/julia-capabilities.tsv`, and `inst/extdata/env-skip-census.tsv`: regenerated (`37` capability rows; `2290` skip sites).
- `news/bridge-general-cov-structured-0102c.md` and `docs/dev-log/check-log.d/2027-01-02-bridge-general-cov-structured.md`: added news fragment and check-log shard.

## Checks run and exact outcomes

- TDD RED against unmodified `origin/main` (`b1fdebcab`): `test-julia-general-cov-bridge.R` failed `5` assertions (`PASS=6 FAIL=5 ERR=0 SKIP=1`).
- Totoro static guards (`R 4.6.1`, `taskset -c 264-271`, `OPENBLAS_NUM_THREADS=1`): `tools/write-julia-capability-comparison.R` (`37` rows), `tools/write-env-skip-census.R --check` (`2290` sites), and `tools/run-source-tree-tests.R --check` (`53` files) all exited `0`.
- Totoro offline 6-file suite (`8 s`): `test-julia-general-cov-bridge.R`, `test-julia-registry-vs-comparison.R`, `test-julia-gate-vs-engine.R`, `test-parity-matrix.R`, `test-parity-scoreboard.R`, and `test-parity-honesty.R` passed `410`, failed `0`, errored `0`, warned `1` (pre-existing `beta()` deprecation), skipped `6`.
- Totoro live run (`NOT_CRAN=true DRMTMB_JULIA_TESTS=true`, `taskset -c 264-271`, `JULIA_NUM_THREADS=1`, `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `TMB::openmp(1L)`, `DRModels.jl b47e86c04` / Julia `1.10.12`, `196 s`): `test-julia-general-cov-bridge.R` passed `53`, failed `0`, errored `0`, warned `0`, skipped `0`.

## Consistency audit

Both `drm_julia_capability_comparison()` and `inst/extdata/julia-capabilities.tsv` report `r_bridge_status = "partial"` and `claim_status = "covered"` for `general_covariance_structured`. No sibling `r_bridge_status` entries or runtime model handlers changed.

## Tests of the tests

Confirmed `test-julia-general-cov-bridge.R` failed `5` assertions on `origin/main` before promoting the row and passed all `53` live assertions (including the bare `Rscript --no-init-file` launch without `DRMTMB_JULIA_TESTS` or `NOT_CRAN`) once `R/julia-bridge.R` and `inst/extdata/julia-capabilities.tsv` were updated.

## What did not go smoothly

The first live test draft compared `fitted()` and `residuals()` against native `engine = "tmb"` within `1e-5` and failed `8` checks across the four families (differences `0.71000` Gaussian, `1.73754` Poisson, `0.48111` NB2, `1.15514` Gamma) because those `relmat()` routes return population-level fitted values (modes at zero) when `conditional_structured` is absent, as already documented in `R/julia-bridge.R`. Updated the test and `claim_boundary` to record that boundary without altering runtime behaviour.

## Team learning and process improvements

Match `fitted()`/`residuals()` assertions in bridge tests to whether the specific route exports `conditional_structured` rather than assuming conditional BLUP parity across all `relmat()` families.

## Design-doc updates

None required; `docs/design/192-capability-comparison-regeneration.md` already defines this Wave-1 promotion bar.

## pkgdown/documentation updates

Added `news/bridge-general-cov-structured-0102c.md`; no roxygen or `_pkgdown.yml` changes needed.

## GitHub issue maintenance

Local-only hold in effect (`Refs #544`); zero GitHub writes performed.

## Known limitations and next actions

Conditional BLUP `fitted()` / `residuals()` parity remains gated on exporting `conditional_structured`, and lifting `r_bridge_status` from `"partial"` to `"supported"` awaits structured Wald `sd` `confint()` target parity and cellmap-joined `parity-intervals.tsv` receipts. Push `antigravity/bridge-general-cov-structured-0102f` as its own draft PR when authorized.
