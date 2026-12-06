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
- `gen-data-locscale.R` writes `locscale.nwk` and `data-locscale-phylo.csv` (64
  species x 4 observations; one tree, correlated
  phylogenetic effects on the mean and on log sigma). The case compares
  `drm(bf(y ~ x + phylo(1|species), sigma ~ phylo(1|species)); phylo_coupled = true)`
  with `drmTMB(bf(y ~ x + phylo(1 | species, tree), sigma ~ 1 + phylo(1 | species, tree)))`
  (logLik, coefficients, both phylogenetic SDs, their correlation, df). DRModels.jl's
  default SEPARATE block (independent mu and sigma phylogenetic effects) has no
  drmTMB counterpart, so it is not compared.
- Bands: dof exact; logLik 1e-4 (1e-6 for the Gaussian phylo case); coefficients
  SDs and the correlation 1e-4; correlation matrices 1e-8.
