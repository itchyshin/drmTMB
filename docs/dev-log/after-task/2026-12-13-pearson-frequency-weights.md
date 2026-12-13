# After Task: Gaussian Pearson residuals with frequency weights

Reader: an applied user comparing a weighted Gaussian `drmTMB` fit with `stats::glm()`, and a package contributor checking the residual contract.

## Goal

Make univariate Gaussian Pearson residuals include likelihood weights so that, after multiplying by the fitted `sigma`, they match `stats::residuals.glm(..., type = "pearson")`.

## Implemented

Pearson residuals for univariate Gaussian models are now

```text
(y - mu) * sqrt(w) / sigma
```

`w` is the row likelihood weight. `sigma` is the fitted observation standard deviation. `stats::glm()` uses `(y - mu) * sqrt(w)` and leaves the dispersion out, so `residuals(fit, type = "pearson") * sigma(fit)` is the glm comparison on the same rows when no known sampling variance is present. Unit weights stay `(y - mu) / sigma`. Response residuals are unchanged. Student-t, skew-normal, and bivariate whitening are unchanged.

## Mathematical Contract

Likelihood weights remain row multipliers on `-log f(y | mu, sigma)`, as in `docs/design/22-likelihood-weights.md`. The Pearson residual scales by `sqrt(w)` so that the squared residual equals the weighted squared standardized residual `w * ((y - mu) / sigma)^2`.

## Files Changed

- `R/methods.R`
- `man/residuals.drmTMB.Rd`
- `tests/testthat/test-gaussian-location-scale.R`
- `NEWS.md`
- `docs/design/22-likelihood-weights.md`
- `docs/dev-log/check-log.d/2026-12-13-pearson-frequency-weights.md`

## Checks Run

See the check-log shard. Local counts: gaussian location-scale 87 passed, missing-response Gaussian 52 passed, Dinnage M2 42 passed, 0 failures. The new test failed on the unfixed install before reinstall.

## Tests Of The Tests

The new test failed five expectations against the unfixed package, including the constant-weight ratio and the zero-weight rows. It compares Pearson residuals with an independent `glm()` fit, and it checks unit weights still equal `(y - mu) / sigma`.

## Consistency Audit

```sh
rg "Pearson residuals divide by the fitted observation standard deviation" R man docs NEWS.md
rg "meta_gaussian|tau ~" README.md
```

The old Gaussian Pearson sentence is gone from `R/` and `man/`. `README.md` has no `meta_gaussian` or `tau ~` hit. No formula-grammar, family, or `_pkgdown.yml` change.

## GitHub Issue Maintenance

Issue #1877 was open on `origin/main` and the mismatch reproduced. This change leaves the issue open for review. No new issue was filed. No comment was posted.

## What Did Not Go Smoothly

The issue's recorded ratio `0.6874` is from `drmTMB` 0.8.2 at `2c76be05`. On current `main` the same seed gives ratio `0.7792`, which is exactly `1 / (sigma * sqrt(2))`. The weight omission is the same bug. `logLik()` does not match `glm` under these weights; the mean coefficients do. That likelihood difference was already the documented row-multiplier contract and was not changed.

## Team Learning

State the comparator equation in the regression test (`pearson * sigma` versus `residuals.glm`) when `glm` omits a dispersion that `drmTMB` models.

## Known Limitations

Bivariate Gaussian, Student-t, and skew-normal Pearson residuals do not multiply by `sqrt(w)`. Other families are unchanged. A dense known sampling covariance still cannot be combined with non-unit weights.

## Next Actions

Review the draft pull request. Do not merge from this lane.
