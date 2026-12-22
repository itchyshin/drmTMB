# Partly observed pairs in bivariate lognormal and Student-t models

## 1. Goal

Keep rows with one measured response in `biv_lognormal()` and `biv_student()`
fits, with the same result from native R, Julia and the R bridge to Julia.

## 2. Implemented

Native fits score the measured half of a partial pair and return response
residuals. The bridge forwards partial pairs after checking that the Julia
version supports them and that it kept the expected rows. This task added the
missing bridge test file.

A review of that work found five gaps, and each is now closed:

- With `engine = "julia"`, data with no row that has both responses went on to
  Julia. Native R stops with "At least one complete response pair". The bridge
  now stops with the same words before Julia starts.
- `mvbind(y1, y2) ~ x` with partial pairs gave a message about a missing model
  variable. The bridge has never supported `mvbind()` for any bivariate family,
  so it now refuses and shows the `mu1 = y1 ~ x, mu2 = y2 ~ x` form.
- A transformed response such as `log(y1 + z)` with partial pairs now gets a
  message that says the response must be a column of the data, and how to add
  one.
- A response with an infinite value is refused in R. The `miss_control()` help
  now says that `NA` and `NaN` both count as a missing response.
- The message that native fits give for a missing predictor named the Gaussian
  family and an internal code. It now says what is wrong in plain words.

The matching Julia change names the bivariate lognormal model when no row has
both responses, as the Student-t route already did.

## 3a. Decisions and Rejected Alternatives

Pearson and quantile residuals stay refused for these families. A wrong row
count from Julia is an error, not a warning.

The bridge refuses `mvbind()` and transformed responses instead of rewriting
them, because it does not support either for any bivariate family, with or
without partial pairs. Only the partial-pair case got a new message. The
default policy that drops incomplete rows is unchanged, and so are all
tolerances, defaults and public names.

Native R still treats a transformed response whose input has a missing value,
for example `log(y1 + z)` with `z` missing in one row, as a missing response
cell and fits the row. This was measured and left alone, because it is a native
choice outside this task.

Assumptions made without asking: none.

## 4. Files Touched

- `R/drmTMB.R`, `R/family.R`, `R/julia-bridge.R`, `R/methods.R`, `R/missing-data.R`
- `src/drmTMB.cpp`, matching `man/` pages (`man/miss_control.Rd` edited by hand
  to match the roxygen text), `NEWS.md`
- `tests/testthat/test-biv-lognormal.R`, `test-biv-student.R`,
  `test-julia-biv-partial-pairs.R`, `test-missing-data-capability-gate.R`
- `vignettes/julia-engine.Rmd`, `vignettes/missing-data.Rmd`

## 5. Checks Run

All runs were on Totoro, at drmTMB `e1e6ef0ec` installed into a private library
for this task (each test run printed that library path) and DRModels.jl
`3284a29d4`.

- R 4.6.1: 41 lognormal and 72 Student-t assertions passed. The missing-data
  capability test (11), the Julia family registry test (24), the bivariate
  Gaussian missing-response test (66) and the encoded missing-response test (75)
  also passed.
- Live bridge with Julia 1.13.5 and 1.10.14: 64 partial-pair, 82 lognormal and
  58 Student-t assertions passed on each version, with no failures and no skips.
- Nine DRModels.jl test files passed on both Julia versions: lognormal (119),
  lognormal weights (27), missing default (97), Student-t (17), bivariate
  missing response (16), bivariate refusals (13), lognormal simulation (17),
  coverage accessors (40) and Gamma animal slopes (44).
- A fresh comparison of native R, native Julia and the bridge on one simulated
  data set per family, with five missing response cells in four rows (one row has neither response). All 70 checks
  passed on both Julia versions: row counts, log-likelihood (largest gap
  1.5e-12), parameters (largest gap 5.3e-07), which cells are measured, fitted
  values, response residuals, and the complete-pair filter written in the guides.
  Six deliberately wrong comparisons were all caught. Scripts and output:
  `docs/dev-log/rank-selection/receipts/parity-finish/P5/` in the evidence
  folder. The first run of the comparison reported six failures, all from the
  script lining up the bridge's alphabetical parameter blocks by position. It
  now matches by block name and position, as the package tests do; the
  first-run output is kept.

## 6. Tests of the Tests

The bridge tests require a refusal when Julia returns the wrong row count and
when a predictor is missing. The native tests compare the likelihood with an
independent calculation.

The new refusal tests were run before the fix. Six of them failed then: the
no-pair data reached Julia, `mvbind()` and the transformed response gave other
messages, an infinite value reached Julia, and the native message still named
the Gaussian family. The Julia no-pair test failed twice on the same data
before the change. Each test replaces Julia with a stub that fails with its own
message, so a passing test also shows that Julia was never started.

## 7a. Issue Ledger

Closed: the live bridge route had no committed test. See DRModels.jl pull request 1743 for the
DRModels.jl side.

Found and fixed on the way: `test-missing-data-capability-gate.R` listed the
response families without `biv_lognormal` and `biv_student`, which the code
already counted, so it failed on this branch's base commit (`ca16dbb53`) with
one failure before any change here. It now lists them. It was not run on the
current main branch; main's family list does not yet have those two names.

Found after the pull request opened, by another session's full test run: three
older tests still expected partial pairs to be refused, and the capability
ledger had no rows for the two families, so the runtime ledger check would have
failed. The tests now match the new behaviour. The ledger has two new
missing-response rows at G1 (implemented, no recovery evidence), and the
missing-data guide lists both families without a tick. The number of
missing-response routes went from 18 to 20. The 18 verified routes are
unchanged. After this change, 116 test files covering missing data, the
bivariate families and the ledger passed on Totoro (6416 assertions, no
failures), as did the runtime, profile-manifest and profile-fence checks.

## 8. Consistency Audit

The family help pages, missing-data help, residual help and both articles
describe the same limits. The `miss_control()` help and `NEWS.md` now state
that `NA` and `NaN` both count as missing and that the bridge refuses the
inputs above before Julia starts.

## 9. What Did Not Go Smoothly

Julia crashed inside R on the test machine until Julia's own `libunwind` was
preloaded. The crash happened before any package code ran.

The first live-bridge run on a Julia 1.13 checkout failed to start because R
picked up Julia 1.12.6; the Julia home has to be set for the R session, and the
refusal said so clearly. The comparison script's first run is described under
checks.

## 10. Known Residuals

The bridge returns residuals for each response as two named vectors. Native R
returns a two-column matrix. Agreement was checked on simulated data only.

## 11. Team Learning

Confirm that `1 + 1` works through the bridge before reading a bridge failure as
a package failure.

## 12. Cross-Product Coverage

Covers unweighted fixed-effect ML fits. It does NOT cover weights, random or
structured effects, predictors on scale or correlation, missing predictors,
REML, interval inference, or Pearson and quantile residuals. Weights with
`response = "include"` are refused through the bridge, and a test now says so.
Agreement was checked on one simulated data set per family, so it is not a
coverage or accuracy claim. drmTMB pull request 2071 edits `R/drmTMB.R` and
`src/drmTMB.cpp`, which this branch also edits.
