# After Task: Merged-Main Phylogenetic Bridge Receipt Refresh

## Goal

Restore the drmTMB main-branch receipt-staleness check after the generalized prior-table merge changed hashes in files exercised by the no-prior phylogenetic bridge fixture.

## Implemented

Refreshed the checked-in bridge receipt on drmTMB source `209c61abbc913ce286348dde16d60ff56df6a270`. The bridge runner and model implementation were not changed.

## Mathematical Contract

No likelihood, prior, parameterization, or estimator changed. The refreshed evidence covers the existing no-prior Gaussian phylogenetic location-scale fixture only.

## Files Changed

- `docs/dev-log/priors-lane-20261105/release-default-bridge-recheck/current.json` is the refreshed receipt.
- `pre-prior-table-recert-20261201.json` preserves the previous receipt.
- `refresh-20261201-run.json` binds source pins, software versions, execution outcome, and numerical comparison.
- The same directory's README explains the refresh and its claim boundary.
- This report and `docs/dev-log/check-log.d/2026-12-01-phylo-bridge-receipt-refresh.md` record the work.

## Checks Run

The pinned bridge runner passed 8 checks for 12 labels and 72 rows in 57.159 seconds using R 4.6.0 and Julia 1.13.4. The receipt verifier passed `--current --self-test` and rejected all 12 deliberate corruptions. With `DRM_JL_PATH` set to the clean pinned clone at `5b5b7e25ea228d3f1ed121045e493f656d99dba3`, `tools/ci-receipt-staleness.sh` passed for 68/68 R hashes, 127/127 Julia hashes, the runner, and the receipt. The standard GitHub job lacks `DRM_JL_PATH`, so it reports the Julia hashes as unverified; the explicit local run verifies them. `git diff --check` passed.

## Tests Of The Tests

The receipt checker was exercised against 12 deliberate mutations, all rejected. The source-staleness guard checked every recorded exercised R file and the runner. The bridge input and fit outputs were compared with the preserved R 4.6.1 receipt; maximum differences were `4.45e-16` for inputs and `7.11e-14` for recorded fit outputs.

## Consistency Audit

The receipt README distinguishes the no-prior fixture from Psi-prior support and broad cross-language parity. No equations, supported syntax, examples, or model behavior changed. README current status, roadmap, NEWS, known limitations, formula grammar, and pkgdown navigation do not require updates for this evidence-only refresh.

## GitHub Issue Maintenance

No open issue matched this receipt-only source refresh; no issue was created, edited, or closed.

## What Did Not Go Smoothly

The first post-merge guard correctly failed because the committed receipt still contained hashes from the earlier source. CI cannot directly verify the pinned Julia source tree because it does not mount `DRM_JL_PATH`; the local exact-source check addresses this limitation for this refresh.

## Team Learning

After a merge changes files on a receipt's recorded call path, regenerate that receipt from the merged source and immediately run both the source-staleness guard and mutation self-test. Keep CI-unavailable Julia source verification explicit rather than treating it as a pass.

## Known Limitations

The run uses R 4.6.0 while the previous receipt used R 4.6.1. Observed differences were at floating-point roundoff scale. This single fixture does not establish broad parity, calibrated uncertainty, or prior behavior.

## Next Actions

Confirm this branch's checks and review, then merge the focused receipt refresh. Do not release the package as part of this task. Keep MSPL separate.
