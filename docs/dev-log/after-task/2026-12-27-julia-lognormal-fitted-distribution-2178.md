# After Task: Julia lognormal fitted_distribution uses meanlog on training rows

## Goal

A Julia-engine `lognormal()` fit should return the same fitted distribution for the training rows and for those same rows supplied as `newdata`. Native `mu` is `meanlog`. The lognormal median is `exp(meanlog)`. This task is for drmTMB contributors and for applied users who call `fitted_distribution()` on an `engine = "julia"` lognormal fit. Refs #2178; leaves #2178 open.

## Implemented

`predict_parameters.drmTMB_julia()` reuses stored `bridge$dpars` on training rows when `type = "response"`. DRM.jl stores univariate lognormal `mu` as the median. `fitted_distribution()` then passed that median to `stats::qlnorm(..., meanlog = params$mu)`, so `$params$mu` and `$q(0.5)` disagreed with the `newdata` path, which reconstructs `meanlog` through `predict()`.

The stored-row branch now maps univariate lognormal `mu` with `log()` onto the native identity-link scale. Stored `sigma` was already the positive `sdlog` and is unchanged.

## Mathematical Contract

For a lognormal observation, `log(Y)` is Normal with mean `mu` and SD `sigma`. Native drmTMB stores and predicts `mu` as that `meanlog`. DRM.jl's bridge payload stores the response-scale median `exp(mu)`. The mapping used here is `meanlog = log(stored_mu)` on finite positive stored medians.

`fitted_distribution()$q(0.5)` is therefore `exp(meanlog)` on both the training-row call and the `newdata = d` call.

## Files Changed

- `R/predict-parameters.R`
- `tests/testthat/test-julia-lognormal-fitted-distribution.R`
- `docs/dev-log/check-log.d/2026-12-27-julia-lognormal-fitted-distribution-2178.md`
- `docs/dev-log/after-task/2026-12-27-julia-lognormal-fitted-distribution-2178.md`

## Checks Run

Targeted `testthat` only, with `OMP_NUM_THREADS=1` and `OPENBLAS_NUM_THREADS=1`, after `TMB::openmp(1)`:

- `tests/testthat/test-julia-lognormal-fitted-distribution.R`: 20 passed, 0 failed, 0 skipped.
- `tests/testthat/test-julia-prediction-scales.R`: 75 passed, 0 failed, 1 skipped because the live Julia engine is not installed.

The new tests failed on the pre-fix stored-median mapping (11 failures). `tools/wrong_close_guard.py` is absent from this checkout. Full `R CMD check` was not run.

## Tests Of The Tests

The new file builds a `new_drmTMB_julia()` object whose stored `dpars$mu` is `exp(meanlog)`, matching the documented DRM.jl payload. It then requires exact agreement of `$params$mu` and `$q(0.5)` between `fitted_distribution(fit)` and `fitted_distribution(fit, newdata = d)`. A `sigma ~ x` fixture checks that a predictor-dependent `sdlog` stays on the response scale. An `offset()` fixture checks that the stored-row mapping still recovers `meanlog`. A non-positive stored median is refused.

## Consistency Audit

`predict.drmTMB_julia()` already returns native lognormal `mu` as `meanlog` on both `type = "link"` and `type = "response"`. The stored-row `predict_parameters()` shortcut was the path that skipped that contract. Native TMB `fitted_distribution()` is unchanged. `NEWS.md`, `AGENTS.md`, and `docs/dev-log/check-log.md` were left untouched.

## GitHub Issue Maintenance

Issue #2178 described this stored-median versus `meanlog` mismatch. No open pull request already addressed it. This change leaves #2178 open. Related #2177 (`fitted()` / `residuals()` with an offset) and #2180 (`predict_parameters()` scale table) were inspected and not taken as the scope of this slice.

## What Did Not Go Smoothly

The VM had no R at the start of the session, so the package had to be compiled after installing `r-base` and TMB. `gh issue view` printed no body in this environment; the issue text was read through the GitHub API instead. A temporary pre-fix check used `git checkout -- R/predict-parameters.R`, which restored `main` and required the mapping helper to be reapplied.

## Team Learning

A stored Julia dpar is not automatically the native drmTMB response-scale parameter. For lognormal `mu`, the payload median and the native `meanlog` differ by `exp()`. Tests that only call `predict()` miss this because `predict()` reconstructs `meanlog` from coefficients.

## Known Limitations

Fresh-row Julia `predict()` still refuses `offset()`, so `fitted_distribution(fit, newdata = d)` still errors on an offset formula even though the stored-row call now returns `meanlog`. Live DRM.jl payloads were not re-fit on this VM. Bivariate lognormal `fitted_distribution()` is outside the current accessor.

## Next Actions

Leave #2178 open for review. Offset `fitted()` / `residuals()` remain #2177. The `predict_parameters()` stored-versus-fresh scale table remains #2180.
