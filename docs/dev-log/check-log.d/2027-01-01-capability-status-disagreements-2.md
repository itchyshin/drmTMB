# Check Log: Capability-Status Disagreements Round 2 Audit, Ledger Accuracy, and REAL-GAP Specs (2027-01-01)

## Goal

Audit the 10 remaining `capability-status-join.md` status-word disagreements from Job 36 (`Refs #544`, `Refs #1113`). Leave the 6 Shinichi-owned `DECISION` / skip rows untouched, re-verify live two-engine evidence on Totoro for all 4 `REAL-GAP` rows, repair stale family/route descriptions in `docs/design/capability-status.md` and `tools/write-parity-matrix.R` with TDD assertions in `tests/testthat/test-parity-matrix.R`, rerun all three parity generators and `tools/parity-honesty-gate.R` on a disposable combined preview (`2fd2494a1` + Job 42 pinned to `4e17c12a5` + Job 42), and record exact `REAL-GAP` implementation specs.

## Commands Run

- `Rscript --no-init-file tools/run-source-tree-tests.R --check` (Mac Studio): `53 files` in sync.
- `Rscript --no-init-file tools/write-env-skip-census.R --check` (Mac Studio): `2268 skip call sites` in sync (`0` diff).
- `python3 tools/capability_ledger.py --check` (Mac Studio): `OK (31 generated outputs)`.
- `testthat::test_file("tests/testthat/test-parity-matrix.R")` (Totoro, R 4.6.1, `OPENBLAS_NUM_THREADS=1`): verified RED (`5` expected failures, `212` passes) before updating `docs/design/capability-status.md` and `tools/write-parity-matrix.R`, then GREEN at-pin (`234/0`, `0` skips) and offline (`217/0`, `2` at-pin skips), alongside `test-parity-scoreboard.R` (`47/0` at-pin, `32/0` offline), `test-parity-fenced-boundaries.R` (`22/0`), and `test-env-skip-census.R` (`5/0`) (`308/0` total at-pin).
- `tools/write-parity-matrix.R`, `tools/write-parity-scoreboard.R`, `tools/write-capability-status-join.R`, and `tools/parity-honesty-gate.R` on the disposable combined preview (`drmTMB` merge tree `c234d412e` pinned to `DRModels.jl` `f345846a1`) on Totoro: all three generators succeeded (`67` matrix/scoreboard rows, `18 GREEN`, `32 of 67` `RECEIPT`, `0` contradictions; `10` status disagreements across `45` matched rows: `6` `DECISION`/fenced + `4` verified >40-line `REAL-GAP` / taxonomy rows); `parity-honesty-gate.R` reported `HONESTY: green=18 fenced=9 owner_decision=4 cited_partial=2 cited_limited=11 uncited=23 defect=0` (`exit 1` solely from the `22` `drmTMB`-only SD rows plus `Hurdle NB2` owned by sibling Job 41, with `0` `DEFECT` and `0` `UNCITED` across all `10` disagreement rows).

## Claim Boundary

Clarifies runtime-admitted (`10 of 16`, noting `mc-0037` `beta_binomial`, `mc-0063` `binomial`, and `mc-0544` `tweedie` still lag as `rejected_by_design` in `cells.tsv`) versus runtime-rejected (`6 of 16`) non-Gaussian phylogenetic mean families in `docs/design/capability-status.md`, records both `nbinom2` (`mc-0421`) and `zero_one_beta` (`mc-0593`) scale-axis phylo support plus `mc-0426` (`not_implemented`) and live bridge behaviour on `Non-Gaussian phylogenetic location-scale`, updates `q4 PLSM` ML convergence provenance (`0.9.0`) and `Missing-response handling` route accounting in `tools/write-parity-matrix.R`, and leaves `parity-scoreboard` citation inputs, scorecard actions 9 and 10, and permanent fences untouched.
