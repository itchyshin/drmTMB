# Same-target REML receipt: structured mean terms, Gaussian

Reader: someone deciding whether `engine = "julia"` can be trusted to fit these models by REML in place of
`engine = "tmb"`. Yes, for the estimates and the restricted log-likelihood: both engines reach the same optimum.

## Builds

- drmTMB: branch `claude/julia-reml-structured`, commit `4896e2e06`.
- DRModels.jl: draft pull request 2171, commit `785376a98` merged with main `a8ff05575`. Earlier versions refuse most of
  these models.
- Totoro, 30 December 2026. R cannot start Julia inside its own process there, so each call was written to a file, run by a
  separate Julia process and read back. Everything else in the R code ran as usual.

## Fixture

`reml_structured_fixture()` and `reml_structured_forms()` in `tests/testthat/test-julia-reml-structured.R`: 16 levels, 80 rows,
a coalescent tree of height 3.72. `K` and `A` are its tip correlation matrix, so `relmat`, `animal` and `phylo` fit the same model.

## Results

"Coefficients" is the largest absolute difference over all fixed effects. "SDs" is the largest relative difference.

| Mean terms | logLik, tmb | logLik, julia | Coefficients | SDs |
|:--|--:|--:|--:|--:|
| `relmat(1 \| id)` | -85.73210940 | -85.73210940 | 8.0e-12 | 1.2e-10 |
| `relmat(1 \| id) + (1 \| h)` | -83.97247280 | -83.97247280 | 5.9e-08 | 3.8e-07 |
| `animal(1 \| id)` | -85.73210940 | -85.73210940 | 8.0e-12 | 1.2e-10 |
| `spatial(1 \| id)` | -88.62722310 | -88.62722310 | 3.6e-09 | 1.0e-10 |
| `spatial(1 \| id) + (1 \| h)` | -87.62057841 | -87.62057841 | 4.4e-08 | 2.7e-07 |
| `phylo(1 \| id)`, `sigma ~ x` | -84.92053483 | -84.92053483 | 2.5e-08 | 1.1e-07 |
| `phylo(1 \| id) + (1 \| h)` | -83.97247280 | -83.97247280 | 5.9e-08 | 3.8e-07 |
| `(1 + x \| id)` | -87.16576060 | -87.16576060 | 8.1e-08 | not returned |
| `(1 \| id) + (1 \| h)` | -88.12904723 | -88.12904723 | 3.3e-08 | 2.2e-07 |

## What this does not show

- SDs of `(1 + x | id)`: the Julia route leaves `sdpars` empty for this block, under ML too.
- Standard errors of these models were not compared across engines here.
- Coverage of intervals. One data set per model.
- The hand-over of data inside one process.
