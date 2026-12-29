## 1. Goal

Reduce the cost of comparing four Gaussian group standard deviation (SD)
intervals near zero while retaining failed refits in the comparison.

## 2. Implemented

A calibrated profile test can stop once every possible completion of the
planned bootstrap gives the same decision. The percentile calculation
uses ranks to ask the same question for several targets at once. The
pilot compares both methods with log-SD Wald and ordinary profile results.

## 3a. Decisions and Rejected Alternatives

I chose two datasets per design cell and 39 draws per test to check the
calculation before a coverage study. I kept two analyses of flagged fits.
One withholds each flagged result. The other accepts zero only after
checking the fitted SDs, the exact zero likelihood and the variance score.
Neither changes what a fitted model reports.

## 4. Files Touched

The internal functions live in `R/sd-calibration.R`. The pilot, direct
Julia comparator and worked example live under
`tools/drmjl-parity/sd-calibration/`. The tests use
`tests/testthat/test-w69-sd-calibration.R` and
`tests/testthat/fixtures/w69-sd-calibration/reference.csv`.
The [check log](../check-log.d/2026-12-29-w69-sd-calibration.md)
records the measured differences and times.

## 5. Checks Run

The clean source installation passed. Six test files passed 1,379
assertions with eight warnings and no skips. Two warnings concerned
degenerate fits and six concerned deprecated phylogenetic SD syntax in
existing tests. The new file passed 264 assertions without warnings.
Direct Julia, TMB and JuliaCall agreed on 1,284 public fit verdicts.
For 816 likelihood ratios the largest gap was below 1e-8.

## 6. Tests of the Tests

Changing one log likelihood by 2e-6 tripped the 1e-6 comparison on that
row. A callback that errors on the first unnecessary refit checks the
actual stopping point. A positive variance score prevents accepting zero
on the grouped control. Paired tests caught a precedence error in the
upper bound when one method was unavailable.

## 7a. Issue Ledger

[Issue 2095](https://github.com/itchyshin/drmTMB/issues/2095) remains
open. Earlier comparisons in PRs 2278 and 2281 covered fixed examples.
This pilot adds repeated datasets, paired differences and a check against
on-demand TMB fits. No issue, PR or workflow changed.

## 8. Consistency Audit

The example uses the [issue 1562 design](https://github.com/itchyshin/drmTMB/issues/1562)
and the same mean and residual SD formulas in both languages. I searched
the README and vignettes for `drm_sd_calibrate|sd-calibration|bootstrap-calibrated profile`.
No existing instructions referred to these functions. No public function,
formula grammar, likelihood, design page or pkgdown entry changed.

## 9. What Did Not Go Smoothly

The initial local JuliaCall process crashed at startup. A consistent R
library path and matching RCall environment worked. The first remote R
attempt lacked TMB on its library path. The final runs used an isolated
installation. Review also caught a label that treated draws from an
observed zero optimum as optima themselves. Only observed rows now carry
that label.

## 10. Known Residuals

The strict comparison left 13 of 20 calibrated decisions unresolved.
The separate zero check resolved those cases in this design only.
The small pilot cannot recommend an interval method. The full package
suite and site build were outside these focused checks.

## 11. Team Learning

Memory receipt: The drmTMB current-state note identifies the five C17
files. The shared guards and the working examples on matched likelihood
rows informed the checks on row identity and units. Julia's optimizer
reported success on all rows, yet the public check flagged 493.
Comparing the public checks directly avoided a false engine discrepancy.

Golden Set: I checked the regression catalogue for a matching group SD
or JuliaCall case. The new regression fixture covers these decisions.

## 12. Cross-Product Coverage

Covers: Gaussian maximum likelihood, one ordinary mean random intercept,
a varying residual SD, 10 or 30 groups and true SDs of 0, 0.1 and 0.5.

Does NOT cover: independent coverage validation, continuous set lengths,
random slopes, correlation targets, other families or restricted maximum
likelihood. Precision and cost still need agreement before validation.
