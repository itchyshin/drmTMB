# Julia fixed-effect interval seed-fit reuse (#1148)

## Claim

`engine = "julia"` fixed-effect `confint(method = "profile")` and
`confint(method = "bootstrap")` still call `drmTMB_drm_bridge_fixef_inference`.
The first interval for a payload still rebuilds the model with
`_bridge_data` / `_bridge_formula` / `_bridge_family` / `_bridge_fit`, because
`drm_bridge` returns only the flattened fit. That `DrmFit` is kept in the Julia
session. A later profile or bootstrap of another coefficient on the same
payload reuses it. Interval endpoints match a cold refit. Native TMB profiles
already reuse `fit$obj`. Native bootstrap still refits each resampled data set.

## Checks

Environment: R 4.3.3, TMB 1.9.27, testthat 3.3.2, JuliaCall 0.17.6, Julia
1.10.10, DRModels.jl `/tmp/DRModels.jl` at
`ba1fceb85c63753fd07a227eb4abbe932eb55b90`. `OPENBLAS_NUM_THREADS=1`,
`OMP_NUM_THREADS=1`, `TMB::openmp(1)` after `pkgload::load_all()`. Live Julia
used `DRMTMB_JULIA_TESTS=true`.

```sh
OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 NOT_CRAN=true \
  DRMTMB_JULIA_TESTS=true DRMODELS_JL_PATH=/tmp/DRModels.jl \
  DRM_JL_PATH=/tmp/DRModels.jl JULIA_HOME=/opt/julia/bin \
  Rscript -e 'pkgload::load_all("."); TMB::openmp(1); ...'
```

| File | Passed | Failed | Skipped | Warnings |
| --- | ---: | ---: | ---: | ---: |
| `tests/testthat/test-warm-reuse-intervals-1148.R` | 27 | 0 | 0 | 0 |
| `tests/testthat/test-julia-module-compat.R` | 84 | 0 | 0 | 0 |
| `tests/testthat/test-julia-inference.R` | 175 | 0 | 0 | 0 |
| `tests/testthat/test-julia-structured-inference.R` | 59 | 0 | 0 | 4 |
| `tests/testthat/test-profile-targets.R` | 1011 | 0 | 1 | 2 |
| `tests/testthat/test-profile-targets-julia.R` | 91 | 1 | 0 | 0 |
| `tests/testthat/test-bootstrap-shards.R` | 49 | 0 | 0 | 0 |
| `tests/testthat/test-fix-1458-bootstrap-floor.R` | 53 | 0 | 0 | 0 |
| `tests/testthat/test-julia-biv-confint.R` | 35 | 0 | 0 | 0 |
| `tests/testthat/test-julia-bootstrap-tree.R` | 17 | 0 | 0 | 0 |

The four structured-inference warnings are the existing unlabelled `relmat()` /
`animal()` matrix notices. `test-profile-targets.R` skipped the `ordinal`
comparator. Its first run errored because `ggplot2` was missing; after
installing `ggplot2` the file passed. `test-profile-targets-julia.R` failed the
live location-scale-scale closure assertion (`setdiff(seen$reported, listed)`
returned `"mu"` and `"sd_phylo"`). The same file on `origin/main`
(`99bb72f65`) failed the same assertion with the same names, so that failure is
outside this change.

Live reuse timing from `test-warm-reuse-intervals-1148.R` on n = 80 Gaussian
`y ~ x + z`: profile cold 0.051 s, warm 0.012 s; bootstrap R = 20 cold 0.023 s,
warm 0.024 s. Profile endpoints for `fixef:mu:x` were `[0.38046, 0.5448584]`
on both the cold and warm paths. Cache counters after a two-coefficient pair
were 1 miss and 1 hit.

`origin/main` timing on the same n = 80 fixture, after warmup: native two
profiles 1.034 s, native bootstrap 2.152 s, Julia two-coefficient profile pair
0.021 s, Julia bootstrap pair 0.030 s. The branch pair timings were 0.027 s
and 0.072 s with 1 miss and 6 hits. Those wall times are noisy at this sample
size; the cache counters and the cold-versus-warm profile times are the
reuse evidence.

## Boundary

The first Julia interval still cold-refits. A multi-target DRM.jl entry point
and reuse of the original `drm_bridge` fit remain open. The 10,970-tip tree
was not remeasured. `NEWS.md` was left unchanged for this slice.
