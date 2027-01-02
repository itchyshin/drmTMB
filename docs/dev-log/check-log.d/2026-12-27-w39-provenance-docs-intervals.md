# 2026-12-27 | Build provenance, labels and group SD intervals

At `953403b6`, both configure scripts picked up an unrelated parent SHA.
The regression test reproduced this before the fix. It now checks unpacked
sources, a dirty checkout and a clean linked worktree. The help tests check
the two Rd pages, the spatial vignette and all three variance-ratio accessors.

The #2095 fixture uses ten groups of ten, true group SD 0.1 and seed 20261227.
The ML estimate was 0.08700. Both Wald and ordinary profile flagged the
boundary. The following results describe one dataset only.

| Method | 95% interval or accepted grid points |
| --- | --- |
| Log-SD Wald, back-transformed | 0.0000423 to 178.80 |
| Ordinary profile, chi-squared with one degree of freedom | 0 to 0.4816 |
| Percentile bootstrap | 0 to 0.3515 |
| Calibrated profile | 0, 0.08700, 0.1, 0.2, 0.3, 0.4, 0.5 and 0.6 |

The calibrated test rejected 0.8. The grid leaves the upper endpoint open
between tested values. All 351 constrained and unrestricted refit pairs
succeeded. With only 39 draws per candidate, p-values move in steps of 0.025.

The six test files passed 199 expectations. See the
[verification report](../after-task/2026-12-27-w39-provenance-docs-intervals.md).
