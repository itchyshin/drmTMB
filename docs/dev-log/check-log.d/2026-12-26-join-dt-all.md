# 2026-12-26 join of reviewed drmTMB branches and ready draft PRs

Base: main 99bb72f65. Branch claude/join-dt-all-20261226.

Joined with merge commits: drm-repairs, rr-dt-small, ri-dt-ruled, and PRs 2101,
2105, 2107, 2120, 2123, 2124, 2125, 2126, 2127, 2143, 2145 (refs). One conflict,
in the C17 compatibility receipt; main's copy was kept. NEWS entries were added
for PRs 2101, 2107 and 2120.

Totoro, R 4.6.1, NOT_CRAN=true, each test file in its own process on the source
at 64dc46b8c: 1226 files, 86348 passes, 2 failures, 0 errors, 366 skips. Both
failures occur the same way on main 99bb72f65 (installed-versus-source registry
path under this runner; REML phylo location convergence code 1). Live Julia
tests did not run.

capability_ledger.py --check passes. --check-c14-receipt-equivalence fails and
two tools/tests/test_capability_ledger.py tests error: the C17 receipt is stale
for the joined source and was not renewed here.

roxygen2 8.0.0 on Totoro reproduces NAMESPACE and man/ except five help pages
that differ in line wrapping and base-R link targets; summary.drmTMB.Rd also gains a details section that main lacks too.
