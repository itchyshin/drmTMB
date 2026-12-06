# drmTMB <-> DRModels.jl parity fixtures, extension set

Inputs and Julia reference values for `tests/testthat/test-drmjl-parity-ext.R`
(same approach as `fixtures/drmjl-parity/`: the test refits the stored tables
with drmTMB and compares to the stored Julia numbers; Julia is not needed to
run it).

- `gen-data-ext.R` writes `plant.nwk`, `pollinator.nwk` (two ultrametric trees,
  8 and 6 tips) and `data-phylo-interaction.csv` (complete 8 x 6 grid, Gaussian
  response with a Kronecker interaction effect).
- `gen-reference-ext.jl` writes `reference-ext.csv` and `PROVENANCE`
  (DRModels.jl `ffe6b6f33d7076e07797a1c5d5d850d9572fd11d`, Julia 1.12.6).
- Cases: `dof(fit)` on three fits of the `drmjl-parity` tables, and
  `fit_phylo_interaction` against
  `phylo_interaction(1 | plant:pollinator, tree1, tree2)`, plus
  `phylo_correlation(tree)` against `ape::vcv(tree, corr = TRUE)`.
- Bands: dof exact; logLik 1e-4 (1e-6 for the Gaussian phylo case); coefficients
  and SDs 1e-4; correlation matrices 1e-8.
