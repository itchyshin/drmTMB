# 2027-01-01: fence legacy `nbinom2() + hu` alias on the Julia bridge

## Goal

Retire the legacy `nbinom2() + hu ~ ...` bridge alias on `engine = "julia"` on a local branch off PR #2327 (`de0424ad2`) so `engine = "julia"` refuses `nbinom2()` with `hu` before Julia starts, matching native `engine = "tmb"`, and directs callers to `family = truncated_nbinom2()` with `hu ~ ...`.

## Changes

- `R/julia-bridge.R`: added `drm_julia_refuse_nbinom2_hu_alias(formula, family_type)` and called it in `drmTMB_julia_bridge()` and `drmTMB_julia_structured_bridge()` before structured dispatch and Julia startup. Plain `nbinom2() + hu` aborts with class `drmTMB_julia_nbinom2_hu_alias_unsupported` pointing to `truncated_nbinom2()` + `hu ~ ...` (or `nbinom2()` + `zi ~ ...`). Mixing `zi` and `hu` on `nbinom2()` also aborts before Julia starts while keeping the `` `zi` and `hu` cannot both be specified `` message. Updated the `hurdle_nbinom2` `syntax` and `next_action` entries in `drm_julia_capability_comparison()`.
- `docs/dev-log/dashboard/julia-capabilities.tsv` and `inst/extdata/julia-capabilities.tsv`: regenerated via `Rscript tools/write-julia-capability-comparison.R` (37 rows, byte-identical).
- `tools/write-parity-matrix.R` and `tests/testthat/test-parity-matrix.R`: updated `hurdle_nbinom2`'s `bridge_family` in `pm_modifier_routes()` / `pm_test_modifier_routes()` from `"nbinom2"` to `"truncated_nbinom2"`.
- `tests/testthat/test-julia-family-hurdle_nbinom2.R`: added offline tests verifying the pre-Julia refusal for `nbinom2() + hu` (fixed effects, random effects, and `zi + hu`) and confirming native `engine = "tmb"` refuses the same call.

## Verification (Totoro, 1 core, `OPENBLAS_NUM_THREADS=1`, R 4.6.1, Julia 1.10.12)

- `python3 tools/capability_ledger.py --check`: OK (31 generated outputs).
- `python3 tools/capability_ledger.py --check-c14-receipt-equivalence`: OK (C17 PASS).
- `Rscript tools/write-env-skip-census.R --check`: OK (2268 skip call sites).
- `Rscript tools/run-source-tree-tests.R --check`: OK (53 files).
- Offline bridge/ledger testthat suite (11 files, `DRM_JL_PATH` unset): 606 passed, 0 failed, 0 errors, 5 skipped, 1 warning (`6s`), including `test-parity-matrix.R` (180/180), `test-julia-gate-vs-engine.R` (166/166), and `test-julia-dpar-scope-fence.R` (144/144).
- Live Julia 1.10.12 bridge testthat suite (5 files):
  - `test-julia-family-hurdle_nbinom2.R`: 80 passed, 0 failed (`165.2s`, including offline alias-fence assertions and live hurdle `fitted`/`residuals` agreement `7.667e-13`).
  - `test-julia-family-truncated_nbinom2.R`: 33 passed, 0 failed (`44.5s`).
  - `test-julia-prediction-scales.R`: 85 passed, 0 failed (`70.6s`; stored legacy hurdle object simulation stays intact).
  - `test-julia-predict-default-dpar.R`: 17 passed, 0 failed (`73.3s`).
  - `test-julia-family-zi_nbinom2.R`: 40 passed, 1 failed (`58.6s`; the single failure is the pre-existing stale `(1 | g)` refusal regex on `err_ranef` from `#1551` before Julia boots; `err_zi_and_hu` passed against the new R-side fence).

## Scope boundary

Only `nbinom2() + hu` is fenced on `engine = "julia"`. `poisson() + hu` is left untouched (out of scope for this slice), stored legacy `drmTMB_julia` objects in `R/julia-simulate.R` keep backward-compatible simulation dispatch, and `hurdle_nbinom2` stays `r_bridge_status = partial` / `claim_status = partial` until the companion `DRModels.jl` G3 interval cell lands and a separate promotion pass runs. Refs #544, Refs #2327.
