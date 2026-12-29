# Wave 71. Paired interval comparisons near zero

## 1. Goal

Measure how much unresolved decisions can change the four interval comparisons
in [#2095](https://github.com/itchyshin/drmTMB/issues/2095).

## 2. Implemented

`sd_coverage_summary()` compares coverage, inclusion of zero, availability,
grid length and acceptance at the upper edge. It pairs the same dataset across
methods and reports Monte Carlo standard errors for resolved differences.
The example with 30 groups at SD 0.1 shows why the bounds matter. One pair
resolved out of three. The observed difference was zero, but two unknown
decisions allow a difference as low as −2/3.

## 3a. Decisions and Rejected Alternatives

I chose the seven common evaluation points from the earlier pilot and treated
untried points as unknown. Only adjacent accepted points contribute length.
Using the outer endpoints alone would count rejected gaps. I used the pilot
datasets to test arithmetic. Their different grids and small counts prevent
a comparison of the statistical merits of the methods.

## 4. Files Touched

* `R/sd-coverage.R` and `tests/testthat/test-w71-sd-coverage.R`
* `tests/testthat/fixtures/w71-sd-coverage/` with `points.csv` and `reference.csv`
* `tools/drmjl-parity/sd-coverage/` with `prepare.R`, `reference.jl` and `README.md`
* This report and [the check log](../check-log.d/2026-12-29-w71-sd-coverage.md)

## 5. Checks Run

The 108 focused assertions passed on the Mac and on Totoro. The latter took
1.1 seconds. The saved refits gave 2,576 TMB and Julia likelihood ratios
within `1e-8`. The 300 summary rows matched Julia within `1e-12`.

The adjacent run used Totoro, one R worker, serial Julia refits and the
installed Wave 69 build of drmTMB 0.9.0. I sourced the new R helper separately.
The Gaussian random-intercept file passed 429 assertions and the basic
bootstrap file passed 14. The Julia profile file passed 91 and failed one.
The run took 134 seconds. A separate run without the helper took 106 seconds
and reproduced the same failure at line 554 of `test-profile-targets-julia.R`.

## 6. Tests of the Tests

The first tests failed because the summary function was missing. Four later
assertions caught the distinction between an unknown component count and
a known length. For an independent check, Julia enumerated each completion
of every saved partial grid. The R tests also checked all 243 combinations
of accepted, rejected and unknown states on five irregularly spaced points.

## 7a. Issue Ledger

I left #2095 open. The work follows the decision checks in
[#2278](https://github.com/itchyshin/drmTMB/pull/2278),
[#2281](https://github.com/itchyshin/drmTMB/pull/2281) and
[#2284](https://github.com/itchyshin/drmTMB/pull/2284).
No GitHub state changed.

## 8. Consistency Audit

I searched `README.md` and `docs/design/12-profile-likelihood-cis.md` for
`calibrated profile|sd_coverage_summary|coverage.*interval`. The helper is
internal. The worked example uses saved decisions. Public defaults, formulas,
likelihoods, help pages and site navigation stay unchanged.

Memory receipt: The project routing notes and cross-repository guards led
me to check the branch, protected files and live pull requests first.

Golden Set: I checked the project lookup entry and read the current state
note. The checkout and saved refits supplied the numerical evidence.

## 9. What Did Not Go Smoothly

The first isolated test run lacked a covariance helper, snapshot settings
and the Julia path. Restoring those and using the package test edition
resolved the setup errors. The remaining live failure accepts `mu` and
`sd_phylo` as inputs beyond the expected list of aliases. Both runs show it.

## 10. Known Residuals

The full package suite was outside this focused run. The saved bridge
output has unrestricted fits only. Direct Julia recorded Wald errors
for six datasets. The twelve later Wald comparisons use TMB estimates.
A future validation needs an agreed precision target and compute budget.

## 11. Team Learning

Register all datasets and candidate values before fitting. A missing grid row
can otherwise join two accepted runs and make the interval appear longer.

## 12. Cross-Product Coverage

This checks Gaussian random-intercept SDs for 10 and 30 groups at true SDs
of 0, 0.1 and 0.5. It does NOT cover continuous endpoints, other families,
random slopes, correlations or independent validation of 95% coverage.
