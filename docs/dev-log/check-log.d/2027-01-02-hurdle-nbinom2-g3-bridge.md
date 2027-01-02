# 2027-01-02: `hurdle_nbinom2` G3 bridge inference receipt (Refs #544)

- Goal: bank a live `engine = "julia"` vs `engine = "tmb"` G3 inference receipt (`confint` Wald, profile, bootstrap `R = 99`, plus `predict`/`fitted`/`residuals`/`quantile`) for `hurdle_nbinom2` (capability row 21, `partial / partial`).
- Scope: evidence and tests only; no production R or C++ changes, no status promotion, no change to the `nbinom2() + hu` alias fence.
- Builds: `drmTMB cdf52b1c5` and `DRModels.jl 831dc4790` (`0.9.0`) on Totoro (`R 4.6.1`, Julia `1.10.12`, single core `taskset -c 8`, single-thread env vars, `TMB::openmp(1L, DLL = "drmTMB")`).
- Key numbers: `logLik` diff `2.592e-11`; Wald `8/8` shared max `|diff| = 3.247e-07` (`wr = 1.0000`); profile `8/8` `profile_ready = TRUE`, max `|diff| = 1.825e-08` across `mu:x`, `sigma:z`, `hu:w`; bootstrap `R = 99` `overlap = TRUE` on `mu:x` and `hu:w`; `predict`/`fitted`/`residuals` max `|diff| <= 3.070e-12`; `quantile` `0.000e+00`.
- Tests: `write-env-skip-census.R --check` passed (`2294` skip call sites, `+1` for this test file); `run-source-tree-tests.R --check` passed; `test-julia-hurdle-nbinom2-g3-bridge.R` offline `4/0/0/0/1` and live Julia `1.10.12` `35/0/0/0/0` (`4` offline + `31` live assertions).
