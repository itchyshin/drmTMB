# Check Log: Capability-Status Disagreements Audit and Ledger Projection Fixes (2027-01-01)

## Goal

Reconcile the 13 `capability-status-join.md` status disagreements from the rehearsed dashboard preview (`2fd2494a1` at `DRModels.jl` `4e17c12a5`, `Refs #544`, `Refs #1113`). Fix stale native-R ledger projections in `docs/design/capability-status.md` and `tools/write-parity-matrix.R` where `cells.tsv` has already promoted every constituent cell to `interval_feasible` or better, preserve bridge-axis `green_override` honesty, and leave Shinichi-owned fences and scorecard actions 9 and 10 untouched.

## Commands Run

- `Rscript --no-init-file tools/run-source-tree-tests.R --check` (Mac Studio): `53 files` in sync.
- `Rscript --no-init-file tools/write-env-skip-census.R --check` (Mac Studio): `2268 skip call sites` in sync (`0` diff).
- `python3 tools/capability_ledger.py --check` (Mac Studio): `OK (31 generated outputs)`.
- `testthat::test_file("tests/testthat/test-parity-matrix.R")` (Totoro, R 4.6.1, `OPENBLAS_NUM_THREADS=1`): verified RED before each of the three status flips, then GREEN offline (`204/0`, `2` at-pin skips) and at-pin (`221/0`, `0` skips).
- `test-parity-scoreboard.R` (`47/0` at-pin, `32/0` offline), `test-parity-fenced-boundaries.R` (`22/0`), and `test-env-skip-census.R` (`5/0`) on Totoro: all GREEN (`295/0` total at-pin).
- `tools/write-parity-matrix.R`, `tools/write-parity-scoreboard.R`, and `tools/write-capability-status-join.R` on the combined preview (`2fd2494a1` + `antigravity/status-disagreements-0101` against `4e17c12a5` + `antigravity/status-disagreements-jl-0101` on Totoro): status disagreements dropped from `13` to `10` (`45` matched rows), `18 GREEN`, `0` contradictions, `0` defects.

## Claim Boundary

Reconciles `native_R` status words on `Gaussian phylogenetic random intercept (mean)`, `REML with ordinary random effects (Gaussian mean)`, and `REML bivariate phylogenetic location-scale (q4, all axes)` against `docs/dev-log/dashboard/capability-ledger/cells.tsv`. Adds explicit `green_override` reasons on `Gaussian phylogenetic random intercept (mean)` and `REML bivariate phylogenetic location-scale (q4, all axes)` so neither row overclaims `GREEN` on the bridge axis while `r_bridge_status` remains `experimental`. Does not claim interval coverage, does not touch scorecard actions 9 or 10, and does not alter permanent fences.
