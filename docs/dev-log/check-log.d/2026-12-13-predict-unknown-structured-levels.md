# predict() unknown spatial and phylo grouping levels

Issue #1991, branch `cursor/1213w7-1991-predict-unknown-spatial`, base
`origin/main` at `8d950ba76517d6edf189fdf96404626fcf546e21`.

## Reproduction before the change

R 4.3.3, `pkgload::load_all()`, seed `112962`, the issue's Gaussian
`spatial(1 | site, coords = coords)` fit with `drm_control(se = FALSE)`.

`factor("sNEW", levels = levels(ds$site))` is `NA`. `predict(fit, newdata = nd, dpar = "mu")` returned `-0.008100936` with no message. The same `newdata` on `y ~ site + x` errored with "missing value for required predictor `site`". Character `site = "sNEW"` also returned `-0.008100936` for the spatial fit, and errored with "unknown factor level" and unknown level `"sNEW"` for the ordinary factor fit. A known site and a `newdata` frame that omitted `site` returned the same population-level value.

## Change

`predict.drmTMB()` calls `drm_validate_structured_grouping_newdata()` before the fixed-effect basis when `newdata` is supplied. The check covers `spatial()` and `phylo()` terms stored in `phylo_mu` or `phylo_mu2` whose endpoint includes the requested `dpar`. Mesh spatial fields are not included. A missing grouping value and a level outside `group_levels` are errors. Omitting the column, or supplying a fitted level, still returns the population-level prediction. `engine = "julia"` is unchanged.

## Checks

`tests/testthat/test-predict-unknown-structured-levels.R`: 3 tests, 30 passed, 0 failed.

Related existing tests, exact descriptions:

- `test-julia-predict-newdata.R`: 15 passed, 0 failed, 1 skipped (DRModels.jl engine not available).
- `conditional predictions include phylogenetic mu effects`: 2 passed, 0 failed.
- `fixed-effect basis validates factor levels in newdata`: 5 passed, 0 failed.
- `bivariate Gaussian mu supports coordinate-based spatial correlation`: 41 passed, 0 failed.
- `bivariate Gaussian mu supports correlated phylogenetic random intercepts`: 17 passed, 0 failed.

No full `devtools::check()` and no pkgdown rebuild in this slice.
