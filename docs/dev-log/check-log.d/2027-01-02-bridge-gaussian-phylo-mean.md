# Check-log shard: Wave-1 `r_bridge_status` promotion for `gaussian_phylo_mean` (2027-01-02)

- Scope: Promote `gaussian_phylo_mean` (`bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1)`, `family = gaussian()`, `engine = "julia"`) from `r_bridge_status = "experimental"` to `"partial"` (`docs/design/192`), preserving `claim_status = "covered"` and `"NOT interval coverage"` while replacing the superseded Sept 2026 `3.491e-03` SE failure note with converged 64-tip `SE_PASS` and `fixef:mu:x` profile/bootstrap evidence.
- References: `Refs #544`.
- Checks run on Totoro (`R 4.6.1`, Julia `1.10.12`, `OPENBLAS_NUM_THREADS=1`, 1 core, `drmTMB` `eaf5c5f59` against `DRModels.jl` `1ca61cb6a`):
  1. Unopted non-interactive `Rscript --no-init-file` subprocess check: `UNOPTED_PHYLO_MEAN_OK`, `is_converged(fit) == TRUE`.
  2. Live seed-404 64-tip x 3 unit-height parity (`tests/testthat/test-julia-gaussian-phylo-mean-bridge.R`): zero Hessian warnings, `fixef` `max|d| = 2.485e-09`, `|d logLik| = 1.705e-13`, fixed-effect SE `max rel = 2.621e-07` (`SE_PASS`), phylo SD `0.40507` on both engines, `fitted()`/`residuals()` `max|d| = 2.590e-09`, `confint(parm = "fixef:mu:x", method = "profile")` `max rel = 2.143e-08`, and `R = 29` bootstrap CIs overlap.
  3. Static guards: `tools/write-julia-capability-comparison.R` byte-identical across both TSV copies (`37` rows), `tools/write-env-skip-census.R --check`, and `tools/run-source-tree-tests.R --check` all exit `0`.
