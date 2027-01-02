# 2027-01-02: refresh stale phylo REML rows in `bridge-parity-smoke-status.tsv` (Refs #544, #2311)

- Goal: replace obsolete June 2026 notes on `ayumi_bridge_gaussian_phylo_mean_reml`, `ayumi_bridge_gaussian_sigma_phylo_reml`, and `ayumi_bridge_gaussian_mu_sigma_phylo_reml` with live same-target `engine = "tmb"` vs `engine = "julia"` measurements.
- Scope: evidence and dashboard table note refresh only; all `bridge_status` values remain `experimental`; no production R or C++ changes.
- Builds: `drmTMB cdf52b1c5` and `DRModels.jl 831dc4790` (`0.9.0`) on Totoro (`R 4.6.1`, Julia `1.10.12`, single core `taskset -c 11`, single-thread env vars, `TMB::openmp(1L, DLL = "drmTMB")`).
- Key numbers: across all 6 phylo ML/REML cells, `|d_logLik| <= 1.315e-10`, `max|d_coef| <= 8.654e-07`, `max rel SE <= 1.312e-06`, exact `df`, `sdpars`, and `corpars`. Surfaced `max|d_fitted| = 1.554 / 1.557` on coupled `mu_sigma_phylo_{ml,reml}` (population vs conditional) and DRModels.jl's ML-profile-on-REML warning.
- Tests: `write-env-skip-census.R --check` passed (`2296` skip call sites, `+3` rows); `run-source-tree-tests.R --check` passed (`54` files, `+1` line for `test-julia-smoke-phylo-reml-parity.R`); `test-julia-smoke-phylo-reml-parity.R` offline `4/0/0/0/1` and live Julia `1.10.12` `26/0/0/0/0` (`119 s`).
