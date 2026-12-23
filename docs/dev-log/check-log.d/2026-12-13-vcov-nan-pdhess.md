# vcov NaN when pdHess is TRUE

## Claim

`vcov.drmTMB()` returns an all-NaN coefficient covariance, with no error, when `TMB::sdreport()` sets `pdHess = TRUE` and `cov.fixed` is NaN. Issue #1987. The reported fit is `beta_family()` with `bf(y ~ x, sigma ~ 1)` and three points.

## Reproduction before the change

R 4.3.3 on Ubuntu 24.04, package built from `origin/main` `8d950ba76517d6edf189fdf96404626fcf546e21`.

```r
dat <- data.frame(x = c(-1, 0, 1), y = c(0.2, 0.5, 0.8))
fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = beta_family(), data = dat)
```

`isTRUE(fit$sdr$pdHess)` was `TRUE`. `vcov(fit)` was a 3 by 3 matrix with 9 `NaN` entries and no error. `summary(fit)$coefficients[, "std_error"]` was `NA, NA, NA`. `fit$sdr$cov.fixed` was the same 9 `NaN` values. `drm_has_sdreport_covariance()` treats any matrix with `pdHess = TRUE` as usable, and `vcov.drmTMB()` copies those entries into the public matrix.

## Change

After the coefficient matrix is filled, `vcov.drmTMB()` aborts with class `drmTMB_vcov_nonfinite` when any entry is `NaN`. `NA` entries, which mark coefficients the sdreport does not carry, are unchanged. The check applies to the matrix that is returned, including the location block of a temporal fit. Likelihoods, formula grammar, convergence status, and exports are unchanged. `summary()` already catches a `vcov()` error, stores the message on `std_error.message`, and leaves `std_error` as `NA`.

## Checks

- `tests/testthat/test-vcov-nonfinite-nan.R`: `FAIL 0 | WARN 0 | SKIP 0 | PASS 8`.
- `tests/testthat/test-dinnage-audit-wave2b.R`: `FAIL 0 | WARN 0 | SKIP 0 | PASS 23`.
- `git diff --check`: passed, no whitespace errors.

The new file's first test fits a four-point Gaussian model, requires a finite `vcov()`, then writes `NaN` into `sdr$cov.fixed` with `pdHess` left `TRUE` and requires class `drmTMB_vcov_nonfinite`. The second test is the reported three-point beta fit. On this machine that fit still has `pdHess = TRUE` and a `NaN` `cov.fixed`, so the test requires the same class. A platform that returns a finite matrix, or that aborts because the Hessian is not positive definite, must still not return a `NaN` matrix.

## Consistency

Searched the changed files for `meta_gaussian`, `tau ~`, and `rho ~`. No matches. `sigma` remains the scale parameter in the reported formula. No design-doc equation, family, or grammar change.
