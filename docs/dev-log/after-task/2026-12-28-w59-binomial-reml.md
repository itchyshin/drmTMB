# Binomial fits with extreme offsets

## 1. Goal

Keep binary ML and REML fits usable when a few rows have nearly certain
outcomes. Check the group standard deviation (SD) against the same Laplace
approximation in Julia.

## 2. Implemented

The cloglog success term now keeps the linear predictor when its exponential
underflows. For probit, the code evaluates the smaller tail before the
normal distribution function rounds to one. The fitted model is unchanged.

## 3a. Decisions and Rejected Alternatives

Clipping probabilities would change the score. The new formulas preserve
the derivative of the log probability. The tests compare tiny values by
ratio so an erroneous zero cannot pass an absolute tolerance.

## 4. Files Touched

The change covers `src/drm_numeric.h`, `tests/testthat/test-w59-binomial-reml.R`,
three CSVs in `tests/testthat/fixtures/w59-binomial-reml/`, the Julia
[reference script](../../../tools/drmjl-parity/binomial-reml/reference.jl),
this report and the [check log](../check-log.d/2026-12-28-w59-binomial-reml.md).

## 5. Checks Run

The 227 new checks passed. Eight existing files added 220 passing checks.
Two warnings concerned separated data in `test-log1mexp-ad.R`. A third
reported that glmmTMB was built against TMB 1.9.25 while R loaded 1.9.27.
The glmmTMB comparison passed.

## 6. Tests of the Tests

On `01818d55`, the new tests recorded 17 failed assertions and two optimizer
errors. With the fix, both cloglog fits converged. Across the three links,
the largest absolute difference in ML standard errors between R and Julia
was below 5.5e-8. The 12 fixed-point checks also compared the derivative
with respect to log SD.

## 7a. Issue Ledger

[Issue #1740](https://github.com/itchyshin/drmTMB/issues/1740) remains open
for wider validation. No issue or pull request was changed.

## 8. Consistency Audit

The tests use the ordinary random intercept documented in `man/drmTMB.Rd`.
The formula, likelihood parameterisation and public interface stay the same.
No design, roxygen or pkgdown changes were needed.

## 9. What Did Not Go Smoothly

Adding four zeros at offset -500 to a separate 320-row sample gave starting
coefficients of -4.4e14 and -7.2e14. The optimizer still failed on that
case. With offsets of both signs, the committed example starts at -0.46
and 0.30, so it isolates the likelihood calculation.

## 10. Known Residuals

A genuine cloglog failure still costs `exp(eta)`. That loss exceeds double
precision for predictors above about 710. The full package check was outside
this focused run.

## 11. Team Learning

Compare the fit with and without the nearly certain outcomes. Inspect the
starting values separately when the two runs disagree.

Memory receipt: The project notes on C17 and the cross-repo guide to
checking fitted objects informed the source exclusions and the checks
on the fitted covariance.

Golden Set: The self-test passed. The small-sample example checks numerical
agreement and makes no claim about interval coverage.

## 12. Cross-Product Coverage

This checks logit, probit and cloglog under ML and joint Laplace REML.
Julia supplied direct ML fits and an independent calculation for REML.
The comparison does not cover native Julia REML, the R to Julia bridge,
bootstrap intervals or repeated-sample calibration. The tests verify that
REML still refuses priors.
