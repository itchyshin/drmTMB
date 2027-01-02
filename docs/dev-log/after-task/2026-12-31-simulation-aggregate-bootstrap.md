# Reproducing bootstrap refits and keeping distinct simulation groups

## 1. Goal

Researchers should be able to repeat seeded simulations, distinguish each group and see which estimates contribute to a summary.

## 2. Implemented

The summary helper uses separate keys for each grouping column. Non-finite observations are not dropped, so a metric computed from them shows it. The bootstrap validates counts and statistic names and records failed refits. Serial callbacks draw from the random stream after simulation. Multicore callbacks get a seed for each replicate before dispatch.

## 3a. Decisions and Rejected Alternatives

Passing the same seed to both the outer helper and the simulation function replayed the beginning of the stream. Seeding once lets the simulated values stay the same while the next draw goes to the refit.

## 4. Files Touched

The implementation changes `sim_aggregate.R`, `sim_bootstrap.R` and `sim_utils.R` under `inst/sim/R`. The regression tests are in `test-codex-wave10b-sim-aggregate-bootstrap-guards.R`. A news entry and check log accompany the repair.

## 5. Checks Run

On Totoro, 463 assertions passed across five files. The two warnings about degenerate fits also appeared on main. A separate run with two worker processes and five responses reproduced each callback value with one and two cores on the multicore backend. All five responses matched `simulate()` at the same seed.

## 6. Tests of the Tests

The initial draft passed a repeated-run test but failed three checks for draw order and worker state. The tests now compare serial results to a continuous reference stream and vary the state seen by each worker.

## 7a. Issue Ledger

This repairs the simulation helper draft. It resolves no separate fitting issue.

## 8. Consistency Audit

The review checked integer bounds, how failures enter the results, group labels, random state restoration and worker assignment. The existing bootstrap fixtures still pass. The news entry describes the effect on simulations. No model design or pkgdown change is needed.

## 9. What Did Not Go Smoothly

The same random numbers could generate a response and enter its refit. Repeating a run with the same seed hid this dependence.

## 10. Known Residuals

A callback that starts its own generator remains responsible for that generator. The multicore check ran on Linux.

## 11. Team Learning

Test the sequence of draws as well as repeatability. Matching two runs alone can hide reuse of the same draws.

## 12. Cross-Product Coverage

The check covers the R simulation helpers. It does NOT cover Julia, Windows process management or interval coverage in a simulation study.
