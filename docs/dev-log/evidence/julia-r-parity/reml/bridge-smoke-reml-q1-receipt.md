# Same-target parity refresh: phylo ML and REML rows in `bridge-parity-smoke-status.tsv`

Reader: maintainers checking which rows of `docs/dev-log/dashboard/bridge-parity-smoke-status.tsv` remain stale or lack same-target `engine = "tmb"` versus `engine = "julia"` parity.

Scope: evidence only. This receipt measures 6 cells on `drmTMB cdf52b1c5` and `DRModels.jl 831dc4790` (`0.9.0`) and updates only the factual evidence notes for the three Ayumi phylo REML rows (`ayumi_bridge_gaussian_phylo_mean_reml`, `ayumi_bridge_gaussian_sigma_phylo_reml`, `ayumi_bridge_gaussian_mu_sigma_phylo_reml`). No `bridge_status` is promoted beyond `experimental`.

## Builds and environment

- `drmTMB`: `origin/main` commit `cdf52b1c5` (Totoro, R `4.6.1`, `TMB::openmp(1L, DLL = "drmTMB")`).
- `DRModels.jl`: `origin/main` commit `831dc4790` (`v0.9.0`, Julia `1.10.12` in-process via JuliaCall with Julia's `libunwind.so.8` preloaded).
- Single pinned core (`taskset -c 11`), all six single-thread environment variables set.
- Measured: 2027-01-02 (`probe4_smoke_reml_q1.R`, exit status `0`).

## Fixtures

- Fixture 1 (mean-only phylo): `reml_phylo_mean_parity_fixture` (`n_tip = 30`, `n_each = 3`, `seed = 7`, `bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1)`).
- Fixture 2 (repeated-species unit-height tree, `G = 40`, `seed = 1008`): `sigma`-only (`y ~ x, sigma ~ z + phylo(1 | g, tree = tree)`) and matched `mu + sigma` (`y ~ x + phylo(1 | g, tree = tree), sigma ~ z + phylo(1 | g, tree = tree)`).

## Results

| Cell | Estimator | `logLik` (tmb) | `logLik` (julia) | `|d_logLik|` | `max|d_coef|` | `max rel SE` | `df` | `max|d_fitted|` |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- | ---: |
| `phylo_mean_ml` | ML / ML | -73.75992659 | -73.75992659 | 7.105e-14 | 2.797e-09 | 2.290e-07 | 4 / 4 | 1.627e-09 |
| `phylo_mean_reml` | REML / REML | -76.00097713 | -76.00097713 | 5.542e-13 | 1.886e-08 | 2.695e-07 | 4 / 4 | 7.840e-08 |
| `sigma_phylo_ml` | ML / ML | -458.36270301 | -458.36270301 | 2.058e-11 | 8.654e-07 | 1.232e-06 | 5 / 5 | 3.241e-07 |
| `sigma_phylo_reml` | REML / REML | -465.58569955 | -465.58569955 | 1.251e-12 | 4.708e-10 | 3.358e-08 | 5 / 5 | 5.637e-10 |
| `mu_sigma_phylo_ml` | ML / ML | -389.57776698 | -389.57776698 | 1.315e-10 | 3.904e-10 | 1.312e-06 | 7 / 7 | 1.554e+00 |
| `mu_sigma_phylo_reml` | REML / REML | -395.49368474 | -395.49368474 | 3.411e-13 | 1.338e-10 | 8.229e-08 | 7 / 7 | 1.557e+00 |

Additional verified outputs:

- `sdpars` and `corpars` agree to all 6 reported decimal places across every cell (`mu_sigma_phylo_ml`: `sd_mu = 0.622616`, `sd_sigma = 0.280274`, `cor = 0.351738`; `mu_sigma_phylo_reml`: `sd_mu = 0.641185`, `sd_sigma = 0.303331`, `cor = 0.337618`).
- `confint(method = "bootstrap")` on `mu_sigma_phylo_reml` is refused pre-Julia as designed (`#2311`: DRModels.jl cannot yet simulate or refit the coupled mean-scale phylo model).
- `confint(method = "profile", parm = "fixef:mu:x")` returned finite intervals on all 6 cells, with a `DRModels.jl` warning on all 3 REML fits that the stored profile uses the ML likelihood measured from the REML estimate rather than a true REML profile.

## Discrepancies surfaced

1. `bridge-parity-smoke-status.tsv` row `ayumi_bridge_gaussian_phylo_mean_reml` still stated `r_via_julia_status = unsupported` (`r_bridge_warns_and_forwards_ML`), which is obsolete after `test-julia-reml-phylo-mean.R` and `#2318`.
2. `mu_sigma_phylo_ml` and `mu_sigma_phylo_reml` show `max|d_fitted| = 1.554` and `1.557` (same for `residuals()`), because the coupled bridge route returns population-level fitted values while native TMB returns conditional fitted values.
3. REML profile intervals on all three REML phylo cells carry a `DRModels.jl` warning that the profile likelihood is ML, not REML.

## What this does not show

- Interval coverage across repeated simulations.
- Direct-Julia standalone calls separate from the R bridge.
- Promotion of any `bridge_status` beyond `experimental`.
