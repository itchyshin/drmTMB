* `engine = "julia"` now accepts `REML = TRUE` for more Gaussian models: one `relmat(1 | g)`, `animal(1 | g)` or `spatial(1 | g)` term on the mean, `phylo(1 | g)` on the mean with a `sigma` predictor or an ordinary term such as `(1 | h)` beside it, and `animal(1 | p | g)` on both means of a two-response model. Ordinary random slopes and several ordinary terms, which used to stop with a Julia error, fit by REML too. These need a DRModels.jl version with the general REML engine (DRModels.jl#2065). A random effect on `sigma` is still refused (refs #1142).
* The SD of a Gaussian `phylo(1 | g)` mean term from `engine = "julia"` is now
  the same as from `engine = "tmb"` when the height of the tree is not 1. It was
  too large by the square root of the height, for ML and REML, with recent
  versions of DRModels.jl. Estimates of the other parameters and the
  log-likelihood were right.
* With `engine = "julia"`, a structured mean term beside ordinary terms, such as
  `relmat(1 | id) + (1 | h)`, now reports one correctly named SD per term, for ML
  and REML. A factor or character grouping variable in that structured term is no
  longer mistaken for a factor predictor and refused.
