# 2026-12-31 cumulative_logit predict evidence (ledger row fe_cumulative_logit)

Goal: check whether `predict(fit, dpar = "mu", type = "response"/"link")` on an `engine = "julia"` cumulative_logit fit still aborts, as the ledger row said, and correct the row if not. Refs #544.

Environment: Totoro, 1 core per run, R 4.6.1, Julia 1.12.6, drmTMB 0.9.0 sources at main `58d51ecda9` (compiled in place, `load_all(compile = FALSE)`), DRModels.jl main `5c09e96f7`.

Results:

- Existing `tests/testthat/test-julia-cumlogit-predict.R` on main (before this change): 4 blocks, 15 expectations, 0 failures, including the live round trip. The first attempt errored only because DRModels.jl dependencies were not yet instantiated on the remote host.
- Measured on the row's draw (n = 900, seed 20260509, `bf(score ~ x)`), julia versus tmb: stored data max |d| 1.061e-13 (response and link identical, identity link), `newdata` max |d| 4.596e-14, explicit `dpar = "mu"` 1.061e-13, `fitted()` 2.176e-13, coefficient 2.298e-14, logLik -903.275348751 on both.
- This change adds explicit `dpar = "mu"` and `fitted()` agreement to the live block, and a block that pins the corrected ledger wording.

Claim boundary: no row promotion. No `fe_cumulative_logit` profile or bootstrap receipt exists in DRModels.jl `parity-intervals.tsv`, so G3 and G4 are not met. `type = "quantile"` (#1198) and random-effect routes are not part of this change.
