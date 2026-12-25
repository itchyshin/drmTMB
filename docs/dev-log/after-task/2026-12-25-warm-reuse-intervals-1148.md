# After Task: Reuse the Julia seed fit on fixed-effect intervals

Reader: an R package contributor checking how `engine = "julia"`
`confint()` obtains the seed fit for each fixed-effect profile or
bootstrap coefficient.

## Goal

Issue #1148 records that each Julia fixed-effect profile or bootstrap call
rebuilds the model and calls `_bridge_fit`, even though a seed fit already
exists. Native TMB profiles already keep `fit$obj`. This slice keeps the
Julia `DrmFit` from the first interval of a payload and reuses it for later
coefficients, keeping the published interval endpoints.

## Implemented

`drmTMB_drm_bridge_fixef_inference` now hashes the raw payload
`(formula, family, data, tree, K, A, coords, options)`. A cache miss still
runs the original marshalling helpers and `_bridge_fit`, then stores the
fitted object, marshalled data, tree, and options. A cache hit requires both
the hash and payload equality, then calls the same `profile_result` or
`bootstrap_result` keywords as before. Two payloads are retained. An
unsupported payload component disables the cache and refits.

Native `engine = "tmb"` profile intervals still reuse `fit$obj`. Native
bootstrap intervals still refit each resampled data set, because those
replicates are not the original model.

The first Julia interval for a payload still cold-refits. `drm_bridge`
returns the flattened fit and does not hand the `DrmFit` back to R.

## Mathematical contract

No likelihood, link, or interval formula changed. Profile and bootstrap
still use DRM.jl `profile_result` and `bootstrap_result` with the same
`parm`, level, threads, seed, and bootstrap keywords. The live Gaussian
fixture returned identical profile and bootstrap endpoints after dropping
`julia.elapsed`.

## Files changed

- `R/julia-bridge.R`
- `tests/testthat/test-warm-reuse-intervals-1148.R`
- `docs/dev-log/check-log.d/2026-12-25-warm-reuse-intervals-1148.md`
- `docs/dev-log/after-task/2026-12-25-warm-reuse-intervals-1148.md`

## Checks run

See `docs/dev-log/check-log.d/2026-12-25-warm-reuse-intervals-1148.md`.
The new file reported 27 passed, 0 failed, 0 skipped, and 0 warnings, with
the live Julia reuse test running. `test-julia-inference.R` reported 175
passed. `test-profile-targets.R` reported 1011 passed after `ggplot2` was
installed. All runs used `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`,
and `TMB::openmp(1)`.

## Tests of the tests

The live reuse test clears the Julia cache, profiles one coefficient cold,
then profiles the same coefficient after a different coefficient has stored
the fit. It requires identical endpoints, 1 miss, and 1 hit. The same
comparison is repeated for bootstrap with `R = 20` and `seed = 1`. Native
profile tests count `TMB::MakeADFun` calls and require zero new TMB objects.
A fit stored with `keep_tmb_object = FALSE` still aborts and names
`keep_tmb_object = TRUE`.

## Consistency audit

Formula grammar, families, and public function names stay as they were.
Status inventory files were left as they stand. `NEWS.md` was left
unchanged. Exact searches:

```sh
rg "meta_gaussian|tau ~|rho ~|meta_known_V\\([^V]" README.md docs/dev-log/internal-roadmap.md NEWS.md docs/dev-log/known-limitations.md docs/design/01-formula-grammar.md vignettes/formula-grammar.Rmd _pkgdown.yml
rg "cold-refit|drmTMB_drm_bridge_fixef_inference|_bridge_fit" R/julia-bridge.R
```

The first search hit only existing deprecation and roadmap notes. The
second search found the reused helper and the original `_bridge_fit` call
on the miss path.

## GitHub issue maintenance

Issue #1148 stays open. This draft pull request records the R-side session
cache. No issue comment was posted. Owner comments on 11 Oct 2026 deferred
a multi-target `confint()` until the DRM.jl profile fix. This slice keeps
the existing one-target `confint()` path.

## What did not go smoothly

`graft` was not installed in this environment, so the reuse path was
located from `R/julia-bridge.R` and issue #1148. Loading two drmTMB
checkouts in one R session failed with `Multiple TMB models loaded`, so
before and after timings ran in separate sessions. Small n = 80 wall times
were noisy; cache hit counts and the live cold-versus-warm profile times
were the stable evidence.

## Team learning

A Julia setup command is scanned by `test-julia-module-compat.R`. Helper
code must call the backend through `drmTMB_backend`, and a multi-line
setup block must be one Julia expression (`begin` / `end`).

## Known limitations

The original `drmTMB(..., engine = "julia")` fit is still discarded at the
bridge, so the first interval of a payload still pays a seed refit.
Bootstrap replicate refits remain cold by design. The 10,970-tip timing
from the issue was not repeated. `test-profile-targets-julia.R` still
fails one live inventory assertion on both this branch and `origin/main`.

## Next actions

Keep the draft pull request unmerged until the owner decides whether the
session cache is enough, or whether DRM.jl should return a fit handle or a
multi-target profile entry point. Re-measure a large phylogenetic tree
after that decision.
