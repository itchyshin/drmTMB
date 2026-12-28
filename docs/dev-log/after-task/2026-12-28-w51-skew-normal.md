# How often do the skew-normal engines agree?

## 1. Goal

For [issue #1631](https://github.com/itchyshin/drmTMB/issues/1631), compare
fixed-effect estimates and 95% Wald intervals from TMB and Julia on the same
simulated responses. Check both against independent implementations.

## 2. Implemented

The skew-normal simulation runner accepts `engine = "julia"`. It matches
Julia standard errors by parameter and term, keeps the public convergence
status separate from the optimizer code, and leaves TMB's Hessian flag
missing for Julia. The grid writer keeps Julia tables and results in separate
subdirectories. Cached summaries must match the seed, model and interval settings.

## 3a. Decisions and Rejected Alternatives

I chose 500 replicates per cell, two sample sizes and three slant settings.
At 95% coverage the expected Monte Carlo standard error is about one percentage
point per cell. I kept the native careful preset and the Julia default.
The simulation runner refuses Julia profile and bootstrap requests before
fitting because its refit code uses TMB. It also rejects forked JuliaCall runs.

## 4. Files Touched

- `inst/sim/fit/sim_summarise_skew_normal_fixed_effect.R`
- `inst/sim/run/sim_run_skew_normal_fixed_effect_smoke.R`
- `inst/sim/run/sim_summary_skew_normal_fixed_effect_smoke.R`
- `inst/sim/run/sim_write_skew_normal_fixed_effect_grid.R`
- `tests/testthat/test-w51-skew-normal-parity.R`
- `tools/skew-normal-parity.R`
- `docs/dev-log/simulation-artifacts/2026-12-28-skew-normal/` contains
  `agreement.csv`, `comparators.csv` and `recovery.csv`.
- `docs/dev-log/check-log.d/2026-12-28-w51-skew-normal.md` and this report.

## 5. Checks Run

On Totoro, `testthat::test_dir()` passed 1,732 expectations across eight
files. The separate `test-julia-family-skew_normal.R` run passed 42.
Neither run skipped a test or produced a warning. The [run record](../check-log.d/2026-12-28-w51-skew-normal.md)
gives the commands, versions, comparison thresholds and interval results.

## 6. Tests of the Tests

Before the change the simulation rejected a real Julia fit. Tests shuffle
coefficient blocks and covariance rows independently. They also change a
seed, a coefficient, an interval request and a likelihood to check that the
comparison catches each difference. A direct log density calculation checks
the sign of the slant and the transformation from mean and standard deviation.

## 7a. Issue Ledger

The new evidence addresses #1631 for fixed effects. No GitHub issue or
pull request changed. The fitted models and package defaults remain unchanged.

## 8. Consistency Audit

I checked the family help, the existing bridge tolerances, the simulation
runner and the bootstrap callback. The code still uses the mean for `mu`,
the log standard deviation for the `sigma` predictor and signed slant for
`nu`. The formula, likelihood, exports and pkgdown navigation did not change.

## 9. What Did Not Go Smoothly

The first restart test could not identify the installed package for its
mock bindings. Passing `package = "drmTMB"` and `load_package = "installed"`
to the test runner resolved it. The archive build also showed the unrelated
parent commit problem in #2179. The run record identifies the source archive.

## 10. Known Residuals

Both engines reported convergence in all 3,000 pairs. They found different
likelihoods in 45, including 42 at zero slant. At zero, 95% Wald intervals
for the slant intercept covered only 62.2% to 68.4% of datasets. The
simulation identifies these disagreements and leaves the optimizers unchanged.

## 11. Team Learning

**Memory receipt:** The drmTMB manifest and twin parity guidance led me to
compare named coefficients and recompute each likelihood on the same rows.
That second check separated different fitted solutions from a reporting error.

**Golden Set:** I checked the drmTMB capability examples and kept the
fixed-effect evidence separate from random-effect claims.

## 12. Cross-Product Coverage

This comparison covers fixed-effect skew-normal ML in both engines. The
four-package comparison holds scale and slant constant. This work
does NOT cover random effects, Julia profile or bootstrap coverage, other families,
a full package check or a release.
