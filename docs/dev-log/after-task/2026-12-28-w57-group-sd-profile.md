# Group SD profiles from TMB and Julia fits

## 1. Goal

For [#2095](https://github.com/itchyshin/drmTMB/issues/2095), refit a Gaussian
model at a specified group standard deviation (SD) from either engine's R
object. Include zero and keep the same observations in both engines.

## 2. Implemented

The internal function `drm_group_sd_profile()` estimates the mean and residual
log SD again at each candidate. At zero it removes the group contribution.
With supplied normal draws it also reports calibrated test decisions and
keeps every failed refit in the results.

## 3a. Decisions and Rejected Alternatives

I used group variance as the optimisation coordinate because log SD cannot
reach zero. I kept the calculation opt-in while the coverage question is
open. I chose 19 draws per candidate so a 5% tail can occur exactly.
More draws would give finer resolution.

## 4. Files Touched

- `R/group-sd-profile.R`
- `tests/testthat/test-w57-group-sd-profile.R`
- `tests/testthat/fixtures/w57-group-sd/{cases.R,reference.tsv}`
- `tools/drmjl-parity/group-sd-profile/{README.md,reference.jl,verify.R}`
- `docs/dev-log/check-log.d/2026-12-28-w57-group-sd-profile.md`
- `docs/dev-log/after-task/2026-12-28-w57-group-sd-profile.md`

## 5. Checks Run

The [check log](../check-log.d/2026-12-28-w57-group-sd-profile.md) records
the installed-package checks, Julia timings and the 342 matched draws.
All 974 assertions passed. Two existing live Julia tests skipped.

## 6. Tests of the Tests

The first three tests failed before implementation. With groups of sizes
100, 100, 2 and 2, a single start gave a zero variance even though an
interior fit improved the log likelihood by more than six units. The new
test failed until the solver also tried the spread of the group means.
A separate test compares the likelihood and all scores with a dense
covariance calculation.

## 7a. Issue Ledger

[PR 2224](https://github.com/itchyshin/drmTMB/pull/2224) compares four
methods on one example. This change adds fixed positive SD refits from
Julia-backed R objects and checks six datasets. The design comes from
[#1562](https://github.com/itchyshin/drmTMB/issues/1562). No issues or PRs
were changed.

## 8. Consistency Audit

I searched the R sources, README, NEWS, roadmap, limitations, grammar,
formula vignette and pkgdown configuration for
`calibrated profile|bootstrap.calibrated|group.sd.profile|drm_group_sd_profile`.
The base had no matching public contract. The formula grammar, likelihood
parameterisation, exports, public interval methods and site remain unchanged.

## 9. What Did Not Go Smoothly

The bounded solver evaluated a variance of about -4.13e-18 on one bridge
replay. Projecting only rounding errors in its internal step fixed the
square root. Negative candidate SDs still fail validation.

## 10. Known Residuals

The R bridge still labels 143 Julia boundary fits `not_converged`. The
calculation retains both statuses and requires a separate optimum at zero
for these fits. JuliaCall and the full package suite remain untested.

## 11. Team Learning

A one-sided score at zero can identify a local optimum. Check a second
starting point when group sizes differ, especially when small groups
have the most extreme means.

## 12. Cross-Product Coverage

The comparison covers unweighted Gaussian ML fits with one ordinary
random intercept in the mean and fixed effects in the residual log SD.
It does NOT cover REML, random slopes, known sampling variances, priors,
other families or a coverage study.
