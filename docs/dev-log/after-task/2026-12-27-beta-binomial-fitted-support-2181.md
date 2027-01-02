# After task: beta-binomial fitted mass outside count support (refs #2181)

Reader: an R package contributor checking that `fitted_distribution()` for a beta-binomial fit behaves like a discrete count distribution.

## 1. Goal

Make beta-binomial `fitted_distribution()$d()` assign probability only on the integer counts `0, 1, ..., trials`. Counts outside that support, including negative and non-integer values, should have mass 0 and log-mass `-Inf`. The CDF and quantile functions should follow the same discrete-count conventions as `pbinom()` and `qbinom()`.

## 2. Implemented

`drm_beta_binomial_dpmf()` still evaluates the gamma-ratio log mass used by the compiled likelihood, then sets that log mass to `-Inf` when the count is non-finite, negative, non-integer, or greater than `trials`. `NA` counts stay `NA`. `p()` uses `floor(y)`, returns 0 below 0 and 1 at or above `trials`, and now returns `NA` for `NA`. `q()` remains the right inverse on `[0, 1]` and returns `NaN` outside that interval. Scalar count and probability arguments recycle across fitted rows. `fitted_distribution()$d()` accepts `log = TRUE`.

On the issue fixture, first-row masses at `-0.3`, `0.7`, and `9.3` are now 0. Masses at `0`, `1`, and `9` stay positive, and the nine-trial support still sums to 1.

## 3a. Decisions and Rejected Alternatives

The compiled likelihood is unchanged. The support mask lives in the R density used by `fitted_distribution()`, because that is the public object named in #2181. `dbinom()` warns on non-integer `x`; this density returns 0 without a warning, matching the existing cumulative-logit mask.

## 4. Files Touched

- `R/family-dpq.R`
- `tests/testthat/test-beta-binomial-fitted-support-2181.R`
- `docs/dev-log/check-log.d/2026-12-27-beta-binomial-fitted-support-2181.md`
- `docs/dev-log/after-task/2026-12-27-beta-binomial-fitted-support-2181.md`

## 5. Checks Run

See `docs/dev-log/check-log.d/2026-12-27-beta-binomial-fitted-support-2181.md`. Targeted testthat totals: 374 passes, 0 failures, 0 errors, 1 skip.

## 6. Tests of the Tests

The new regression file failed on `origin/main` `R/family-dpq.R` (26 passes, 10 failures, 4 errors before testthat stopped) and passed on this branch (82 passes).

## 7a. Issue Ledger

#2181 remains open. No overlapping open PR addressed the same fitted-mass bug. The issue tracker was otherwise left unchanged.

## 8. Consistency Audit

`rg -n "fitted_distribution|beta_binomial" README.md docs/design/03-likelihoods.md vignettes` still describes the same public family and accessor. Likelihood parameterization did not change, so `docs/design/03-likelihoods.md` was left as is. `NEWS.md` was not edited.

## 9. What Did Not Go Smoothly

The VM started without R. Installing R, TMB, and the package was required before the issue fixture could be fitted.

## 10. Known Residuals

Julia-engine fits use the same R `fitted_distribution()` adapter, so they inherit this mask. A live Julia fit was not re-run here. Full `R CMD check` was not run.

## 11. Team Learning

A discrete fitted density built from `lgamma()` needs an explicit support mask. Integer endpoints can look correct because `lgamma()` of a non-positive integer is infinite, while nearby non-integers still receive positive mass.

## 12. Cross-Product Coverage

gllvmTMB was not checked. Binomial `fitted_distribution()` already routes through `dbinom()`/`pbinom()`/`qbinom()` and was not changed.
