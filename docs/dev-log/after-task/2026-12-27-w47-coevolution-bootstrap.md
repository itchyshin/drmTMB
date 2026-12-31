# Two traits with independent observation errors

## 1. Goal

Test whether a residual association remains after allowing the species
means of two Gaussian traits to covary along a tree.

## 2. Implemented

For the null model with `rho12 = ~0`, the bootstrap in `anova()` draws a
fresh pair of species effects at each tip. Repeated measurements of a
species share those effects. Each measurement gets its own independent
errors. The code factors the sparse tree precision once per comparison.

## 3a. Decisions and Rejected Alternatives

I used the existing zero-column formula. It preserves the null in each
refit and leaves six estimable fixed coefficients in `vcov()`. Mapping out
a fitted intercept left a missing variance and the original formula would
estimate that intercept again. I limited the change to the comparison
because the standalone simulation method was outside the allowed files.

## 4. Files Touched

- `R/coevolution-simulation.R`
- `R/model-comparison.R`
- `tests/testthat/test-w47-coevolution-bootstrap.R`
- `vignettes/phylogenetic-models.Rmd`
- `docs/dev-log/check-log.d/2026-12-27-w47-coevolution-bootstrap.md`
- This report in `docs/dev-log/after-task/` under the same filename.

## 5. Checks Run

The [check log](../check-log.d/2026-12-27-w47-coevolution-bootstrap.md)
records the Julia replay, R installation, ten test files and rendered
example. All 550 assertions passed. Two warnings came from the existing
mapped-intercept test and three optional tests skipped.

## 6. Tests of the Tests

Before the fix the public comparison stopped at the marginal simulation
guard. A second probe returned a p-value after the tree changed between
fit and refit. The regression now requires an error in that case. Separate
tests reconstruct the covariance and repeat the bootstrap refits by hand.

## 7a. Issue Ledger

[Issue 2027](https://github.com/itchyshin/drmTMB/issues/2027) remains open.
[PR 2028](https://github.com/itchyshin/drmTMB/pull/2028) supplied the
reference data and checked six covariance entries. This change exercises
the actual redraw and model comparison. No GitHub state changed.

## 8. Consistency Audit

The vignette distinguishes covariance between species effects from
residual covariance. With tree correlation matrix A and species covariance
G on the R scale, observations from tips i and j share A[i,j] times G.
Only the observation's own diagonal receives its residual variance.
No formula grammar, likelihood, export or site navigation changed.

I searched the README, roadmap, limitations, NEWS, grammar and site index
for `rho12 = ~ ?0|bootstrap.*phylo|phylo.*bootstrap|correlated.*structured.*simulat`.
Existing profile and interval claims concern other procedures.

## 9. What Did Not Go Smoothly

The local prebuilt package differed from the branch. I compiled a clean
copy of the branch and used that library for the checks.

## 10. Known Residuals

Standalone `simulate()` still needs `re.form = NULL` for this pair. It
conditions on the fitted effects. The next change to that method can reuse
the tested draw function when the file is available.

## 11. Team Learning

A likelihood comparison can admit a permutation of rows. A bootstrap
that replaces both responses by position needs identical row order.
The comparison now checks the rows and both refitted trees.

<!-- Memory receipt: drmTMB current state and WHAT-WORKS informed the source comparison and public formula check. -->
<!-- Golden Set: outside this numerical change. -->

## 12. Cross-Product Coverage

The checks cover native Gaussian ML, two correlated phylogenetic
intercepts, independent observation errors, response masks and a separate
Julia reference run. This work does NOT cover other providers, random
slopes, `meta_V()`, non-unit weights, interval coverage, the live JuliaCall
bridge or a full package check.

### Paired refit check, 31 December

On Totoro, I supplied three pairs of log likelihoods to the bootstrap
test. The full model lost one log likelihood unit in the first pair.
The original code counted that pair as a zero and gave p = 0.50. The
repair excludes it, keeps a rounding error of about 1e-14 as a zero and
gives p = 2/3. A reversal of one unit in the observed statistic stops
the comparison. All 57 focused checks passed after the four new
expectations failed on the original code. The other bootstrap methods
keep their existing rules. This check does not measure coverage.
