# After task: stabilize convergence-status twin unit-free test (#2021)

## Reader

Shinichi and CI maintainers watching main-side R-CMD-check shard 1/8.

## What changed

The aliased-Gaussian fixture in `test-convergence-status-twin.R` now uses a rank-exact duplicate predictor (`x2 <- x`) instead of a noisy near-duplicate (`x + 1e-4 * rnorm(n)`).

## Why

`convergence_status()` applies the optimiser and Newton-step gate before rank deficiency or inflated-SE degeneracy. For some seeds and `y * 1e-6`, nlminb intermittently returned code `1` on the near-collinear design, yielding `not_converged` instead of the expected `degenerate` while scales `1` and `1e3` still passed (#2021).

A rank-exact alias keeps the same contract (aliased location design is degenerate at all three y scales) without weakening assertions or changing convergence rules.

## Evidence

Local verification: five full-file runs of `test-convergence-status-twin.R` with `OMP_NUM_THREADS=8` and `OPENBLAS_NUM_THREADS=8`; see `docs/dev-log/check-log.d/2026-12-13-issue-2021-conv-twin-flake.md`.