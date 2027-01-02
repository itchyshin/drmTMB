# Check-log shard: Wave-1 bridge promotion and citation refresh for `gaussian_random_slope_mu` (2027-01-02)

- Scope: Promote `gaussian_random_slope_mu` (`bf(y ~ x + (1 + x | g), sigma ~ 1)`, `family = gaussian()`, `engine = "julia"`) from `r_bridge_status = "experimental"` to `"partial"` on the Wave-1 bar (`docs/design/192`), refresh `DRModels.jl#2171` (general AI-REML) and `DRModels.jl#2189` (`corpairs(format = :table)`) citations, and keep `claim_status = "partial"` until `recov_` to `sdpars`/`corpars` translation (`#2328`) and Wald RE SD/cor rows land.
- References: `Refs #544`.
- Checks run on Totoro (`R 4.6.1`, Julia `1.10.12`, `OPENBLAS_NUM_THREADS=1`, 1 core, `drmTMB` `eaf5c5f59` against `DRModels.jl` `1ca61cb6a`):
  1. Unopted non-interactive `Rscript --no-init-file` subprocess check: `UNOPTED_RS_OK`, `is_converged(fit) == TRUE`.
  2. Live `dat_rs` fixture parity (`n = 150`, 15 groups x 10, seed `20260904`, `tests/testthat/test-julia-gaussian-rs-mu-bridge.R`): `fixef` `max|d| = 3.792e-10`, `|d logLik| = 7.105e-13`, fixed-effect SE `max rel = 3.328e-07` (`SE_PASS`), `fitted()`/`residuals()`/`predict()` `max|d| = 3.067e-10`, `confint(parm = "fixef:mu:x", method = "profile")` `max rel = 1.118e-08`, and `R = 29` bootstrap CIs overlap.
  3. Static guards: `tools/write-julia-capability-comparison.R` byte-identical across both TSV copies (`37` rows), `tools/write-env-skip-census.R --check`, and `tools/run-source-tree-tests.R --check` all exit `0`.
