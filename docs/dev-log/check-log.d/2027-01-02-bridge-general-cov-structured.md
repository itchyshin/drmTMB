# Check-log shard: `general_covariance_structured` Wave-1 bridge promotion (2027-01-02)

- Scope: Promote `general_covariance_structured` `r_bridge_status` from `"experimental"` to `"partial"` in `R/julia-bridge.R`, update `claim_boundary` and `next_action`, regenerate `docs/dev-log/dashboard/julia-capabilities.tsv`, `inst/extdata/julia-capabilities.tsv`, and `inst/extdata/env-skip-census.tsv`, and add `tests/testthat/test-julia-general-cov-bridge.R`. Documentation, capability registry, and test coverage only; zero runtime behaviour changes.
- References: `Refs #544`.
- Checks run on Totoro (`R 4.6.1`, `drmTMB` `b1fdebcab`, `DRModels.jl` `87cd914ce` / Julia `1.10.12`):
  1. TDD RED (`origin/main` `b1fdebcab`): `test-julia-general-cov-bridge.R` (`PASS=6 FAIL=5 ERR=0 SKIP=1`).
  2. Static guards: `tools/write-julia-capability-comparison.R` (`37` rows), `tools/write-env-skip-census.R --check` (`2293` skip sites), and `tools/run-source-tree-tests.R --check` (`53` files) all exited `0`.
  3. Offline 6-file suite (`OPENBLAS_NUM_THREADS=1`, `3.1 s`): `410` passed, `0` failed, `0` errors, `13` warnings, `6` expected skips (`DRM_JL_PATH` / `DRMODELS_JL_PATH` unset or empty test).
  4. Live suite (`NOT_CRAN=true DRMTMB_JULIA_TESTS=true`, `JULIA_NUM_THREADS=4`, `OPENBLAS_NUM_THREADS=1`, `145.9 s`): `test-julia-general-cov-bridge.R` passed (`PASS=53 FAIL=0 WARN=0 SKIP=0`), covering unopted `Rscript` launch plus Gaussian, Poisson, NB2, and Gamma `relmat(1 | id, K = K)` coefficient, `logLik`, SE (`<= 1e-3`), `sdpars`, and population-level `fitted()` / `residuals()` / `predict()` checks.
