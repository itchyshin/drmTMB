# Check-log shard: Wave-1 bridge promotion for `gaussian_reml_random_intercept_mu` (2027-01-02)

- Scope: Promote `gaussian_reml_random_intercept_mu` (`bf(y ~ x + (1 | g), sigma ~ 1)`, `family = gaussian()`, `REML = TRUE`, `engine = "julia"`) from `r_bridge_status = "experimental"` and `claim_status = "experimental"` to `"partial"` / `"partial"` (`docs/design/192`), and update stale pre-`DRModels.jl#2171` random-slope REML wording.
- References: `Refs #1142`, `Refs #544`.
- Checks run on Totoro (`R 4.6.1`, Julia `1.10.12`, `OPENBLAS_NUM_THREADS=1`, 1 core, `drmTMB` `eaf5c5f59` against `DRModels.jl` `1ca61cb6a`):
  1. Unopted non-interactive `Rscript --no-init-file` subprocess check: `UNOPTED_REML_RI_OK`, `fit$estimator == "REML"`, `fit$effective_REML == TRUE`, `is_converged(fit) == TRUE`.
  2. Live Cell 2 REML parity (`n = 150`, 15 groups x 10, seed `11`, `tests/testthat/test-julia-gaussian-reml-ri-mu-bridge.R`): `fixef` `max|d| = 9.363e-11`, `|d logLik| = 7.816e-13`, ML-minus-REML gap `3.11147` (`> 3.0`), fixed-effect SE `max rel = 3.333e-07` (`SE_PASS`), group SD `0.631237` on both engines, `fitted()`/`residuals()`/`predict()` `max|d| = 2.681e-08`, and `R = 29` bootstrap CIs on `fixef:mu:x` overlap.
  3. Static guards: `tools/write-julia-capability-comparison.R` byte-identical across both TSV copies (`37` rows), `tools/write-env-skip-census.R --check`, and `tools/run-source-tree-tests.R --check` all exit `0`.
