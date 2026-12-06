# Gaussian location-scale bridge parity

## 1. Goal

Exercise the existing R engine entry point for `jo_drm_bridge` on the scorecard's location-scale model shape.

## 2. Implemented

A regression fits `y ~ x + f` and `sigma ~ z` through the native TMB and Julia engine entry points, then compares fixed-effect names, coefficients, log likelihood and response-scale parameters for three new rows.

## 3a. Decisions and Rejected Alternatives

Use the existing `engine = "julia"` argument. The primitive `DRModels.drm_bridge` boundary returns a dictionary and the R route builds a fitted model from it. A second R export for the endpoint is unnecessary for this comparison.

## 4. Files Touched

- `tests/testthat/test-julia-bridge-location-scale-parity.R`
- `docs/dev-log/check-log.d/2026-12-06-julia-bridge-location-scale-parity.md`
- `docs/dev-log/after-task/2026-12-06-julia-bridge-location-scale-parity.md`

## 5. Checks Run

The check log identifies the local and Totoro runtimes, exact Julia source, and local package test. The direct Julia endpoint reported log likelihood `-30.3632202526714` and returned `mu` and `sigma` in the requested new-row order.

## 6. Tests of the Tests

The new test checks both engines' convergence and the public coefficient names before comparing numeric values. The new rows reverse the factor order relative to the fitted data and vary both predictors, so a row or scale mix-up changes the comparisons.

## 7a. Issue Ledger

DRModels.jl scorecard PR #1689, row `jo_drm_bridge`. The scorecard and roadmap are unchanged.

## 8. Consistency Audit

Existing direct Julia tests cover the primitive dictionary and other R tests cover formula coercion and name fidelity. This test adds the scorecard's Gaussian factor-plus-scale combination and new-row distribution parameters to the two-engine comparison.

## 9. What Did Not Go Smoothly

The initial Totoro depot lookup lacked a dependency from the pinned manifest. Instantiating the exact reference in an owned depot recovered the run. The first live R test expected only `mu` and `sigma`, while the documented return also includes the known-variance column. The test now checks that this column is zero for the ordinary Gaussian model.

## 10. Known Residuals

The regression covers one fixed-effect Gaussian model shape. Other family and random-effect routes need their own comparisons.

## 11. Team Learning

Memory receipt: the drmTMB LOAD-FIRST manifest and file preflight guided the source-pinned bridge invocation and separation from existing release and inference work.

Golden Set: outside this focused bridge check.

## 12. Cross-Product Coverage

Covers: Gaussian location-scale ML via both engine entry points, categorical mean design, numeric scale design and new-row parameters on the response scale.

Does NOT cover: random effects, REML, uncertainty intervals or bridge objects from other families.
