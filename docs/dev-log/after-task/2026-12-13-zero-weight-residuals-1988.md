# After Task: zero-weight Pearson residuals and simulate() (#1988)

## Goal

A row with likelihood weight 0 stays in the fitted frame and contributes
nothing to the likelihood. `residuals(type = "pearson")` and `simulate()`
were still returning ordinary finite values on that row. Report `NA` there,
without changing response residuals, `nobs()`, or the Pearson formula for
positive weights.

## Implemented

`drm_mask_zero_weight_values()` sets `NA` where `object$model$weights == 0`.
Univariate Pearson residuals and univariate `simulate()` draws already pass
through `drm_mask_missing_response_values()`. Those two methods locally bind
that name to `drm_mask_missing_and_zero_weight_values()`, which applies the
missing-response mask and then the weight-0 mask. The namespace function is
unchanged, so the wrapper does not call itself. Response residuals do not
install the binding.

Bivariate Pearson residuals, bivariate `simulate()`, the Student-t bivariate
simulate return, and the Gaussian homogeneous Toeplitz simulate return do not
go through that helper. Those returns call `drm_mask_zero_weight_values()`
directly.

`stats::glm()` is a different convention. Its Pearson residual multiplies by
`sqrt(weights)`, so a zero weight is 0. Gaussian `simulate.glm()` divides the
variance by the weight, so a zero weight is non-finite. drmTMB weights are
row likelihood multipliers. Positive weights stay out of the Pearson
denominator (#1877) and do not rescale simulated draws. The `NA` rule matches
the missing-response mask: the row did not enter the likelihood.

## Mathematical Contract

For a univariate Gaussian row, the response residual is `y - mu` on every
modelled row, including weight 0. The Pearson residual is `(y - mu) / sigma`
on a positive-weight row and `NA` on a weight-0 row. `simulate()` draws from
the fitted distribution on a positive-weight row and returns `NA` on a
weight-0 row. The weighted log-likelihood is unchanged. `nobs()` still counts
the weight-0 row. No link, density, or formula token changed.
`docs/design/03-likelihoods.md` and `docs/design/01-formula-grammar.md` were
not edited. `docs/design/22-likelihood-weights.md` records the reporting rule.

## Files Changed

- `R/missing-data.R`: the two mask helpers
- `R/methods.R`: Pearson and `simulate()` reporting, and the roxygen contract
- `man/residuals.drmTMB.Rd`, `man/simulate.drmTMB.Rd`
- `tests/testthat/test-zero-weight-residuals-1988.R`
- `NEWS.md`
- `docs/design/22-likelihood-weights.md`
- `docs/dev-log/check-log.d/2026-12-13-zero-weight-residuals-1988.md`

## Checks Run

R 4.3.3, `pkgload::load_all()`, `NOT_CRAN=true`. See the check log for the
table. All five files: 0 failed, 0 errors, 0 skipped, 0 warnings.
`devtools::check()` and `pkgdown::check_pkgdown()` were not run.

## Tests Of The Tests

On `origin/main` the issue seed returns finite Pearson values
`-0.011, 0.4272, -0.5695, -0.198, 0.7332` and finite simulated responses, so
the new `is.na` expectations fail there. The new file also checks a
length-mismatch error from the helper, and it checks positive-weight Pearson
residuals against `(y - fitted) / sigma` and against the fit that drops the
zero-weight rows.

## Consistency Audit

```sh
rg -n "meta_gaussian|tau ~" README.md NEWS.md docs/design docs/dev-log/internal-roadmap.md vignettes R tests
rg -n "zero weight|weight 0|Pearson residual" README.md docs/design vignettes
```

No README or vignette sentence claimed a finite Pearson residual or simulated
response on a weight-0 row. `sigma`, `rho12`, and `nobs()` keep their current
meanings. Quantile residuals are named as still evaluated on a weight-0 row.

## GitHub Issue Maintenance

#1988 stays open. This change does not post an issue comment, assign anyone,
or request review. The draft pull request is the tracker link. #1877
(Pearson scaling under positive frequency weights) and #1699 (`nobs()` /
`BIC`) are separate and were not changed.

## What Did Not Go Smoothly

The first missing-response composition fixture was a straight line, so
`drmTMB()` warned `false convergence (8)`. The fixture now uses the same
cosine residual as the existing Gaussian missing-response data, and the
warning is gone. `graft` was not on `PATH`; the residual and simulate
functions were read from the issue's suspected file, `R/methods.R`.

## Team Learning

A local rebinding is easy to miss on a later edit. The comment at each
binding names the branches that return without the helper.

## Known Limitations

`residuals(type = "quantile")` is still evaluated on a weight-0 row.
`fitted()` still returns a finite mean there. Julia-engine residual methods
were not changed. `devtools::check()` was not run.

## Next Actions

Review the draft pull request. Decide later whether quantile residuals should
use the same `NA` rule.
