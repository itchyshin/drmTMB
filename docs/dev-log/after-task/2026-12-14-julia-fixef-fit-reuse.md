# After Task: Reuse the Julia seed fit for later fixed-effect intervals

## Goal

A contributor maintaining the Julia engine, and an applied user calling `confint()` on `engine = "julia"`, should be able to profile or bootstrap a second fixed-effect coefficient without paying another seed fit. The interval method, the estimand, and the public `confint()` signature stay as they are. Results stay inside the existing test tolerance.

## Implemented

`drmTMB_drm_bridge_fixef_inference`, the Julia helper registered from `R/julia-bridge.R`, now keeps the `DrmFit` returned by `_bridge_fit`. The cache key is a content hash of the formula, family, data, tree, `K`, `A`, coordinates, and options. A later call with the same payload passes that fit to the existing `profile_result` or `bootstrap_result` call. The first call in a session still runs `_bridge_fit`, because `drm_bridge` returns a flattened fit and drops the `DrmFit`. Two payloads are retained. A component that cannot be hashed disables the cache for that call, so the helper refits instead of keying on object identity.

`confint()` still accepts one fixed-effect target for profile and bootstrap. DRModels.jl was not edited.

## Mathematical Contract

No likelihood, link, or interval definition changed. Profile intervals still come from `profile_result(fit; parm = dpar => coefname)`. Bootstrap intervals still come from `bootstrap_result` with the same `B`, level, RNG seed, tree, `K`, `A`, coordinates, `failures = :skip`, and `check_converged = true`. For a Gaussian fit the same `algorithm` and `g_tol` are forwarded. The cached object is the fit those functions already received on a cold call.

## Files Changed

- `R/julia-bridge.R` adds the session cache and uses it inside the fixed-effect inference helper.
- `tests/testthat/test-julia-fixef-fit-reuse.R` checks the helper source and, when Julia is available, that a warm interval matches a cold interval.
- `NEWS.md` records the reuse for readers of the 0.9.0 notes.
- This report and `docs/dev-log/check-log.d/2026-12-14-julia-fixef-fit-reuse.md` record the evidence.

## Checks Run

Live reuse test, R 4.3.3 and Julia 1.10.10, DRModels.jl `7efdff56e7d1c2b1209c4fc2d715e74b45f77f94`: `[ FAIL 0 | WARN 0 | SKIP 0 | PASS 12 ]`. On the n = 80 Gaussian example the test printed profile cold 0.010 s and warm 0.007 s, and bootstrap `R = 20` cold 0.011 s and warm 0.012 s. Repeated medians on that fit were profile 0.008 s cold versus 0.007 s warm, and bootstrap 0.010 s cold versus 0.009 s warm. At n = 2000 the profile medians were 0.049 s cold and 0.025 s warm. At n = 8000 they were 0.049 s cold and 0.044 s warm. The warm bootstrap loop recorded 1 miss and 5 hits.

Mocked neighbours, with the live Julia path unset: `test-julia-structured-inference.R` passed 59 expectations with 4 pre-existing unlabelled-matrix warnings; `test-julia-inference.R` passed 133 and skipped its 4 live tests. `git diff --check` passed.

## Tests Of The Tests

The live test failed before the helper was a single Julia expression: JuliaCall reported `ParseError("extra token after end of expression")` and the file ended `[ FAIL 1 | WARN 0 | SKIP 0 | PASS 4 ]`. After the helpers were wrapped in one `begin` block, the same file passed 12 expectations. The live expectations compare every interval column except `julia.elapsed`, using `expect_equal` with no extra tolerance, and they require exactly one miss and one hit. The source expectations still require the original `_bridge_fit`, `profile_result`, and `bootstrap_result` lines. `drm_skip_live_julia()` skips the live test when DRModels.jl or the Julia test opt-in is absent.

## Consistency Audit

```sh
rg -n "meta_gaussian|tau ~|rho ~|meta_known_V\\([^V]" README.md docs/dev-log/internal-roadmap.md NEWS.md docs/design/01-formula-grammar.md docs/dev-log/known-limitations.md
rg -n "#1148|cold-refit|cold refit" README.md docs/dev-log/internal-roadmap.md docs/dev-log/known-limitations.md docs/design/01-formula-grammar.md
```

Hits are existing `meta_known_V()` deprecation text and the roadmap ban on `meta_gaussian()` and `tau ~`. README status, the roadmap, known limitations, formula grammar, and `_pkgdown.yml` do not describe this seed-fit cost, so they were left as they are. The 2026-10-11 lane E after-task still says #1148 needs a multi-target DRModels.jl entry point. That note was true when it was written; this report supersedes it for the second and later coefficients only.

## GitHub Issue Maintenance

#1148 stays open. The draft pull request references it with `refs #1148` and does not close it. No issue comment was posted.

## What Did Not Go Smoothly

JuliaCall's `eval_string` parses one Julia expression. A setup command that defined several cache helpers was rejected as an extra token after the first `end`. Wrapping those helpers in `begin` / `end` made the command one expression.

On this container, loading Julia inside R segfaulted in the system `libunwind`. Preloading `/opt/julia-1.10.10/lib/julia/libunwind.so.8` let `julia_setup` finish. Direct `julia` did not need that preload.

The n = 80 seed fit, after JIT, is about one millisecond, so a single bootstrap interval can look slower on a warm call by noise of that size. The cache counters are the evidence that `_bridge_fit` ran once.

## Team Learning

When a Julia helper is registered through JuliaCall, keep each `julia_command` to one expression, and cover a second coefficient in a live test that checks both the numbers and the miss/hit counters. A source-text match does not show that the cache was used.

## Known Limitations

The original `drmTMB()` fit is not reused. `drm_bridge` flattens the result and drops the `DrmFit`, so the first interval still refits. Bootstrap still refits the model `R` times; only the seed fit is skipped. The cache holds two payloads. An unhashable component turns caching off for that call. Reusing one `DrmFit` across coefficients matched the cold intervals on the Gaussian example inside the default `expect_equal` tolerance. A future family whose profile mutates that fit would fail that comparison.

## Next Actions

If the first interval should also skip a refit, DRModels.jl needs to return or retain the `DrmFit` from `drm_bridge` (`src/bridge.jl`, `_bridge_fit` / `drm_bridge`). This task does not add that API. `confint()` remains a one-target call for profile and bootstrap.
