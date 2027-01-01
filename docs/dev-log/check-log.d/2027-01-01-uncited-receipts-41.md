# 2027-01-01: Uncited scoreboard receipts pass 2 and L86 correlated Gamma animal q2 pre-Julia refusal (Job 41)

- Branch: `antigravity/uncited-receipts-2-0101` (built on `c2f3b47bd`, local only until push go)
- Scope:
  - Fixed the `L86` silent correlation-drop defect in `drm_julia_gamma_animal_sd_slope_route_admitted()` (`R/julia-bridge.R`) by returning `FALSE` when `term$covariance_label` is non-empty, so labelled `animal(1 + x | p | id)` is refused pre-Julia by the registered `structured_marker_slope` gate (`drm_julia_refuse_marker_slope_unsupported()`) while unlabelled `animal(1 + x | id)` stays admitted.
  - Wired `L86` (`Gamma animal correlated q2 (intercept + slope) with coefficient-specific SDs (native only)`) in `tools/write-parity-matrix.R` to `gate_ids = "structured_marker_slope"` citing the live Totoro refusal receipt `gamma_animal_corr_q2_sd_fence` in `DRModels.jl` `docs/dev-log/evidence/parity-classc.tsv:39`.
  - Added TDD tests in `tests/testthat/test-julia-marker-slope-guard.R` and `tests/testthat/test-parity-scoreboard.R`, and hardened `tests/testthat/test-parity-matrix.R` so the pending-row check stays active both before and after all 22 `DRModels.jl` capability rows are matched.
  - Regenerated `inst/extdata/env-skip-census.tsv`, `docs/design/parity-matrix.md`, and `docs/design/parity-scoreboard.md` (base pin `da8b3f871`), and verified the full combined preview built on Job 37 (`15fbbf685` @ `458feec64`) with `DRModels.jl` `antigravity/uncited-receipts-jl-0101`: `native_Julia` `UNCITED` `22 -> 0`, bridge `UNCITED` `12 -> 11` (`REFUSED` `10 -> 11`), total `UNCITED` `34 -> 11 of 201`, `0` contradictions, `0` defects.
- Verification:
  - Totoro TDD RED: `test-julia-marker-slope-guard.R` (`42 pass / 2 fail`), `test-parity-scoreboard.R` (`62 pass / 2 fail / 2 skip`).
  - Totoro live `L86` refusal + positive control under Julia `1.10.12` (`OPENBLAS_NUM_THREADS=1`, 1 core): labelled `animal(1 + x | p | id)` refused pre-Julia; unlabelled `animal(1 + x | id)` fitted (`conv=0`, `ll=-178.044002`, `drmtmb_code_hash=182aff7c`).
  - Totoro TDD GREEN targeted suite (at-pin `da8b3f871` + offline + combined preview): all targeted tests green, `write-parity-scoreboard.R` byte-identical across two runs, `parity-honesty-gate.R` `defect=0`, `run-source-tree-tests.R --check` pass, `parity_ledger.py` `CLOSURE: PASS`.
