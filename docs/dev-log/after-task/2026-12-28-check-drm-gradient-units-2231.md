# After task: check_drm() fixed_gradient and the units of y (2026-12-28)

## 1. Goal
Stop `check_drm()` warning on converged small-scale fits because the `fixed_gradient` row read location gradients in the raw units of `y` (Refs #2231).

## 2. Implemented
For Gaussian, Student-t, skew-normal and bivariate Gaussian or Student-t fits with `sd(y)` outside [0.01, 100], the location gradients are multiplied by `sd(y)` before the tolerance is applied. A value still above the tolerance passes when the Newton step is at most 1e-3 standard errors, the rule `convergence_status()` uses. Fits inside the window are unchanged. Help text updated.

## 3a. Decisions and Rejected Alternatives
The issue describes the skew-normal fits as internally rescaled. They are not: `drm_rescale_plan()` covers Gaussian and Student-t only. Multiplying by `sd(y)` alone left seeds 20261571 and 20261573 at `1e-4` above 1e-3 (3.9e-3 and 1.2e-3), so the Newton-step condition was added. Using the Newton step for every fit was rejected because it would change in-window behaviour. Raising `gradient_tolerance` was rejected.

## 4. Files Touched
`R/check.R`, `man/check_drm.Rd` (edited by hand; roxygen2 is not installed on Kohaku), `tests/testthat/test-check-drm-rescale-gradient.R` and this report. `NEWS.md` and `.github/` were not edited.

## 5. Checks Run
On Kohaku, R 4.6.1, private library. 76 test files matching check, rescale, gradient, convergence, control and skew patterns: 4519 passed, 0 failed, 0 errors, 7 skipped, 32 warnings, in 2.5 minutes. After adding the bivariate case the new file gave 20 passed and `test-check-drm.R` 306 passed, 0 failed.

## 6. Tests of the Tests
On the unfixed code the first four tests gave 7 failed and 9 passed expectations. The off-optimum expectations passed before and after. The bivariate test was added after the fix and was not run against the old code.

## 7a. Issue Ledger
#2231: refer only. No issue was opened or closed.

## 8. Consistency Audit
`check_fixed_gradient()` is the only raw-gradient row in the native `check_drm()`. `convergence_status()` already used the unit-free Newton step. `check_julia_fixed_gradient()` (`engine = "julia"`) still reads the raw gradient.

## 9. What Did Not Go Smoothly
The roxygen2 version check in the test script failed because the package is absent, so the help page was edited by hand and checked with `tools::checkRd()`.

## 10. Known Residuals
A response with ordinary `sd(y)` and a very small residual `sigma` is still judged on raw gradients. A large response scale can now raise a warning that was hidden before (skew-normal seed 20261571 at `1e4`, status `not_converged`). Seed 20261571 keeps `ok = FALSE` at scales 1 and `1e-4`; at `1e-4` the remaining row is `skew_normal_nu`. `R/check.R` is a watched file of the julia-parity tip-identity receipt. Its recorded hash already differed from `HEAD` before this change; the receipt was not regenerated.

## 11. Team Learning
A check on a raw gradient needs the units of each parameter; test it with `y` multiplied by a small and a large constant.

## 12. Cross-Product Coverage
Covers the native TMB engine: Gaussian, skew-normal and bivariate Gaussian fits were tested; Student-t takes the same code path but has no new test. It does NOT cover `engine = "julia"`, weighted or REML fits in the new test, or gllvmTMB.
