# After-Task Report: Refresh `biv_q4_phylo_reml` Capability Citation

## Task goal

Replace the stale `R/drmTMB.R:1122-1152` line reference inside the `biv_q4_phylo_reml` `claim_boundary` entry (`R/julia-bridge.R` and both regenerated `julia-capabilities.tsv` tables) with `drm_apply_estimator_spec()` (`R/drmTMB.R:2589-2698`, `beta_sigma1/2` at `:2689`), following up on Job 56's Rose note (`Refs #544`).

## Files created or changed

- `R/julia-bridge.R`: updated `biv_q4_phylo_reml` `claim_boundary` citation (`R/drmTMB.R:1122-1152` to `drm_apply_estimator_spec(), R/drmTMB.R:2589-2698, beta_sigma1/2 at :2689`).
- `docs/dev-log/dashboard/julia-capabilities.tsv` and `inst/extdata/julia-capabilities.tsv`: regenerated from `drm_julia_capability_comparison()`.
- `tests/testthat/test-julia-biv-q4-citation.R`: added offline regression guard verifying both `drm_julia_capability_comparison()` and `inst/extdata/julia-capabilities.tsv` cite `drm_apply_estimator_spec()` without the stale range.
- `inst/extdata/env-skip-census.tsv`: regenerated via `tools/write-env-skip-census.R`.
- `news/biv-q4-citation-0102c.md` and `docs/dev-log/check-log.d/2027-01-02-biv-q4-citation.md`: added news fragment and check-log shard.

## Checks run and exact outcomes

- TDD RED on Totoro against unmodified `origin/main` (`b1fdebcab`): `test-julia-biv-q4-citation.R` failed `4` assertions (`PASS=3 FAIL=4 ERR=0 SKIP=0`).
- TDD GREEN on Totoro (`R 4.6.1`, `OPENBLAS_NUM_THREADS=1`, 1 core, `45s` total): `test-julia-biv-q4-citation.R` (`7/0/0/0`), `test-julia-registry-vs-comparison.R` (`3/0/0/1`), `test-julia-gate-vs-engine.R` (`166/0/0/0`), `test-parity-matrix.R` (`180/0/0/2`), `test-parity-scoreboard.R` (`32/0/0/2`), and `test-parity-honesty.R` (`18/0/0/0`), totalling `406` passed, `0` failed, `0` errors.
- Static guards: `tools/write-julia-capability-comparison.R` (`37` rows), `tools/write-env-skip-census.R --check` (`2293` skip sites), and `tools/run-source-tree-tests.R --check` (`53` files) all exited `0`.

## Consistency audit

Searched the repository for `R/drmTMB.R:1122-1152` and `R/drmTMB.R:<line>` citations in `R/julia-bridge.R`; line `512` (`biv_q4_phylo_reml`) was the only `R/drmTMB.R:<line>` reference in `R/julia-bridge.R` and now matches `R/drmTMB.R:2589-2698` (`beta_sigma1/2` at `:2689`). No capability status values changed.

## Tests of the tests

Confirmed `test-julia-biv-q4-citation.R` failed `4` checks on `origin/main` (`b1fdebcab`) before editing `R/julia-bridge.R`, then passed `7/7` after editing and regenerating `inst/extdata/julia-capabilities.tsv`.

## What did not go smoothly

Nothing unexpected; `tools/write-env-skip-census.R` initially added the new test file's census count (`2293` sites) cleanly on regeneration.

## Team learning and process improvements

Checking `R/drmTMB.R` directly on the target `origin/main` branch (`b1fdebcab`) rather than an older working checkout prevented copying an off-branch line offset (`2246` vs `2589`).

## Design-doc updates

None required; this change updates an internal citation string only.

## pkgdown/documentation updates

Added `news/biv-q4-citation-0102c.md`; no roxygen or `_pkgdown.yml` changes needed.

## GitHub issue maintenance

Local-only hold in effect (`Refs #544`); zero GitHub writes performed.

## Known limitations and next actions

Push `antigravity/biv-q4-citation-0102c` as its own draft PR when authorized; no behaviour change or Shinichi decision is needed.
