# Finite fitted masses for truncated and hurdle NB2 at small means

## 1. Goal

Make `fitted_distribution(fit)$d()` return the conditional probability of
positive counts for truncated and hurdle NB2 when the underlying mean is
small and positive.

## 2. Implemented

`drm_truncated_nbinom2_density()` evaluates the NB2 log mass and
subtracts the log probability of a positive count. It obtains the latter
with `log(-expm1(log_p0))`, so rounding the zero probability to 1 cannot
cause a division by zero. The hurdle calculation uses the same density
and assigns the exact mass `hu` to zero.

## 3a. Decisions and Rejected Alternatives

The density uses the existing `stats::dnbinom()` mean and size
parameterization. The closed hurdle-Poisson draft #1443 already carries
related CDF and quantile work. Its diff still evaluates the NB2 density
with `1 - p0`.

## 4. Files Touched

- `R/family-dpq.R`
- `tests/testthat/test-family-dpq-batchC.R`
- `docs/dev-log/check-log.d/2026-12-12-nb2-fitted-density.md`
- `docs/dev-log/after-task/2026-12-12-nb2-fitted-density.md`

## 5. Checks Run

The check-log shard records the regression, package tests, and Julia
comparison.

## 6. Tests of the Tests

At size 1, NB2 conditional on a positive count is a geometric distribution
starting at 1. The new regression uses that closed form at means of
`1e-18`, `1e-10`, and 2 for counts 1 and 2. Both density assertions
failed on the original source. Both zero-mass assertions passed.

## 7a. Issue Ledger

The search for `truncat|hurdle|fitted.distribution|mass` turned up #1924
and #1775. Those concern fitted means and random effects, respectively.
The issue tracker was left alone.

## 8. Consistency Audit

I ran `rg -n 'fitted_distribution|distributional outputs' README.md NEWS.md docs/dev-log/known-limitations.md vignettes`.
The documented formulas, teaching examples, and pkgdown navigation still
apply. The existing batch C tests compare the fitted density with the TMB
objective for both families.

## 9. What Did Not Go Smoothly

The first install could not resolve the normal R dependencies in the
private library. Setting the normal user library as a read-only
dependency path resolved the install.

## 10. Known Residuals

The extreme-mean CDF and quantile paths still use their original
arithmetic on main. Related changes are available in closed draft #1443.

## 11. Team Learning

Memory receipt: the LOAD-FIRST manifest and the file-level lane preflight
led to checking the remote diff before editing. That exposed #1443's
overlapping CDF and quantile work and showed that its density still had
the same bug.

Golden Set: outside this numerical check.

## 12. Cross-Product Coverage

This change covers the truncated NB2 density and the positive-count
density in hurdle NB2, including the latter's zero mass. The Julia
comparison covers log probabilities at fixed parameters. It does NOT cover
CDFs, quantiles, simulation, or optimizer behavior.
