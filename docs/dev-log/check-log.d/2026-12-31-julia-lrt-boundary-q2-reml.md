# 2026-12-31: `lrt_boundary()` on `engine = "julia"` fits, q = 2 and a REML pair

- **Goal:** ledger row `accessor_chibar_boundary`, next action: measure q = 2 and a REML pair on the bridge axis, both native-only before. The new test is a separate file so it does not collide with open PRs #2202 (mixed boundary chi-square components) and the open DRModels.jl PRs #1934 and #2098 (argument formats, display).
- **Base:** drmTMB `fe68249fe0a6`, DRModels.jl `096fce702`. Totoro, one R process, `JULIA_NUM_THREADS=1`, Julia 1.12.6, R 4.6.1, drmTMB 0.9.0.
- **Cells** (each fits the pair on `engine = "tmb"` and `engine = "julia"` and runs DRModels.jl's own `lrt_boundary()` on the same data):
  - `q2_crossed_ml`: `y ~ x + (1 | g) + (1 | h)` against `y ~ x`, `q = 2`, ML, 600 rows, 30 and 25 levels, seed 31415. Statistic 94.4177534911 (Julia), 94.4177534910 (TMB), 94.4177534911 (DRModels.jl). p 9.136779073e-22 on all three. Julia against TMB difference in the statistic 8.7e-11; against DRModels.jl 0.
  - `q1_reml`: `y ~ x + (1 | g)` against `y ~ x`, both `REML = TRUE`, 30 groups of 12, seed 20261231. Statistic 115.8202682325 (Julia), 115.8202682326 (TMB), 115.8202682325 (DRModels.jl). p 2.60192066423e-27. Differences 1.9e-11 and 0. The REML statistic differs from the ML one by more than 1e-3, and an ML fit against a REML fit is refused through the bridge as natively.
- **Result:** `test-julia-lrt-boundary-q2-reml.R`, 2 test blocks, 52 expectations, 0 failures. Coefficients agree to 1e-5 and log-likelihoods to 1e-6 between engines in each cell.
- **Run cost:** about 3 minutes per run, one core. Two earlier runs failed on test-code mistakes (formula built from a string; a doubled semicolon in the Julia call); no package code was involved.
- **Ledger row not promoted:** one fixture and one seed per cell, no REML q = 2 cell, and the row's own wording asks for these cells before `covered`. Promotion changes a parity scoreboard cell, so it is left for the maintainer (see the summary).
- **Not run:** REML with q = 2, non-Gaussian families, other seeds, intervals or coverage, full suite.
