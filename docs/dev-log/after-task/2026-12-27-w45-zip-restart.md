# Restarting the zero-inflated Poisson model in #2153

## 1. Goal

Recover the Julia fit on the 80 counts in #2153 using public R starting values.

## 2. Implemented

The demo regresses `log(y + 0.5)` on `x` to initialise the count coefficients.
It fits the original counts from four group SDs and repeats the inner
solve from zero before ranking the results.

## 3a. Decisions and Rejected Alternatives

One data set supports an example. Changing the default spread of random
starts would require comparisons across more data sets. The demo uses
a maximum absolute gradient below 0.001 for this predictor scale.

## 4. Files Touched

- `R/zip-restart.R` and `man/drm_control.Rd`
- `demo/00Index`, `demo/zip-restart.R` and `inst/extdata/zip-restart.csv`
- `tests/testthat/test-w45-zip-restart.R`
- This report and its [check log](../check-log.d/2026-12-27-w45-zip-restart.md)

## 5. Checks Run

R 4.6.2 with TMB 1.9.27 and Julia 1.13.5 with DRModels.jl `05c6645776d3`
agreed to within 0.0001 on log-likelihood, coefficients and covariance
entries. The new test and six related files passed 191 assertions.
Three warnings came from the existing scale clamp and phylogenetic start tests.

## 6. Tests of the Tests

Before the extra likelihood check, a candidate with no fresh result won
on its reported value of -77. The test now rejects that candidate.
A separate calculation checks each group score and the curvature term in
the Laplace approximation.

## 7a. Issue Ledger

The demo and help cover the documented retry requested in #2153.
DRModels.jl #1371 supplies the comparison. Neither issue was edited.

## 8. Consistency Audit

Checked `multi_start` and `zero-inflated Poisson` in the README, design 35,
known limitations and vignettes. The formula, likelihood and defaults stay
unchanged. The new section belongs to the existing control help page.

## 9. What Did Not Go Smoothly

Ten ordinary starts returned an unreliable -76.51 in the initial R run.
The same budget with the documented start gave -90.422396 and a
positive-definite Hessian.

## 10. Known Residuals

The full help synchronisation test flagged five other pages on both
`01818d55` and this change. The regenerated `drm_control.Rd` matched.
The full package suite was outside this focused check.

## 11. Team Learning

Memory receipt: the comparison used the same rows and parameter order.
Golden Set: no reference values in either engine were changed.
Inspecting the group scores independently helps detect a failed inner solve.

## 12. Cross-Product Coverage

This covers one random intercept, a shared numeric predictor in the count
and extra-zero models, and a change of predictor units. It does NOT cover
random slopes, other families or a guarantee of a global maximum.
