# 2027-01-02: post-#2318 Gaussian structured-mean REML SE and in-process bridge receipt (Refs #544, #2318)

- Goal: close the SE, in-process JuliaCall, and `confint()` evidence gaps listed in `docs/dev-log/evidence/julia-r-parity/reml/reml-structured-mean-receipt.md` across all 9 models opened by `#2318`.
- Scope: evidence and tests only; no production R or C++ changes.
- Builds: `drmTMB cdf52b1c5` and `DRModels.jl 831dc4790` (`0.9.0`) on Totoro (`R 4.6.1`, Julia `1.10.12`, single core `taskset -c 10`, single-thread env vars, `TMB::openmp(1L, DLL = "drmTMB")`).
- Key numbers: all 9/9 models pass in-process with `|d_logLik| <= 4.206e-12`, `ml_gap` `1.322..2.657`, `max|d_coef| <= 8.111e-08`, and fixed-effect `max rel SE` `2.324e-07..2.176e-06`. Surfaced population-vs-conditional `fitted()`/`residuals()` gap (`0.670..1.083`) on all 7 structured models, `DRModels.jl`'s ML-profile-on-REML warning, and the 2-field `phylo_bar` bootstrap refusal.
- Tests: `write-env-skip-census.R --check` passed (`2296` skip call sites, `+2` rows for this test file); `run-source-tree-tests.R --check` passed; `test-julia-reml-structured-se-bridge.R` offline `2/0/0/0/1` and live Julia `1.10.12` `52/0/0/0/0` (`2` offline + `50` live assertions).
