# Gaussian Pearson residuals and frequency weights

## Claim

Univariate Gaussian `residuals(fit, type = "pearson")` omitted the likelihood weight. On `origin/main` at `8d950ba76517d6edf189fdf96404626fcf546e21`, issue #1877 still reproduced: response residuals matched `glm`, and Pearson residuals were `(y - mu) / sigma` with no `sqrt(w)`.

## Local evidence

R 4.3.3. `set.seed(1)`, `n = 30`, `weights` in `{1, 2, 3, 4}`.

- Response residual max absolute difference versus `stats::residuals.glm(..., type = "response")`: `3.62e-12`.
- Pearson residual was exactly `(y - mu) / sigma` (max absolute difference `0`).
- Constant `weights = 2`: `residuals(drm) / residuals(glm)` was `0.7792` on every row, equal to `1 / (sigma * sqrt(2))` with `sigma = 0.9075`.
- Multiplying the unfixed Pearson residual by `sqrt(w) * sigma` matched the glm Pearson residual (max absolute difference `1.39e-11`).

The new test failed on the unfixed install (five expectations) and passed after the change.

## Commands

```sh
NOT_CRAN=true Rscript -e 'testthat::test_file("tests/testthat/test-gaussian-location-scale.R")'
NOT_CRAN=true Rscript -e 'testthat::test_file("tests/testthat/test-missing-response-gaussian.R")'
NOT_CRAN=true Rscript -e 'testthat::test_file("tests/testthat/test-dinnage-audit-m2.R")'
```

Results: gaussian location-scale `PASS 87 | FAIL 0 | SKIP 0`; missing-response Gaussian `PASS 52 | FAIL 0 | SKIP 0`; Dinnage M2 `PASS 42 | FAIL 0 | SKIP 0` after exposing `drm_softclamp_log_sd` (that file calls the internal by name; `test_file()` outside `test_check()` does not).

`logLik()` versus `glm` was not equal (`-79.31` versus `-39.66` at weight 2). Coefficients matched. This slice does not change the likelihood.
