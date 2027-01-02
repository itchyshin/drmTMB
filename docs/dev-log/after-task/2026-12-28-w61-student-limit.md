# Student-t likelihood derivatives at the Gaussian limit

## 1. Goal

Keep the derivatives that the optimizer uses when a Student-t model
approaches a Gaussian. A finite log likelihood alone missed the failure.

## 2. Implemented

For `bf(y ~ x, sigma ~ 1, nu ~ 1)`, the location is the fitted centre,
`sigma` sets the scale and the shape parameter `nu = 2 + exp(eta_nu)`
sets the degrees of freedom. The new calculation bounds the exponent
in each branch before differentiation. For large positive `eta_nu` it
uses `r = exp(-eta_nu) / (1 + 2 exp(-eta_nu))` for the reciprocal of `nu`.

## 3a. Decisions and Rejected Alternatives

For a standardized residual `z`, set `u = z² / nu`. When `u <= 1`, write
`(nu + 1) log1p(u)` as `(1 + r) z² log1p(u) / u`. When `u > 1`, use
`log1p(u) = log(u) + log1p(1/u)`. Below 0.001, the series for the
logarithm divided by its argument retains six powers beyond the constant.
The next term is at most 1.25e-22.
Scaling in logs avoids squaring large residuals. Near zero, retaining
the signed residual before squaring keeps the second derivative at zero.

I chose fixed coefficients for the R and Julia comparison so different
optimizer stopping points could not hide a derivative error. Capping
the degrees of freedom after exponentiation had left an infinite value
in the calculation used for the second derivative.

## 4. Files Touched

- `src/drm_response_kernels.h`
- `tests/testthat/test-w61-student-limit.R`
- `tests/testthat/fixtures/w61-student-limit/reference.csv`
- `tools/drmjl-parity/student-limit/reference.jl`
- `docs/dev-log/check-log.d/2026-12-28-w61-student-limit.md`
- This report in `docs/dev-log/after-task/`

## 5. Checks Run

The [check log](../check-log.d/2026-12-28-w61-student-limit.md) gives the
versions, commands and maximum differences. All 96 new checks and 426
existing checks passed without warnings or skips. The six existing test
files covered large degrees of freedom, large arguments, missing predictors,
random-effect scale regression, nonfinite inputs and bivariate Student-t fits.
The isolated build used 79 runtime and metadata files checked against
`01818d55` before applying the header change. All 141 Julia source and
project files matched `05c66457`.

## 6. Tests of the Tests

The same tests failed 22 checks on the original build. For example, at
`eta_nu = 40` the slope of the negative log likelihood divided by
`exp(-eta_nu)` was -12. The expansion of the Student-t density gives
`sum((z^4 - 2*z^2 - 1)/4)`, or about -15.47 in the limit on these rows.
The revised result agrees with both this calculation and Julia.
At 710 the second derivative changed from `NaN` to about 6.93e-308.

## 7a. Issue Ledger

This follows up the Student-t limit in [#1464](https://github.com/itchyshin/drmTMB/issues/1464).
The earlier [#1462](https://github.com/itchyshin/drmTMB/issues/1462) fix
already handled cancellation in the log likelihood. The tracker covers
other families and remains open. The work stayed local.

## 8. Consistency Audit

The density still uses the link and scale described in `man/student.Rd`.
I checked the existing tests for `eta_nu`, `drm_student_log_density` and
the Gaussian limit. An older comment in `test-student-large-nu.R` cites
a switch at 10,000. The code switches at 100. The new test checks both
sides of 100. The public interface and likelihood parameterization stay
the same, so no changes to examples, design pages or pkgdown are needed.

## 9. What Did Not Go Smoothly

The first rewrite handled large degrees of freedom but lost curvature
when both the residual and the degrees of freedom were large. A test
at `eta_nu = 400` and locations from 1e85 to 1e160 caught this.
The final calculation uses the smaller ratio and keeps the Hessian finite.

## 10. Known Residuals

The test assumes a finite standardized residual. If forming the residual
already overflows, this change offers no guarantee. Small derivatives
do not by themselves establish that the data identify the shape.

## 11. Team Learning

Scale the derivative by its expected rate of decay before comparing it.
An absolute tolerance of 1e-10 would accept a zero derivative at 40.

Memory receipt: The drmTMB project notes and twin parity guidance led to
the source comparison and a separate Julia calculation at fixed coefficients.
Golden Set: The detector self-test passed. Claims here apply to the tested
likelihood and derivatives only.

## 12. Cross-Product Coverage

The checks include fixed and varying shape, binary predictor imputation,
zero residuals and both tail formulas. This work does not cover a full
package check, an R-to-Julia bridge fit, changes to public coefficient
labels or any claim about interval coverage.
