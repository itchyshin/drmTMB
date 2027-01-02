# 2026-12-31: `sdpars` and `corpars` for a Gaussian `(1 + x | g)` through `engine = "julia"`

- **Goal:** ledger row `gaussian_random_slope_mu`, next action (a): translate the `recov_g:L11/L22/L21` block into `sdpars$mu` and `corpars$mu` with the native labels. Refs #544. Open PR #2318 only notes that `sdpars` stays empty here; it does not change `drm_julia_structured_parameters()` for this block.
- **Base:** drmTMB `fe68249fe0a6`, DRModels.jl `096fce702`.
- **Where:** Totoro, one R process, `JULIA_NUM_THREADS=1`, `OPENBLAS_NUM_THREADS=1`, private library built from the base commit (R 4.6.1, drmTMB 0.9.0), Julia 1.12.6.
- **Fixture:** `bf(y ~ x + (1 + x | g), sigma ~ 1)`, 15 groups of 10 rows, seed 20261231, true intercept SD 0.5, slope SD 0.4, correlation 0.3. One draw; point agreement only, no coverage claim.
- **Result:** intercept SD 0.504307612009 (Julia) against 0.504307612008 (TMB); slope SD 0.384356285265 against 0.384356285226; correlation -0.0244393773564 against -0.024439377386. Largest SD difference 3.9e-11, correlation difference 3.0e-11, logLik -147.395889337 on both engines. Labels match: `(1 + x | g):(Intercept)`, `(1 + x | g):x`, `cor((Intercept),x | g)`.
- **Before the change:** `sdpars$mu` and `sdpars$sigma` were `numeric(0)` and `corpars` was `list()` on the same fit.
- **Fault found while testing:** the first version read `recov` after the phylogenetic block had renamed it (prefix stripped), so the translation silently returned nothing. The unit test passed that function a prefixed vector and missed it; the live test caught it. The call now re-reads the prefixed coefficients.
- **Tests:** new `tests/testthat/test-julia-gaussian-slope-sdpars.R`, 3 blocks, 22 expectations, 0 failures (the live block needs Julia and skips without it). Regression run on the same commit: `julia-bridge`, `julia-b20-gaussian`, `julia-b32-gaussian`, `julia-conditional-components`, `julia-marker-slope`: 86 test blocks, 550 expectations, 0 failures, 0 skips.
- **Side effect:** with `sdpars` filled, `convergence_status()` applies its random-effect SD boundary rule to these fits, as on the default engine.
- **Not run:** full suite, `R CMD check`, REML (still refused by the engine for random slopes), Windows, macOS.
