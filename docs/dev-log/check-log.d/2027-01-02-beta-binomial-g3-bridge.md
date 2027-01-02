# 2027-01-02: `fe_beta_binomial` G3 bridge inference receipt (Refs #544)

- Goal: bank a live `engine = "julia"` vs `engine = "tmb"` G3 inference receipt (`confint` Wald, profile, bootstrap `R = 99`, plus `predict`/`fitted`/`residuals`) for `fe_beta_binomial` (capability row 25, `partial / partial`).
- Scope: evidence and tests only; no production R or C++ changes, no status promotion.
- Builds: `drmTMB cdf52b1c5` and `DRModels.jl 831dc4790` (`0.9.0`) on Totoro (`R 4.6.1`, Julia `1.10.12`, single core `taskset -c 9`, single-thread env vars, `TMB::openmp(1L, DLL = "drmTMB")`).
- Key numbers: `logLik` diff `1.364e-12`; Wald `4/4` shared max `|diff| = 1.211e-08` (`wr = 1.0000`); profile `4/4` `profile_ready = TRUE`, max `|diff| = 3.652e-10` across `mu:x`, `sigma:z`; bootstrap `R = 99` `overlap = TRUE` on `mu:x` and `sigma:z`; `predict`/`fitted`/`residuals` max `|diff| <= 6.441e-12`.
- Tests: `write-env-skip-census.R --check` passed (`2294` skip call sites, `+1` for this test file); `run-source-tree-tests.R --check` passed; `test-julia-beta-binomial-g3-bridge.R` offline `3/0/0/0/1` and live Julia `1.10.12` `28/0/0/0/0` (`3` offline + `25` live assertions).
