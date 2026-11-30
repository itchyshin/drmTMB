# After Task: Prior-table C17/C14 source receipt refresh

## Goal

Restore the current-source C17/C14 compatibility evidence required by PR #1954
after the prior-table change updated `R/drmTMB.R`.

## Implemented

The committed compatibility runner was run on clean source `9418aafa711b9b6af572a3c21509fd14ef9802ab`. All 12 attempts passed across the three retained cells. The maximum absolute change in mean tau relative error from the prior receipt was `3.23e-11`, within the established `1e-10` comparison tolerance. The model-15 fingerprint and certified claim boundary were preserved.

## Mathematical Contract

No model equation, likelihood, prior parameterization, or supported route changed. This refresh remeasures only the three existing ordinary zero-one-beta compatibility cells.

## Files Changed

The C17/C14 compatibility manifest now references the new raw attempts, provenance, and summary under `docs/dev-log/implementation-recovery/2026-11-30-pr1954-9418-c17-c14-refresh/`. The recovery directory preserves those outputs and a clean-source marker. The generator reported no other generated outputs changed. This check-log shard and report record the work.

## Checks Run

- Exact-source C17 runner: exit 0; 12/12 attempts passed; 5m44s.
- `python3 tools/capability_ledger.py --check`: pass.
- `python3 tools/capability_ledger.py --check-c14-receipt-equivalence`: pass, including current-source C17 compatibility.
- `tools/tests/test_capability_ledger.py`: 92 tests passed.
- CI receipt wiring, receipt-staleness, profile reconcilers, promotion, guard, profile-truth, and C17 recertification Python tests: passed.
- Profile-truth manifest: pass, 30 rows.
- Capability runtime: pass, 18 routes verified; G0/G1/G2 were zero.
- `tools/tests/test_codecov_workflow.py`: one macOS-only temporary-path symlink assertion failed (`/var` versus resolved `/private/var`). The GitHub workflow runs this guard on Ubuntu; current-head GitHub rerun remains necessary.

## Tests Of The Tests

The previously stale source-blob assertion failed before the receipt refresh. It now passes after binding the manifest to the new runner provenance and source blobs. No test expectations or thresholds were changed.

## Consistency Audit

The authenticated model-15 fingerprint and claim boundary remain unchanged. The rerun summary values agree with the prior receipt within `3.23e-11`. No MSPL behavior or prior-table production code was edited in this repair.

## GitHub Issue Maintenance

No separate issue was changed. The failure and evidence are tracked in PR #1954 and the check-log shard.

## What Did Not Go Smoothly

The local macOS path alias causes the Codecov workflow guard's final temporary-directory assertion to fail locally. This is separate from the C17 receipt check that failed in the active Ubuntu workflow. The current GitHub run has not finished, so its remaining shard outcomes and final logs are unknown.

## Team Learning

When a source-file blob changes outside a capability's fingerprinted anchors, refresh only the committed narrow compatibility runner and its provenance rows. Keep the fingerprint fixed and compare the stored summary within its documented tolerance.

## Known Limitations

This is a local receipt refresh, not a green GitHub run or full PR acceptance. It does not establish any broader zero-one-beta claim.

## Next Actions

Commit and push this evidence-only repair to PR #1954, then verify all required current-head checks and the review gate before considering merge.
