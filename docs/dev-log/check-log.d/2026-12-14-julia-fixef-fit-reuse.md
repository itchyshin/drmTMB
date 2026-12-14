# Julia fixed-effect intervals reuse the seed fit

## Claim

A later fixed-effect `confint(method = "profile")` or `confint(method = "bootstrap")` on `engine = "julia"` reuses the `DrmFit` built for that same payload. The first interval in the session still calls `_bridge_fit`. `profile_result` and `bootstrap_result` keep their existing keywords. Issue #1148.

## Source

- drmTMB branch `cursor/julia-warm-refit-1148`, based on `8d950ba76517d6edf189fdf96404626fcf546e21`.
- DRModels.jl was not edited. The local checkout used for live checks is `7efdff56e7d1c2b1209c4fc2d715e74b45f77f94`.
- R 4.3.3, Julia 1.10.10, JuliaCall 0.17.6. Embedding Julia in this container needed `LD_PRELOAD` of Julia's own `libunwind.so.8`. That is an environment workaround, not a package change.

## Checks

`NOT_CRAN=true DRMTMB_JULIA_TESTS=true DRMODELS_JL_PATH=/tmp/DRModels.jl Rscript -e 'testthat::test_file("tests/testthat/test-julia-fixef-fit-reuse.R")'`:

- `[ FAIL 0 | WARN 0 | SKIP 0 | PASS 12 ]`
- The source test contributes 4 expectations. The live test contributes 8: cold and warm profile rows match, cold and warm bootstrap rows match (`julia.elapsed` dropped, default `expect_equal` tolerance), and each pair records 1 cache miss and 1 cache hit.
- Printed timing on the n = 80 Gaussian example (`bf(y ~ x + z, sigma ~ 1)`, seed 1148), after one warmup of each method: profile cold 0.010 s, warm 0.007 s; bootstrap `R = 20`, `seed = 1` cold 0.011 s, warm 0.012 s.

Repeated wall-clock on that same fitted object, after the warmup:

| Call | Cold (includes `_bridge_fit`) | Warm (cache hit) |
| --- | --- | --- |
| profile, 8 reps | median 0.008 s (0.007–0.009) | median 0.007 s (0.006–0.013) |
| bootstrap `R = 20`, 5 reps | median 0.010 s (0.010–0.011) | median 0.009 s (0.008–0.009) |

The warm bootstrap loop ended at 1 miss and 5 hits. The profile row for `fixef:mu:x` was lower 0.38046 and upper 0.5448584 on both the cold and warm calls.

The same profile comparison at larger n, 3 reps after one warmup:

- n = 2000: cold median 0.049 s (0.232, 0.027, 0.049), warm median 0.025 s (0.035, 0.022, 0.025).
- n = 8000: cold median 0.049 s (0.058, 0.047, 0.049), warm median 0.044 s (0.044, 0.045, 0.042).

On this Gaussian example the seed fit is a few milliseconds once Julia has compiled the likelihood, so the absolute saving is small. The hit counter shows the second coefficient does not call `_bridge_fit`.

With `DRMODELS_JL_PATH` unset, so the four live Julia tests skip:

- `test-julia-structured-inference.R`: `[ FAIL 0 | WARN 4 | SKIP 0 | PASS 59 ]`. The four warnings are the existing unlabelled `relmat()` / `animal()` matrix notices.
- `test-julia-inference.R`: `[ FAIL 0 | WARN 0 | SKIP 4 | PASS 133 ]`.

`git diff --check` passed.

## Inventory search

```sh
rg -n "meta_gaussian|tau ~|rho ~|meta_known_V\\([^V]" README.md docs/dev-log/internal-roadmap.md NEWS.md docs/design/01-formula-grammar.md docs/dev-log/known-limitations.md
rg -n "#1148|cold-refit|cold refit" README.md docs/dev-log/internal-roadmap.md docs/dev-log/known-limitations.md docs/design/01-formula-grammar.md
```

The first search hits only existing `meta_known_V()` deprecation wording and the roadmap line that forbids `meta_gaussian()` and `tau ~`. The second search has no hits. Formula grammar, the likelihood design note, known limitations, the roadmap, and `_pkgdown.yml` do not need an edit: the interval method and the public `confint()` signature are the same.
