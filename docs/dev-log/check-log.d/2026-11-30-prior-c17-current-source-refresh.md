# Prior-table C17/C14 current-source receipt refresh

The 2026-11-30 GitHub R-CMD-check on PR #1954 stopped in `Validate generated
capability ledger`: its C17/C14 receipt still named source `af8497db`, while
the exact PR source is `9418aafa`. The authenticated model-15 fingerprint was
unchanged. I ran the committed C17 compatibility runner on a clean isolated
checkout of `9418aafa`. All 12 retained attempts passed across `mc-0568`,
`mc-0569`, and `mc-0576`; the largest change in mean tau relative error from
the previous receipt was `3.23e-11`, below the established `1e-10` comparison
tolerance. The fingerprint and claim boundary were left unchanged.

The manifest now points to the new raw attempts, provenance, and summaries and
records the measured source SHA. `python3 tools/capability_ledger.py --check`,
`--check-c14-receipt-equivalence`, the ledger test suite, receipt-staleness,
profile-reconciler, promotion, CI-wiring, profile-truth, and C17 recertification
unit tests passed. The profile-truth manifest check passed (30 rows), and the
capability runtime check passed (18 routes, G0/G1/G2 zero, all verified).

The Codecov workflow unit test was also run locally on macOS and failed only at
its temporary-directory symlink assertion: `/var/folders/...` and its resolved
`/private/var/folders/...` path differ. The GitHub validation step runs on
Ubuntu, so this local platform-specific result does not establish that the
current PR workflow passes. The existing GitHub run remains preserved; its
four queued shards have not yet produced their final logs.
