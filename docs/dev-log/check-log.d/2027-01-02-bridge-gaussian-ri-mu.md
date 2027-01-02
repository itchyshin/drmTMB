# Check-log shard: Wave-1 bridge promotion for `gaussian_random_intercept_mu` (2027-01-02)

- Scope: Promote `gaussian_random_intercept_mu` (`bf(y ~ x + (1 | g), sigma ~ 1)`, `family = gaussian()`, `engine = "julia"`) from `r_bridge_status = "experimental"` to `"partial"` on the Wave-1 bar (`docs/design/192`), keeping `claim_status = "partial"` until `sd:mu:(1 | g)` Wald `confint()` rows and the `julia-interval-cellmap.tsv` join land.
- References: `Refs #544`.
- Checks run on Totoro (`R 4.6.1`, Julia `1.10.12`, `OPENBLAS_NUM_THREADS=1`, 1 core, `drmTMB` `eaf5c5f59` against `DRModels.jl` `1ca61cb6a`):
  1. Unopted non-interactive `Rscript --no-init-file` subprocess check (`DRMTMB_JULIA_TESTS`, `NOT_CRAN`, `_R_CHECK_PACKAGE_NAME_`, and `TESTTHAT_IS_CHECKING` unset): `UNOPTED_RI_OK`, `is_converged(fit) == TRUE`.
  2. Live `dat_ri` fixture parity (`n = 150`, 15 groups x 10, seed `20260904`, `tests/testthat/test-julia-gaussian-ri-mu-bridge.R`): `fixef` `max|d| = 1.321e-11`, `|d logLik| = 8.242e-13`, fixed-effect SE `max rel = 3.333e-07` (`SE_PASS`), group SD `0.600437` on both engines, `fitted()`/`residuals()`/`predict()` `max|d| = 3.075e-11`, `confint(parm = "fixef:mu:x", method = "profile")` `max rel = 1.733e-11`, and `R = 29` bootstrap CIs overlap.
  3. Static guards: `tools/write-julia-capability-comparison.R` byte-identical across both TSV copies (`37` rows), `tools/write-env-skip-census.R --check`, and `tools/run-source-tree-tests.R --check` all exit `0`.
