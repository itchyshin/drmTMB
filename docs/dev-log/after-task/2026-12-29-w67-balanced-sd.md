# When a Gaussian group standard deviation fits at zero

## 1. Goal

Check whether the 410 bootstrap draws with boundary warnings in
[#2278](https://github.com/itchyshin/drmTMB/pull/2278) support a group
standard deviation (SD) of zero in the experiment for
[#2095](https://github.com/itchyshin/drmTMB/issues/2095).

## 2. Implemented

An independent maximum likelihood calculation put all 410 draws at zero.
Withholding them had left 11 of 44 candidate SDs undecided. The replay
included four and excluded seven. It preserved all 33 decisions that
were already clear. The raw optimizer flags stay in the output.

## 3a. Decisions and Rejected Alternatives

I used the balanced design in #1562 and the absolute likelihood tolerance
of 0.000001 in #2095. A derivative at zero can miss a better interior
solution, so the check profiles the residual SD slope and compares
competing solutions for its intercept. The search assumes a slope between
−6 and 6 on the centred and scaled predictor. If either endpoint fits
best, the calculation stops. Package defaults stay unchanged.

## 4. Files Touched

- `R/balanced-sd.R`
- `tests/testthat/test-w67-balanced-sd.R`
- `tests/testthat/fixtures/w67-balanced-sd/reference.csv`
- `tools/drmjl-parity/balanced-sd/compare.R`
- `tools/drmjl-parity/balanced-sd/reference.jl`
- `tools/drmjl-parity/balanced-sd/README.md`
- `docs/dev-log/check-log.d/2026-12-29-w67-balanced-sd.md`
- `docs/dev-log/after-task/2026-12-29-w67-balanced-sd.md`

## 5. Checks Run

On Totoro, the five files listed in the check log passed 720 assertions
with no skips. The live comparison fitted seven examples with TMB,
DRModels.jl and JuliaCall. The recorded responses from #2278 supplied
1,994 free fits and 1,760 constrained comparisons. All 44 corrected
tail probabilities matched. One additional live Julia status file
passed 16 assertions and failed eight, with identical failures in the
unchanged installation. See the [check log](../check-log.d/2026-12-29-w67-balanced-sd.md)
for versions and scope.

## 6. Tests of the Tests

Four groups with three observations each give an exact zero variance
score at the null. All three engines found a better fit at SD 0.77920.
A second example has three stationary values for the residual variance.
Changing one sum of squares switches which minimum wins. Tests also
perturb engine log likelihoods and withhold failed interior fits.

## 7a. Issue Ledger

[Issue #2095](https://github.com/itchyshin/drmTMB/issues/2095) stays open
for the coverage study. No public issue, pull request or workflow changed.

## 8. Consistency Audit

Noether checked the variance equation. Rose identified rounding after
shifting the predictor by a large constant. The regression exposed a
0.20 log likelihood error. Keeping the full determinant term repaired it.
A dense covariance calculation verifies the likelihood and nuisance
scores. The search `balanced.?sd|bootstrap.calibrated profile|#2095`
found no existing claims in the README or design notes to revise.
No exported function, formula, family or pkgdown entry changed.

## 9. What Did Not Go Smoothly

The first remote test directory lacked a covariance helper and a snapshot.
The runner defaulted to testthat edition 2. Restoring the original files
and using the package's declared edition 3 cleared the native failures.

## 10. Known Residuals

The existing Julia convergence labels still disagree. A slope grid
can miss a narrow minimum. The calculation checks these
particular response vectors. Estimating coverage needs independent draws,
a precision target and a compute budget.

## 11. Team Learning

A local score and a singular Hessian can both mislead at zero. Check
the best likelihood away from zero before accepting a boundary draw.

Memory receipt: The drmTMB project note and the parity scorecard pointed
to the pinned files and the need to check direct Julia and the R bridge
separately. The raw status columns preserve their disagreement.

Golden Set: The memory regression self-test passed. The paired checks
also use an intentionally wrong log likelihood as a negative control.

## 12. Cross-Product Coverage

This check covers Gaussian maximum likelihood with a mean random
intercept on a repeated x grid. It does NOT cover REML, random slopes,
unbalanced groups, weights, other families or the repeated-sample
coverage of any interval method.
