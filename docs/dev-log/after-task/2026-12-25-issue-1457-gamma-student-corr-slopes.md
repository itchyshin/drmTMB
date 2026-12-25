# After Task: Gamma and Student-t correlated random slopes (refs #1457)

**Reader:** the next drmTMB implementer, plus an applied user fitting
ChickWeight-style growth curves.

## Goal

Fit one ordinary unlabelled correlated intercept-slope block
`(1 + time | chick)` for `Gamma(link = "log")` and `student()`. On
`origin/main` both families refused that syntax. The independent fallback
`(1 | chick) + (0 + time | chick)` is a nested model, 4.4 log-likelihood
units worse for Gamma on ChickWeight.

## Implemented

TMB `model_type` 5 (Gamma) and 3 (Student-t) now apply the same design-17
map already used by lognormal, Poisson, and NB2:

```text
rho_re = 0.99999999 * tanh(eta_cor_mu)
u_cond,slope = rho_re * u_intercept + sqrt(1 - rho_re^2) * u_slope
```

R validators admit exactly one unlabelled `correlated_slope` term. Mixed,
labelled, missing-response, constant-within-group slope predictors, and
`sd()` formulas on the correlated block still abort. New aborts include a
`>` next-step bullet.

ChickWeight after the change:

- Gamma correlated logLik `-2302.587`, matching the issue's glmmTMB value.
- Gamma independent fallback logLik `-2306.176`.
- Student correlated logLik `-2365.137`, convergence 0, `pdHess = TRUE`.
  The fitted group-level correlation sat on the `-1` boundary.

## Mathematical Contract

The recovered group-level quantities are intercept SD, slope SD, and
`rho_re`. Residual `rho12` is unused. Report symbols are `eta_cor_mu` and
`rho_mu_re`. The binomial log-sech factorisation is not used.

## Files Changed

- `src/drmTMB.cpp`
- `R/drmTMB.R`
- `R/mspl-estimator.R`
- `tests/testthat/test-gamma-student-corr-slopes-1457.R`
- neighbour rejection tests listed in the check-log shard
- `docs/design/01-formula-grammar.md`
- `docs/design/03-likelihoods.md`
- `docs/dev-log/known-limitations.md`
- `docs/dev-log/internal-roadmap.md`
- `vignettes/formula-grammar.Rmd`
- this report and `docs/dev-log/check-log.d/2026-12-25-issue-1457-gamma-student-corr-slopes.md`

`NEWS.md` was left unchanged because this task forbade editing it.

## Checks Run

Targeted tests only, with `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`,
and `TMB::openmp(1)`:

- 10 files, 49 tests, 468 passed, 0 failed, 0 errors, 0 skips, 0 warnings.
- New regression file: 6 tests, 41 passed.

Full `devtools::test()`, `devtools::check()`, and pkgdown were not run,
because the task required targeted tests only.

## Tests Of The Tests

On `origin/main`, the ChickWeight Gamma and Student correlated formulas
aborted with `Only independent ... random intercepts and slopes`. The new
file fits those formulas, checks `n_cors == 1`, checks the design-17 map
`0.99999999 * tanh(eta_cor_mu)`, requires Gamma correlated logLik to beat
the independent fallback, recovers simulated SDs and `rho_re` within 0.30,
and keeps labelled, mixed, missing-response, and constant-x paths closed.

## Consistency Audit

Stale-wording searches:

```sh
rg -n "Only independent Gamma|correlated Gamma slopes|correlated Student-t slopes|Gamma neighbour|Gamma and labelled covariance" README.md docs/dev-log/internal-roadmap.md NEWS.md docs/dev-log/known-limitations.md docs/design/01-formula-grammar.md vignettes/formula-grammar.Rmd docs/design/03-likelihoods.md
rg -n "correlated Student-t|Correlated or labelled slopes|Correlated slopes, labelled" docs/design/01-formula-grammar.md vignettes/formula-grammar.Rmd docs/dev-log/known-limitations.md docs/design/03-likelihoods.md
```

The first search returned no remaining Gamma/Student refusal claims in the
status inventory. Remaining "correlated slopes" hits belong to beta,
beta-binomial, truncated NB2, skew-normal, and cumulative-logit. Historical
after-task notes and frozen `NEWS.md` entries were left in place.

## GitHub Issue Maintenance

Issue #1457 remains the tracking issue. This branch uses `refs #1457`.
The issue tracker was otherwise left unchanged.

## What Did Not Go Smoothly

The cloud image had no R at the start of the previous session. Source
installs of `fs`, `doBy`, and `glmmTMB` failed until Ubuntu binaries and
`libuv1-dev` were installed. `graft` was not available, so code locations
were found from the existing sources and tests.

## Team Learning

Neighbour rejection tests that used Gamma as the red positive-continuous
family should move to a still-closed Gamma neighbour, such as a labelled
`(1 + x | p | id)` block, rather than to `tweedie()`, which is a Suggests
package and is not required by those files.

## Known Limitations

Labelled covariance, mixed independent-plus-correlated terms,
missing-response integration, `sd()` formulas on the correlated block,
REML, intervals, and coverage remain unsupported. The ChickWeight Student-t
fit estimated `rho_re` at `-1`. That is a boundary point fit, not an
interval or coverage claim.

## Next Actions

Review the draft pull request. Interval calibration and labelled or mixed
neighbours need a separate task.
