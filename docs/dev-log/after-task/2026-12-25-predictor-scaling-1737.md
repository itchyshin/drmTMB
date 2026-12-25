# After Task: Default predictor-scale Wald SEs for refs #1737

Reader: an applied user who fits `drmTMB()` with a year, an elevation in centimetres, or another large location predictor, and a package contributor reviewing the Wald standard errors.

## Goal

Issue #1737 reports that multiplying a location predictor by `1e4`, or shifting it by `1000`, leaves coefficients and logLik right but makes Wald standard errors wrong or missing. On current `main`, that default path still matches the issue table. The opt-in `drm_control(condition_mu_fe = TRUE)` already maps the SEs back, but the issue reproducer does not set that control.

## Implemented

Default `drmTMB()` now takes the existing mu-design conditioning path when a non-intercept location column has sample SD at least `1e3`, SD at most `1e-3`, absolute mean at least `1000`, or any absolute value at least `1000`. The optimiser and Hessian run on the centred and scaled design. Coefficients and the covariance are mapped back, and the returned fit keeps the original design. Well-scaled designs stay on the ordinary path. `condition_mu_fe` still defaults to `FALSE`; `TRUE` still requests conditioning for every supported design.

The inflated-SE status rule now reads location SEs on that same centred and scaled design. Without that step, a correct slope SE on `x * 1e-4` (about 400) and a correct intercept SE for a year predictor would still be labelled `degenerate`.

## Mathematical Contract

For non-intercept column `j`, `x*_j = (x_j - c_j) / s_j`. Coefficients map as `beta = J beta*`, and `V = A V* A'` with `A = J` on the `beta_mu` block. Location is `mu`, scale is `sigma`, and residual correlation remains `rho12`. No likelihood or formula grammar changed.

## Files Changed

- `R/fe-affine.R`: default-path trigger, silent fallback when the automatic path cannot run, and unit-free location SEs for the inflation check.
- `R/drmTMB.R`: apply conditioning when the control is `TRUE` or the design is poorly scaled.
- `R/check.R`: judge inflated location SEs on the conditioned design.
- `R/control.R` and `man/drm_control.Rd`: document the default-path trigger without changing the `FALSE` default.
- `docs/design/03-likelihoods.md`: record the conditioning map.
- `tests/testthat/test-predictor-scaling-1737.R`: default-path regression tests.
- This report and `docs/dev-log/check-log.d/2026-12-25-predictor-scaling-1737.md`.

## Checks Run

Local R 4.3.3, TMB 1.9.27, Ubuntu 24.04. Tests used `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, and `TMB::openmp(1)`.

Before the change, the issue reproducer on `origin/main` matched the report: binomial `x * 1e4` slope SE `1.12225e-05` under `converged` (expected `3.99625e-06`), and `x + 1000` was `degenerate` with `SE=NA`.

After the change, the same reproducer returned the expected SEs and `converged` for binomial, nb2, beta, poisson, and gamma.

- `tests/testthat/test-predictor-scaling-1737.R`: `FAIL 0 | WARN 0 | SKIP 0 | PASS 96`
- `tests/testthat/test-predictor-affine-se-1737.R` with `NOT_CRAN=true`: `FAIL 0 | WARN 0 | SKIP 0 | PASS 51`
- `tests/testthat/test-convergence-status-twin.R`: `FAIL 0 | WARN 0 | SKIP 0 | PASS 141`

## Tests Of The Tests

The new default-path tests failed on the pre-change installed package: binomial `x * 1e4` SE did not match `SE(x) / 1e4`, and shifted predictors were `degenerate`. The year-like test requires a finite slope SE and `converged` after a `+ 2020` shift. The REML test checks that the automatic path does not emit the opt-in warning.

## Consistency Audit

```sh
rg "meta_gaussian|tau ~|rho ~|meta_known_V\\([^V]" R/fe-affine.R R/check.R R/drmTMB.R R/control.R tests/testthat/test-predictor-scaling-1737.R docs/design/03-likelihoods.md
```

The design note still mentions `tau ~ x4` as a shape-parameter example, which is existing text. README status, NEWS.md, known limitations, formula grammar, and pkgdown navigation were left unchanged because this task was instructed not to edit `NEWS.md`, and the public default of `condition_mu_fe` remains `FALSE`.

## GitHub Issue Maintenance

Issue #1737 remains the report. This branch addresses the default-path SE and status failures. The issue was not closed or commented from this run.

## What Did Not Go Smoothly

`graft` is not installed here, so the conditioning path was read from `R/fe-affine.R` and `R/drmTMB.R`. The first default-path trigger used `abs(mean) >= 1000` and missed the issue shift `x + 1000`, whose sample mean is `999.9904`. The trigger now also uses `max(abs(column)) >= 1000`.

## Team Learning

A correct Wald SE can still be labelled `degenerate` when the inflation rule uses the user's predictor units. After mapping coefficients back, judge inflation on the same centred and scaled design that produced the Hessian.

## Known Limitations

Bivariate `mu1`/`mu2` designs, REML, priors, missing-data terms, temporal terms, and a response that is already rescaled internally stay on the design as supplied. Sigma-design conditioning is still omitted. A poorly scaled predictor on those routes can still give unit-dependent SEs.

## Next Actions

Review the draft pull request. Do not merge it from this task.
