# Factor levels on measured rows

## 1. Goal

Prevent predictions for a fixed factor level with no response data in the Julia
joint Gaussian route. In #2279 all six responses at the reference level were
missing.

## 2. Implemented

With `response = "drop"`, the Julia adapter removes unused levels after dropping
rows, keeps usable contrasts and carries original row numbers into imputation
results. With `response = "include"`, it refuses unsupported levels of direct
factors in the mean or residual standard deviation formula before starting Julia.

## 3a. Decisions and Rejected Alternatives

For `z ~ g`, observing `z` can inform the imputation regression even when
`y` is missing. Check each regression separately. Dropping levels across the
whole data frame could erase an empty category of an ordinal `mi()` variable.

I limited automatic changes to the joint adapter because the ordinary entry
points were protected. The helper also works as an explicit preparation step
for the ordinary example.

## 4. Files Touched

- `R/julia-joint-missing.R` and `R/observed-factor-data.R`
- `tests/testthat/test-w75-observed-factor-data.R`
- `tools/drmjl-parity/observed-factor-data.R`
- `docs/dev-log/check-log.d/2026-12-29-w75-observed-factor-data.md`
- `docs/dev-log/after-task/2026-12-29-w75-observed-factor-data.md`

## 5. Checks Run

The installed package passed 57 focused expectations with and without JuliaCall.
Across 20 neighbouring files, `testthat::test_file()` recorded 468 passes, four
warnings and one skip on both the base and the candidate. The strict runner
returned 1 for the warnings in both runs. The skipped JuliaCall absence guard
passed in a separate library. The environment census passed five checks.

The [live comparison](../../../tools/drmjl-parity/observed-factor-data.R) matched
all ten joint coefficients within 1.82e-11. For missing `z` with slope `b`, the
response variance is the residual variance plus `b^2 * Var(z)` conditional on
the other predictors. Summing the Gaussian log densities gave a difference
of 1.421e-14 from the Julia log likelihood.

`R CMD build --no-build-vignettes --no-manual` and `R CMD check --no-manual
--no-vignettes --ignore-vignettes --no-tests --no-examples` succeeded in a
separate directory with optional dependencies allowed to be absent.
`pkgdown::check_pkgdown()` found no problems.

## 6. Tests of the Tests

The first 22 expectations gave 14 failures on a16ca173. The joint imputation
design had rank two and four columns. The measured-row design has two columns.
A second test caught an unsupported level where both variables were missing.

## 7a. Issue Ledger

[#2279](https://github.com/itchyshin/drmTMB/issues/2279) remains open for ordinary
fits. No GitHub changes were made.

## 8. Consistency Audit

I searched the status pages, formula guide and missing-data articles with
`unused factor level|unused levels|level.*response`. The formulas and likelihood
are unchanged. Regenerating help with roxygen2 8.1.2 produced identical base and
candidate files. Both runs lacked the optional `sf` and `fmesher` help targets.

## 9. What Did Not Go Smoothly

The default TMB binary expected a different R installation. An isolated library
with a compatible TMB build allowed the example and the joint fits to run.

## 10. Known Residuals

Ordinary fits still need explicit preparation as shown in the
[check log](../check-log.d/2026-12-29-w75-observed-factor-data.md).
Wiring this into ordinary fitting requires access to the protected preparation
code. The full package test suite and examples were outside this check.

## 11. Team Learning

**Memory receipt:** The drmTMB project note identified the C17 files. The
fit-health note prompted separate checks of retained and imputed row numbers.

**Golden Set:** This was a new regression fixture. I checked the existing
one-level, contrast and joint-model tests.

Test the loss of a reference level. All indicator columns can be nonzero while
their sum duplicates the intercept.

## 12. Cross-Product Coverage

The live comparison covers one Gaussian imputation model, fresh predictions,
covariance and conditional means. Preparation tests also cover two Gaussian
predictors and an ordinal predictor. This does NOT cover arbitrary transformed
terms, empty interaction cells or general rank deficiency.
