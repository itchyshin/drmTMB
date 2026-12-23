# Check log: zero-weight Pearson residuals and simulate() (#1988)

**Date:** 2026-12-13
**Branch:** `cursor/1213w8-1988-zero-weight-rows`
**Base:** `origin/main` `8d950ba76517d6edf189fdf96404626fcf546e21`

## Failure on main

Issue #1988 is open. On `origin/main`, R 4.3.3, `pkgload::load_all()`:

```r
set.seed(112921)
d <- data.frame(y = rnorm(20), x = rnorm(20), w = c(rep(0, 5), rep(1, 15)))
fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = d, weights = d$w,
              control = drm_control(se = FALSE))
residuals(fit, type = "pearson")[d$w == 0]
# -0.011, 0.4272, -0.5695, -0.198, 0.7332   all finite
nobs(fit)  # 20
```

`set.seed(112922); simulate(fit, nsim = 1)[[1]][d$w == 0]` was also finite
(0.1479, 0.5557, -0.3303, 0.0721, -0.4663).

`stats::residuals(glm(y ~ x, data = d, weights = d$w), type = "pearson")` is 0
on those rows. `stats::simulate.glm()` for that Gaussian fit is `NaN` there
(R warns `NAs produced`). Response residuals from both packages stay finite.
`nobs()` is unchanged and still counts the zero-weight rows.

## Verification

`pkgload::load_all()` on R 4.3.3, TMB from the user library, `NOT_CRAN=true`.
No failures, errors, skips, or warnings:

| File | Tests | Expectations |
| --- | --- | --- |
| `tests/testthat/test-zero-weight-residuals-1988.R` | 6 | 48 |
| `tests/testthat/test-missing-data-robustness.R` | 6 | 15 |
| `tests/testthat/test-gaussian-location-scale.R` | 11 | 80 |
| `tests/testthat/test-missing-response-gaussian.R` | 4 | 52 |
| `tests/testthat/test-poisson-mean.R` | 14 | 138 |

The new file's length-mismatch expectation errors, and its positive-row
Pearson values match `(y - fitted) / sigma` and the fit that drops the
zero-weight rows.

## Stale-wording search

```sh
rg -n "meta_gaussian|tau ~" README.md NEWS.md docs/design docs/dev-log/internal-roadmap.md vignettes R tests
rg -n "zero weight|weight 0|Pearson residual" README.md docs/design vignettes
```

No README or vignette claim says Pearson residuals or `simulate()` return a
finite value on a weight-0 row. `docs/design/22-likelihood-weights.md` now
states the `NA` rule. Historical dev-log notes were left as written.
