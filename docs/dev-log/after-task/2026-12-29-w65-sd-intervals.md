# Wave 65 group SD intervals

## 1. Goal

For [#2095](https://github.com/itchyshin/drmTMB/issues/2095), check whether
refit failures change which group standard deviations (SDs) the four methods
accept. Use the same responses in both languages.

## 2. Implemented

The internal comparison returns the accepted runs on a grid and the larger
set that could survive if unresolved draws favour inclusion. It reports
the gaps, each set's span and whether the grid ends inside a possible
run. A rejected value between two runs stays rejected.

## 3a. Decisions and Rejected Alternatives

I chose 39 draws per candidate and 39 separate percentile draws per example
to test the 0.05 cutoff with a minimum corrected probability of 0.025.
The empirical inverse CDF puts both 95% limits at the sample extremes for
39 draws. A single failure can leave the upper limit unknown. The
experiment keeps both bounds.

## 4. Files Touched

* `R/group-sd-intervals.R` computes all four sets.
* `tools/drmjl-parity/sd-intervals/` holds `README.md`, `run.R`, `refit.R`,
  `refit.jl` and `compare.R`.
* `tests/testthat/test-w65-sd-intervals.R` uses
  `tests/testthat/fixtures/w65-sd-intervals/reference.csv`.
* `docs/dev-log/check-log.d/2026-12-29-w65-sd-intervals.md` and
  `docs/dev-log/after-task/2026-12-29-w65-sd-intervals.md` record the checks.

## 5. Checks Run

R CMD INSTALL succeeded. Seven testthat files passed 909 assertions
on Totoro in 46.75 seconds without warnings or skips. The new file
accounted for 377 assertions. The other six covered basic bootstrap
intervals, profile interpolation and ties, Gaussian random intercepts,
Gaussian Julia accessors and Julia group SD labels.

The [run log](../check-log.d/2026-12-29-w65-sd-intervals.md) records
1,994 paired free fits and 1,760 constrained comparisons. The largest
likelihood-ratio difference was below 1e-8. Both engines gave the same
decisions. Withholding 410 boundary draws left 11 of 44 calibrated
decisions and 24 of 44 percentile decisions unresolved.

## 6. Tests of the Tests

After a test replaced the free fit with an error, the runner aborted.
It now records the draw ID and the failure. A separate test breaks the
constrained fit and verifies that the free fit survives. The rank test
catches a floating-point error that picked the second draw for the 2.5th
percentile of 40 sorted draws.

## 7a. Issue Ledger

The comparison extends the single example in #2224 and the three-candidate
checks in #2226. Issue #2095 remains open for a coverage study. I made
no changes on GitHub.

## 8. Consistency Audit

I searched `README.md` and `docs/design/` for `group.sd.intervals`,
`bootstrap.calibrated profile` and `calibrated group.sd`. The existing
random-effects design addresses group-specific scale predictors. This
comparison concerns a single intercept SD. The public formula, likelihood,
help, pkgdown navigation and interval defaults stay unchanged.

## 9. What Did Not Go Smoothly

One constrained fit stopped with a singular convergence code. A BFGS retry
helped, but two draws still missed the gradient check. A Newton step
reduced the gradients below 5e-11 on those draws. The first broader
test run lacked the covariance helper and testthat edition settings.
I restored the test
environment and ran the snapshot with CRAN skips disabled.

## 10. Known Residuals

One dataset per design cannot establish coverage. Spans count distances
between adjacent accepted grid points. They leave the continuous endpoints
between tested SDs unknown. I ran focused tests and package installation,
without a full R CMD check or a site build.

## 11. Team Learning

Memory receipt: the drmTMB current-state note identified the five pinned
files. The comparison advice in WHAT-WORKS led to checking the
bridge on identical response rows. Keep each raw flag beside the
independent score check at zero.

Golden Set: the checks here concern numeric refits. No memory retrieval
rules changed.

## 12. Cross-Product Coverage

Covers: Gaussian maximum likelihood with a random intercept and a residual
log SD slope in TMB and direct Julia. The R bridge supplies a separate
unrestricted fit.

Does NOT cover: constrained bridge refits, restricted maximum likelihood,
other families, random slopes or calibration of interval coverage.
