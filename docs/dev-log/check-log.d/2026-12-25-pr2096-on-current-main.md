# PR #2096 on current main

PR #2096 (head `59f54f326`) was merged with main at `5adfdaf9b`, which already
holds #2089 and its repair #2108. There were no conflicts: main had changed
only `R/julia-bridge.R` and one Julia test file since the branch was cut.

One repair. In `test-reml-response-units.R`, the test of a huge
random-intercept SD beside a small residual had its limit on the raw gradient
raised from 1e-3 to 1e-2, because the value depends on the processor (1.7e-4
or 1.05e-3). It now checks the Newton step in standard errors
(`drm_newton_step_se()`) against 1e-3, the measure and limit that
`convergence_status()` uses.

| Check, R 4.6.1 on the Linux server | Result |
| --- | --- |
| 398 of the 1209 test files: new and changed ones, those that name a changed internal function, and those that use the affected user functions | 397 files pass; one failure, below |
| `test-reml-phylo-location.R:172` | fails (optimiser code 1), and fails in the same way on main at `5adfdaf9b` |
| `test-reml-response-units.R` with `OPENBLAS_CORETYPE=HASWELL`, the kernel that gave 1.05e-3 | 247 pass, 0 fail |
| `tools/capability_ledger.py --check` and `--check-c14-receipt-equivalence` | OK; the C17 receipt still matches |

Not run: the full test suite, `R CMD check`, the live Julia bridge (its tests
skipped), and the ledger unit tests. GitHub shows no check run for #2096 at
`59f54f326`, so the required checks still have to pass.

## Zero-inflated data of DRModels.jl issue 1371 (refs #1800)

Fitted on main and on this branch with identical output. The default fit and
`multi_start` of 2, 5, 10, 20 and 40 all end `"not_converged"` with a
log-likelihood between -81.4 and -73.2. `multi_start = 60` returns the sound
fit: -90.4224, `"converged"`, gradient 1.1e-9, positive definite Hessian. So
the converged-first rule works here once one start converges. This branch does
not change that behaviour.
