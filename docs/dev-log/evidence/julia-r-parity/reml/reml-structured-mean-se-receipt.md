# Post-#2318 receipt: in-process Gaussian structured-mean REML SEs and intervals

Reader: maintainers and users deciding whether `engine = "julia"` matches `engine = "tmb"` on fixed-effect standard errors, in-process JuliaCall data handover, and `confint()` behaviour for the Gaussian REML models opened by `#2318` (`0271ce06b`).

Scope: evidence only. No production R or C++ code changed. This receipt closes three verification gaps left open in `docs/dev-log/evidence/julia-r-parity/reml/reml-structured-mean-receipt.md`: fixed-effect SE comparison across engines, in-process JuliaCall handover (replacing the earlier file handover), and interval checks on `fixef:mu:x`.

## Builds and environment

- `drmTMB`: `origin/main` commit `cdf52b1c5` (Totoro, R `4.6.1`, `TMB::openmp(1L, DLL = "drmTMB")`).
- `DRModels.jl`: `origin/main` commit `831dc4790` (`v0.9.0`, Julia `1.10.12` in-process via JuliaCall with Julia's `libunwind.so.8` preloaded).
- Single pinned core (`taskset -c 10`), all six single-thread environment variables set.
- Measured: 2027-01-02 (`probe3_reml_structured_se.R`, exit status `0`).

## Fixture

Exact `reml_structured_fixture()` and `reml_structured_forms()` from `tests/testthat/test-julia-reml-structured.R` (`n_id = 16`, `n_each = 5`, `n = 80`, `seed = 11`, coalescent tree Correlation matrix `K` and `A = K`).

## Results (all 9 forms, in-process `engine = "julia"` vs `engine = "tmb"`, `REML = TRUE`)

| Mean terms | `logLik` (tmb) | `logLik` (julia) | `|d_logLik|` | `ml_gap` | `max|d_coef|` | `max rel SE` (shared) | `max|d_fitted|` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `relmat(1 \| id)` | -85.73210940 | -85.73210940 | 5.116e-13 | 1.446 | 7.979e-12 | 2.759e-07 (3/3) | 7.053e-01 |
| `relmat(1 \| id) + (1 \| h)` | -83.97247280 | -83.97247280 | 1.066e-12 | 1.322 | 5.853e-08 | 3.622e-07 (3/3) | 1.020e+00 |
| `animal(1 \| id)` | -85.73210940 | -85.73210940 | 5.116e-13 | 1.446 | 7.979e-12 | 2.759e-07 (3/3) | 7.053e-01 |
| `spatial(1 \| id)` | -88.62722310 | -88.62722310 | 4.832e-13 | 1.702 | 3.594e-09 | 3.116e-07 (3/3) | 7.098e-01 |
| `spatial(1 \| id) + (1 \| h)` | -87.62057841 | -87.62057841 | 5.542e-13 | 1.597 | 4.420e-08 | 2.324e-07 (3/3) | 1.083e+00 |
| `phylo(1 \| id)`, `sigma ~ x` | -84.92053483 | -84.92053483 | 8.527e-14 | 1.408 | 2.504e-08 | 2.842e-07 (4/4) | 6.700e-01 |
| `phylo(1 \| id) + (1 \| h)` | -83.97247280 | -83.97247280 | 5.826e-13 | 1.322 | 5.853e-08 | 3.622e-07 (3/3) | 1.020e+00 |
| `(1 + x \| id)` | -87.16576060 | -87.16576060 | 4.206e-12 | 2.657 | 8.111e-08 | 2.176e-06 (3/3) | 1.050e-06 |
| `(1 \| id) + (1 \| h)` | -88.12904723 | -88.12904723 | 7.816e-13 | 2.519 | 3.263e-08 | 2.728e-07 (3/3) | 1.250e-07 |

## Interval checks on `fixef:mu:x`

- `confint(method = "wald")`: on `relmat` REML, native `engine = "tmb"` marks `fixef:mu:(Intercept)` and `fixef:mu:x` as `wald_unavailable` (`NA`) because `beta_mu` is in TMB's `random=` vector under REML, whereas `vcov(ft)` matches `vcov(fj)` to `2.759e-07` relative and `engine = "julia"` returns finite Wald intervals for all four rows (`fixef:mu:(Intercept)`: `[-0.2300833, 1.8586911]`, `fixef:mu:x`: `[0.5475633, 0.7784265]`, `fixef:sigma:(Intercept)`: `[-0.8319944, -0.4934495]` vs tmb `[-0.8319943, -0.4934496]`, `sigma`: `[0.4351805, 0.6105168]` vs tmb `[0.4351805, 0.6105167]`). Random-effect SD/correlation Wald rows remain `tmb`-only on these REML routes.
- `confint(method = "profile", parm = "fixef:mu:x")`: native `engine = "tmb"` errors on all 9 REML models here; `engine = "julia"` returns finite intervals on all 9 models, with a `DRModels.jl` warning that the stored profile evaluates the ML likelihood measured from the REML estimate rather than a true REML likelihood.
  - `relmat`: `[0.665089, 0.988834]`
  - `relmat_bar`: `[0.628504, 0.947269]`
  - `animal`: `[0.665089, 0.988834]`
  - `spatial`: `[0.658178, 0.990289]`
  - `spatial_bar`: `[0.632737, 0.961581]`
  - `phylo_sigma_x`: `[0.640514, 0.975400]`
  - `phylo_bar`: `[0.628504, 0.947269]`
  - `slope`: `[0.619834, 1.046539]`
  - `crossed`: `[0.623830, 0.949429]`
- `confint(method = "bootstrap", parm = "fixef:mu:x", R = 99L, seed = 20260824L)`:
  - `relmat`: `[0.665662, 0.984024]`, `overlap = TRUE`.
  - `animal`: `[0.665662, 0.984024]`, `overlap = TRUE`.
  - `spatial`: `[0.651130, 0.996004]`, `overlap = TRUE`.
  - `phylo_sigma_x`: `[0.642114, 0.995798]`, `overlap = TRUE`.
  - `phylo_bar`: refused cleanly in `DRModels.jl` (`the marginal simulator for a Gaussian fit with 2 random fields on the mean is not implemented`).

## Real findings surfaced

1. Fixed-effect SEs agree to `2.324e-07` to `2.176e-06` relative across all 9 models when run in-process via JuliaCall.
2. `fitted()` and `residuals()` agree for `slope` (`1.050e-06`) and `crossed` (`1.250e-07`), but differ by `0.670` to `1.083` across all 7 structured-term models (`relmat`, `animal`, `spatial`, `phylo_sigma_x`, `phylo_bar`, `relmat_bar`, `spatial_bar`), where `engine = "julia"` returns population-level values and `engine = "tmb"` returns conditional values.
3. On all 9 REML models, `DRModels.jl` warns that `confint(method = "profile")` profiles the ML likelihood around the REML estimate rather than a restricted likelihood.
4. `bootstrap` on `phylo(1 | id) + (1 | h)` is unimplemented in `DRModels.jl` (2 random fields on the mean).

## What this does not show

- Interval coverage across repeated simulations.
- SDs of `(1 + x | id)` (still empty from `engine = "julia"`).
- Random-effect SD/correlation Wald intervals on these REML routes.
