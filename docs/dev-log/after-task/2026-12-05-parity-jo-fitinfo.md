# Gaussian fit-information parity

## 1. Goal

Identify the native R outputs that correspond to the three fit-information rows in DRModels.jl scorecard #1689 and pin comparable quantities to the scorecard source.

## 2. Implemented

Compare the R estimator label with Julia's `estimation_method()` for Gaussian ML and REML fits. Compare outer Hessian positive-definiteness and log likelihood on the Gaussian scale random-intercept Laplace route.

## 3a. Decisions and Rejected Alternatives

Use `fit$estimator` because it already stores the estimator name. The curvature check uses the scorecard's `re_gaussian_sigma_re` row, where both engines use Laplace. The Julia association accessor reports a separate quantity. Iteration counts depend on the optimizer.

## 4. Files Touched

- `tests/testthat/test-parity-jo-fitinfo.R`
- `tests/testthat/fixtures/drmjl-parity/data-jo-fitinfo.csv`
- `tests/testthat/fixtures/drmjl-parity/reference-jo-fitinfo.csv`
- `tools/drmjl-parity/make-reference-jo-fitinfo.jl`
- `docs/dev-log/check-log.d/2026-12-05-parity-jo-fitinfo.md`
- `docs/dev-log/after-task/2026-12-05-parity-jo-fitinfo.md`

## 5. Checks Run

The scorecard generator reproduced the data fixture byte for byte. The pinned Julia generator on Totoro reproduced the reference CSV byte for byte. On R 4.6.0 with TMB 1.9.21, the new test passed 7 expectations and four nearby files passed 114 (6 objective-only convergence, 83 convergence status, 9 heteroscedastic REML and 16 stored gradients). No failures, errors, warnings or skips in the final run.

## 6. Tests of the Tests

Swapping ML and REML labels caused two expected failures. Flipping the curvature flag or shifting the log likelihood by 5e-5 caused one expected failure each. Each mutation ran on a separate copy of the reference.

## 7a. Issue Ledger

Fit-info scope and reproduction are recorded in [drmTMB #2025](https://github.com/itchyshin/drmTMB/issues/2025). Scorecard disposition and API proposals are in the lane's decision record. [DRModels.jl #1689](https://github.com/itchyshin/DRModels.jl/pull/1689)

## 8. Consistency Audit

The Julia source defines `integration_diagnostics()` for `PairAssociation`. Calling it on each of the three Gaussian fits raised `MethodError`. R's `convergence_info()` returns a Newton step in standard-error units under `max_gradient`. The two engines use the same integration rule for the checked Laplace fit. No design, pkgdown or NEWS changes were needed for this fixture.

## 9. What Did Not Go Smoothly

The first lane process exited when the Studio ran out of disk space. The resumed run verified the saved fixture against both generators and loaded the R library from the lane-local installation.

## 10. Known Residuals

The draft's local run used native TMB and a standalone Julia reference. Full package and live bridge checks are outside this evidence.

## 11. Team Learning

Call the accessor in the scorecard and record its result. A literal success flag can hide a dispatch error.

Memory receipt: ownership was checked against the open PRs, claims ledger and path lease.

Golden Set: outside the scope of the fit-info fixture.

## 12. Cross-Product Coverage

The fixture covers native R and standalone Julia on the same seeded Gaussian data. It does NOT cover other families, MAP/MSPL, iteration-count equality, or pair-association quadrature error.
