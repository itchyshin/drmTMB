# Caller-local replacement data in update()

## 1. Goal

Make `update(fit, data = replacement)` use the data supplied by the caller when a model was fitted in another environment.

## 2. Implemented

The shared refit helper resolves cross-environment `data` overrides at the update site. It stores the evaluated replacement in the refitted call so another update can use it after the supplying function returns.

## 3a. Decisions and Rejected Alternatives

A Gaussian update on the 20-row replacement fits the same model as a fresh fit on those rows. The test compares observation count, coefficients and log likelihood. Evaluating every override in advance would also force arguments such as data-column weights, so the fix resolves the replacement data alone.

## 4. Files Touched

- `R/model-comparison.R` resolves the replacement and retains the original environment for call replay.
- `tests/testthat/test-update-drmTMB-1882.R` covers name shadowing, local replacement data, another update after the data scope exits, and the unevaluated call.
- `man/update.drmTMB.Rd` describes where the replacement comes from.

## 5. Checks Run

See the [check log](../check-log.d/2026-12-12-update-refit-data-scope.md) for counts and the Julia reference.

## 6. Tests of the Tests

The original PR head refit 32 rows when the caller supplied 20 under the same variable name. A replacement named only in the caller failed with an object lookup error.

## 8. Consistency Audit

The native and Julia-bridge update methods reach the same helper. The help page describes the helper’s scope and the opt-out through `evaluate = FALSE`.

## Design documentation

The change concerns call replay. The existing Gaussian formula and likelihood are used in the replacement fit.

## pkgdown and documentation

The update help source and generated Rd agree. The Rd parses successfully.

## 7a. Issue Ledger

The branch stacks on #1887, which addresses #1882.

## 9. What Did Not Go Smoothly

The first test fixture used a free symbol inside the model formula. The model parser requires that symbol in the data, so the fixture now uses a literal exponent and keeps the fit control in the fit-time environment.

## 11. Team Learning

A lookup-error test alone misses the case where the original environment contains a different data frame of the same name. Both cases now have public-entry-point regressions.

## 10. Known Residuals

The refitted call stores the evaluated replacement. Pass `data =` again to refit on a newly assigned data frame.

## 12. Cross-Product Coverage

The paired check covers Gaussian fixed-effect refits with complete data. It does not cover parity for other model families.
