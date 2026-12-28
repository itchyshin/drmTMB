# Wave 63. Estimator checks for R and Julia

## 1. Goal

Catch interval comparisons where the two engines used different data or
different likelihoods. This addresses the objective checks in [#1740](https://github.com/itchyshin/drmTMB/issues/1740).

## 2. Implemented

Both parity scripts now verify the requested estimator, observed rows,
predictions and likelihood before comparing intervals. The pilot preserves
missing responses across simulated datasets and records failed fits. Its
qualification runs require the declared interval checks to pass.

## 3a. Decisions and Rejected Alternatives

I scoped this change to validation because the fitting code is protected
in Wave 63. The checks assume the pilot formulas, including one numeric
predictor named `x`. A new design needs its own likelihood calculation.
Comparing the two estimator labels alone missed errors when both were absent.

## 4. Files Touched

- `tools/parity-p2-pilot.R`
- `tools/parity-estimator.R`
- `tools/parity-uncited-inference.R`
- `tests/testthat/test-w63-estimator-parity.R`
- `tests/testthat/test-w63-reml-objectives.R`
- `docs/dev-log/check-log.d/2026-12-28-w63-reml-parity.md`
- `docs/dev-log/after-task/2026-12-28-w63-reml-parity.md`

The five-line PR summary is outside the repository at
`/tmp/codex-w63/logs/prbody-drmTMB.md`.

## 5. Checks Run

I used `R CMD INSTALL` on the package at `01818d55` in a temporary library
and ran `testthat::test_file()` on the two new files and nine neighbours.
All 570 assertions passed, including 150 in the new files. None skipped.
The glmmTMB comparator warned that its build used TMB 1.9.25 and the
session used TMB 1.9.27.

The [check log](../check-log.d/2026-12-28-w63-reml-parity.md) gives the
calculations, Julia version, fixtures and commands.

## 6. Tests of the Tests

The old bivariate check accepted absent Julia labels, an R REML fit paired
with Julia ML, and two REML fits for an ML request. The new checks reject
all three. Replacing the restricted likelihood with the full likelihood at
the same estimates also fails. With JuliaCall unavailable, a one-seed
`--full-pilot` saved four error rows and exited without printing success.

## 7a. Issue Ledger

I left #1740 open. The binary simulation study and the two GLLVM packages
remain outside this change. I made no changes to GitHub.

## 8. Consistency Audit

I checked the Gaussian, bivariate, masked and binomial comparisons for
the same mistake. The following search found no remaining claims that
bootstrap intervals must narrow or that bivariate profiling must fail.

```sh
rg 'GROWS with the missing|identical\(est_j, est_bridge_j\)|no ready target exists' tools/parity-{estimator,p2-pilot,uncited-inference}.R
```

The public API, formula grammar, fitting code and pkgdown pages are unchanged.

## 9. What Did Not Go Smoothly

The first R library lacked JuliaCall. A temporary JuliaCall build loaded a
second copy of R and crashed during initialisation. Running with one R
library and an isolated Julia depot let the live tests finish.

The two univariate scripts also stopped when profile differences fell
below 1e-9. The [predeclared control](../evidence/julia-r-parity/p2-g3/manifest.md)
applies to both Wald and profile endpoints. The scripts now report each
result and require at least one measured difference above 1e-9. They
still require every endpoint difference to be at most 1e-4. Tests shift
each endpoint by 2e-4 to check that the comparison rejects it.

## 10. Known Residuals

The script runs used source archives without Git metadata. I verified
the archived source files and Julia fixtures against the two Git commits
listed in the check log.

The checks use fixed examples. They cannot establish bias, root mean
squared error or interval coverage. I did not run a full package check.

## 11. Team Learning

`Memory receipt:` I used `projects/drmTMB-current-state.md` for the protected
paths and the `WHAT-WORKS` guidance to evaluate each likelihood at its own
coefficients. The Gaussian example separates three values that a comparison
of estimator names alone cannot distinguish.

`Golden Set:` The work did not change memory retrieval.

## 12. Cross-Product Coverage

The tests cover Gaussian ML and REML in both engines, a native Bernoulli
random intercept with joint Laplace integration, Julia's refusal of
binomial REML, and native Gaussian prior penalties and refits. They check
that both R entry points reject priors with REML. This work does NOT cover
Julia prior fitting, a general Cox–Reid implementation, arbitrary formulas
or repeated-sample calibration.
