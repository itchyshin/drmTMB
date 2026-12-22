# Partly observed pairs in bivariate lognormal and Student-t models

## 1. Goal

Keep rows with one measured response in `biv_lognormal()` and `biv_student()`
fits, with the same result from native R, Julia and the R bridge to Julia.

## 2. Implemented

Native fits score the measured half of a partial pair and return response
residuals. The bridge forwards partial pairs after checking that the Julia
version supports them and that it kept the expected rows. This task added the
missing bridge test file.

## 3a. Decisions and Rejected Alternatives

Pearson and quantile residuals stay refused for these families. A wrong row
count from Julia is an error, not a warning. Assumptions made without asking:
none.

## 4. Files Touched

- `R/drmTMB.R`, `R/family.R`, `R/julia-bridge.R`, `R/methods.R`, `R/missing-data.R`
- `src/drmTMB.cpp`, matching `man/` pages, `NEWS.md`
- `tests/testthat/test-biv-lognormal.R`, `test-biv-student.R`,
  `test-julia-biv-partial-pairs.R`
- `vignettes/julia-engine.Rmd`, `vignettes/missing-data.Rmd`

## 5. Checks Run

- R 4.6.1 on Totoro: 41 lognormal and 72 Student-t assertions passed.
- Live bridge with Julia 1.13.5 and 1.10.14: 44 partial-pair, 82 lognormal and
  58 Student-t assertions passed on each version, with no skips.
- Seven DRModels.jl test files passed on both Julia versions.

## 6. Tests of the Tests

The bridge tests require a refusal when Julia returns the wrong row count and
when a predictor is missing. The native tests compare the likelihood with an
independent calculation.

## 7a. Issue Ledger

Closed: the live bridge route had no committed test.

## 8. Consistency Audit

The family help pages, missing-data help, residual help and both articles
describe the same limits.

## 9. What Did Not Go Smoothly

Julia crashed inside R on the test machine until Julia's own `libunwind` was
preloaded. The crash happened before any package code ran.

## 10. Known Residuals

The bridge returns residuals for each response as two named vectors. Native R
returns a two-column matrix. Agreement was checked on simulated data only.

## 11. Team Learning

Confirm that `1 + 1` works through the bridge before reading a bridge failure as
a package failure.

## 12. Cross-Product Coverage

Covers unweighted fixed-effect ML fits. It does NOT cover weights, random or
structured effects, predictors on scale or correlation, missing predictors,
REML, interval inference, or Pearson and quantile residuals.
