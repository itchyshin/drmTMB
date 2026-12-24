# Gaussian bootstrap estimates and two-coefficient profiles

## 1. Goal

Check the existing R routes for two Gaussian scorecard rows so maintainers can compare values in place of existence markers.

## 2. Implemented

Two R fixture tests cover the five original-fit estimates in Julia's `bootstrap_summary()` and nine points from Julia's `parameter_surface(fit, 1, 2)`. R uses `fixef()`, `confint(method = "bootstrap")` for the target names, and a nuisance minimization of `objective_at()` for the surface.

## 3a. Decisions and Rejected Alternatives

The surface fixture samples the endpoints and midpoint of each axis from Julia's default grid. The R test pins the coordinates and re-optimizes the factor contrast and both `sigma` coefficients. Deviance is twice the difference between the maximized and profiled log-likelihoods. The bootstrap test compares labels and original-fit estimates. Type 7 and type 8 interpolation give different intervals even on identical draws.

## 4. Files Touched

- `tests/testthat/test-parity-jo-boot-surface.R`
- `tests/testthat/fixtures/drmjl-parity/reference-jo-boot-surface/{gaussian,bootstrap,surface}.csv`
- `tools/drmjl-parity/make-reference-jo-boot-surface.jl`
- `docs/dev-log/check-log.d/2026-12-05-parity-jo-boot-surface.md`
- `docs/dev-log/after-task/2026-12-05-parity-jo-boot-surface.md`

## 5. Checks Run

The pinned Julia generator ran on Totoro. Local R installation succeeded, the new file passed 23 expectations, the three adjacent files passed with six deprecation warnings and ten skips, and the pkgdown check reported no problems. The [check log](../check-log.d/2026-12-05-parity-jo-boot-surface.md) records source IDs and errors.

## 6. Tests of the Tests

Holding the other coefficients fixed produced a mismatch of 4.78 log-likelihood units. The sum of Gaussian log densities at the profiled points also matched the R objective within 1.2e-12.

## 7a. Issue Ledger

Opened [drmTMB #2029](https://github.com/itchyshin/drmTMB/issues/2029) with the replay. The scorecard call and status changes belong to [DRModels.jl #1689](https://github.com/itchyshin/DRModels.jl/pull/1689).

## 8. Consistency Audit

The tests use the same treatment baseline and Gaussian log-SD formula on both sides. The existing R help for `objective_at()` describes a point evaluation and the test supplies the profiling step. The changes affect tests and evidence, so the design, NEWS and pkgdown navigation require no edits.

## 9. What Did Not Go Smoothly

The scorecard wrapped the result in `bootstrap_summary()`, which has no method for that object. The direct call reproduced the result's summary. Regenerating the input on macOS gave decimal differences of up to 1.03e-14, so both tests use the retained scorecard bytes.

## 10. Known Residuals

The scorecard owner can correct the Julia call and adopt the tested R mappings. Bootstrap interval limits and standard errors from independently generated draws remain outside the comparison.

## 11. Team Learning

Memory receipt: the drmTMB route and lane preflight guided source verification and file ownership. Golden Set: outside this fixture-only change. For a likelihood grid, first verify which coefficients each side re-optimizes.

## 12. Cross-Product Coverage

This covers the specified fixed-effect Gaussian maximum-likelihood model and two fixed-effect axes. It does NOT cover REML, random effects, other families, bootstrap sampling distributions, or coverage.
