# After Task: Missing bootstrap endpoints below the retained-refit floor

Reader: an R package contributor checking that a withheld bootstrap interval does not still show a percentile.

## Goal

A bootstrap row is `bootstrap_unavailable` when the retained refit count is below `max(10, attempted %/% 2)`. Native `confint()` then returns missing endpoints. The Julia fixed-effect bridge was setting that status and still returning DRM.jl's finite percentile. This note records the correction.

## What changed

In `drmTMB_drm_bridge_fixef_inference`, a row below the floor is merged to `lower = NaN, upper = NaN` before `_bridge_inference_flatten`. `NaN` is the Float64 stand-in. `drm_julia_fixef_inference_confint_row()` then publishes `NA_real_` for both endpoints and leaves `profile.boundary` missing, which is the native bootstrap shape. A row whose status is already `"bootstrap"` keeps its percentile.

`tests/testthat/test-fix-1458-bootstrap-floor.R` restores `TMB::openmp()` and the random stream with `withr::local_seed()` and `withr::defer()` when the sourcing frame exits. The floor assertion now includes `÷ 2`, so a divisor of 3 fails. The new row-builder test returns `NA_real_` for a finite 9-of-10 result and for a `NaN` result, and it keeps 0.11 and 0.59 when the status is `"bootstrap"`.

The three live Julia binomial bootstrap tests that still required finite endpoints at `R = 2` or `R = 3` now require `NA_real_`. Those files were not executed here.

## Checks

See `docs/dev-log/check-log.d/2026-12-12-bootstrap-unavailable-na-endpoints.md`. The floor file went from 35 passing expectations to a deliberate 6-failure run, then to 50 passing and 0 failing. The capability ledger check, the C14/C17 receipt check, and `tools/check-capability-runtime.R` passed. C17 was not recertified.

## What did not change

No public function was added or renamed. The retained-refit floor expression is still `max(10, attempted %/% 2)` in R and `max(10, attempted ÷ 2)` in the Julia snippet. Phase 18 simulation bootstrap was left on its own status vocabulary. The pull request description was not edited.

## Known limitation

Live Julia was not run, so the generated snippet was checked as source text and through the R row builder. A machine with DRM.jl should refit one fixed-effect bootstrap with `R = 10` and 9 successes and confirm the returned lower and upper are `NA_real_`.
