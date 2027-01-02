# After task: reject fractional Binomial trials on fresh distribution tables

## 1. Goal

Readers of this note are drmTMB maintainers checking issue #2214. The task is to make `fitted_distribution()` and `exceedance()` reject a positive fractional Binomial trial total on `newdata`, matching the positive whole-number rule used by DRModels.jl.

## 2. Implemented

`drm_newdata_trials()` in `R/family-dpq.R` now rejects non-integer trial totals after the existing positive and non-missing checks. The integer test uses `abs(trials - round(trials)) > sqrt(.Machine$double.eps)`, the same tolerance as `prepare_binomial_response()`. Valid whole numbers stored as numeric `10` or integer `10L` still pass, and the helper returns `round(trials)` as numeric. Because `exceedance()`, `predict(type = "quantile")`, and beta-binomial `newdata` all go through this helper, they inherit the same rule.

On `origin/main` (`01818d55`), the issue probe stored `3.5`. `$d(2)`, `$p(2)`, and `exceedance()` then returned `NaN` with warnings, while `$q(.81)` returned `2` without a warning. After the change, both `fitted_distribution()` and `exceedance()` stop with "must contain positive whole numbers" and tell the caller to supply integer denominators such as `10` or `10L`.

## 3a. Decisions and Rejected Alternatives

The check lives in the shared `newdata` trials helper, which keeps the binomial `{d,p,q}` signature frozen and applies the same rule to beta-binomial tables. Fitted rows still reuse `object$model$trials` from the original fit, which already required integer counts.

## 4. Files Touched

- `R/family-dpq.R`
- `man/fitted_distribution.Rd`
- `tests/testthat/test-binomial-fractional-trials-2214.R`
- `docs/dev-log/check-log.d/2026-12-28-binomial-fractional-trials-2214.md`
- `docs/dev-log/after-task/2026-12-28-binomial-fractional-trials-2214.md`

## 5. Checks Run

See `docs/dev-log/check-log.d/2026-12-28-binomial-fractional-trials-2214.md`. Targeted testthat files gave 279 passes, 0 failures, 0 errors, and 3 skips.

## 6. Tests of the Tests

The new regression file failed on the unfixed installed package: four `expect_error()` calls did not see an error because `trials = 3.5` was accepted. After the validator change, those calls error, and the whole-number cases with `10` and `10L` still return finite `$d()`, `$p()`, `$q()`, and `exceedance()` values.

## 7a. Issue Ledger

This work addresses https://github.com/itchyshin/drmTMB/issues/2214 and leaves #2214 open. No other issue was opened or closed.

## 8. Consistency Audit

Searches used:

```sh
rg "meta_gaussian|tau ~|rho ~|meta_known_V\\([^V]" .
rg "full.*rejected|block.*rejected|only diagonal|planned.*implemented" README.md docs/dev-log/internal-roadmap.md NEWS.md docs vignettes
rg "trials" man/fitted_distribution.Rd R/family-dpq.R
```

`fitted_distribution()` help now states that `newdata` trial totals must be positive whole numbers. Historical DO-T3 notes in `docs/design/82-distributional-output-adequacy-do-t3-batch-a.md` still describe the original missing-column contract; they were left as phase records. `NEWS.md` was not edited.

## 9. What Did Not Go Smoothly

The cloud image had no R, so the reproduction waited on a source install of R, TMB, and drmTMB. The first beta-binomial fixture used a constant `z` column and produced a rank-deficient warning; the test now varies `z`.

## 10. Known Residuals

Julia-engine `fitted_distribution()` was not re-run here. Fitted-row tables still trust the trials stored at fit time. Full `R CMD check` was out of scope for this slice.

## 11. Team Learning

A distribution-table validator should reject inputs that make `$d()`/`$p()` and `$q()` disagree, and stop before a broken row is stored.

## 12. Cross-Product Coverage

gllvmTMB was not checked. DRModels.jl already requires positive whole trial totals; this change brings the R `newdata` path to the same integer rule.
