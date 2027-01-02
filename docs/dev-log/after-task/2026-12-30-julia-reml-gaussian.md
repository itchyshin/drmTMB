# After-task: more Gaussian REML models through `engine = "julia"`

## Task goal

Let R users fit by REML the Gaussian models that DRModels.jl now covers with its general REML engine (DRModels.jl#2065),
where `engine = "tmb"` fits the same model and can check it.

## Files created or changed

- `R/julia-bridge.R`: the REML checks; one SD label per term when a structured term sits beside ordinary ones; the
  phylogenetic SD scale; the check for factor predictors.
- Tests: `test-julia-reml-structured.R` is new; `test-julia-bridge.R`, `test-julia-biv-q2-reml.R`,
  `test-julia-reml-phylo-mean.R` and `test-julia-gaussian-factor-fe-fence.R` changed.
- `news/julia-reml-gaussian.md` and the receipt `docs/dev-log/evidence/julia-r-parity/reml/reml-structured-mean-receipt.md`.

## Checks run

See `docs/dev-log/check-log.d/2026-12-30-julia-reml-gaussian.md`.

## What did not go smoothly

The live comparison found three older faults, for ML as well as REML:

- R sent one SD label where DRModels.jl expects one per term, so `relmat(1 | id) + (1 | h)` failed.
- The SD of a Gaussian `phylo(1 | g)` was multiplied by the square root of the tree height twice, once in each package,
  since DRModels.jl#979. The old tests used a tree of height 1 or only checked the R payload, so none noticed.
- A factor used as the group of a structured term was taken for a factor predictor, and the model was refused.

The first live tests passed each call through a file, because R crashed on Totoro when it loaded Julia. Preloading Julia's own
`libunwind.so.8` fixes that. A second round then ran 196 live files with Julia inside R: 22 have failures, all of which also
occur on unchanged main. DRModels.jl versions before 0.8.0 do not rescale the phylogenetic SD themselves, so R now does it for those.

## Consistency audit

The phylogenetic SD was compared between engines for `sigma ~ 1`, `sigma ~ x`, `phylo` on `sigma`, `phylo` on both, and
Poisson. Only the first two were wrong.

## Expectations changed in older tests

- Mean-coefficient standard errors of REML `phylo(1 | g)` fits: DRModels.jl now includes the uncertainty of the variances, as
  TMB does. The test compares the two engines instead of the older formula.
- Two of the four two-response fits end with a correlation at +-1, and both engines say they have not converged. The test now
  asks that the engines agree.

## Known limitations and next actions

- `summary()` still labels these Julia standard errors "canonical GLS", which is out of date for new DRModels.jl versions.
- `sdpars` stays empty for `(1 + x | g)` from `engine = "julia"`.
- The capability rows and design 261 describe the DRModels.jl version drmTMB is pinned to. Regenerate them when the pin moves.
- No R check of coverage for these models.
