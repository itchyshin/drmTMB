# After task: stabilize convergence-status twin unit-free test (#2021)

## Reader

Shinichi and CI maintainers watching main-side R-CMD-check shard 1/8.

## What changed

The unit-free test in `test-convergence-status-twin.R` keeps the near-duplicate predictor (`x2 <- x + 1e-4 * rnorm(n)`), fits it once, and rescales the stored fit to `1000 y` and `1e-6 y` instead of refitting. A rank-exact alias (`x3 <- x`) is refitted at all three scales as a separate check.

## Why

`convergence_status()` applies the optimiser and Newton-step gate before rank deficiency or inflated-SE degeneracy. For some seeds and `y * 1e-6`, nlminb intermittently returned code `1` on the near-collinear design, yielding `not_converged` instead of the expected `degenerate` while scales `1` and `1e3` still passed (#2021).

The first version of this change replaced the near-duplicate with the rank-exact alias. The rank screen runs before the inflated-SE rule, so that version no longer tested the rule in the test title. The 2026-12-22 follow-up restored it. No convergence rule changed.

## Evidence

Local verification: five full-file runs of `test-convergence-status-twin.R` with `OMP_NUM_THREADS=8` and `OPENBLAS_NUM_THREADS=8`; see `docs/dev-log/check-log.d/2026-12-13-issue-2021-conv-twin-flake.md`. Those runs were of the first version; the follow-up runs are in the same file.
