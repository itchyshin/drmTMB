# G3 bridge inference receipt: `hurdle_nbinom2`

Reader: maintainers and users deciding whether `confint()`, `predict()`, `fitted()`, and `residuals()` work consistently through `engine = "julia"` for `truncated_nbinom2()` with an `hu` submodel (`hurdle_nbinom2`, `inst/extdata/julia-capabilities.tsv` row 21).

Scope: evidence only. This receipt does not change runtime code, does not alter the `nbinom2() + hu` alias fence (tracked separately), and does not promote `r_bridge_status` beyond `partial`. It is a single-fixture, single-seed parity check, not an interval-coverage claim.

## Builds and environment

- `drmTMB`: `origin/main` commit `cdf52b1c5` (installed into isolated lane library on Totoro, R `4.6.1`, `TMB::openmp(1L, DLL = "drmTMB")`).
- `DRModels.jl`: `origin/main` commit `831dc4790` (`v0.9.0`, Julia `1.10.12` via JuliaCall in-process with Julia's `libunwind.so.8` preloaded).
- Hardware and limits: Totoro, single pinned core (`taskset -c 8`), `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `MKL_NUM_THREADS=1`, `OMP_THREAD_LIMIT=1`, `RCPP_PARALLEL_NUM_THREADS=1`, `JULIA_NUM_THREADS=1`.
- Measured: 2027-01-02 (`probe1_hurdle_nb2_g3.R`, exit status `0`, fit time `75.33 s` including Julia boot).

## Fixture

Canonical fixture from `tests/testthat/test-julia-family-hurdle_nbinom2.R` (`n = 1800`, `seed = 20260623`):

```r
bf(count ~ x + habitat, sigma ~ z, hu ~ w + habitat)
family = truncated_nbinom2()
```

Covariates enter all three distributional parameters (`mu`, `sigma`, `hu`).

## Results

- Point fit: `estimator = "ML"` on both engines; `df = 8 / 8`; `nobs = 1800 / 1800`; `logLik = -2996.364475110836` (`tmb`) vs `-2996.364475110862` (`julia`), absolute difference `2.592e-11`.
- `confint(method = "wald")`: `8 / 8` shared rows, `only_tmb = []`, `only_julia = []`, max endpoint absolute difference `3.247e-07`, max width ratio `1.0000`.
- `profile_targets()`: all `8 / 8` fixed-effect parameters report `profile_ready = TRUE`.
- `confint(method = "profile")`:
  - `fixef:mu:x`: `tmb = [-0.24841522, -0.14800458]`, `julia = [-0.24841522, -0.14800458]`, `|d_lo| = 3.611e-11`, `|d_hi| = 5.070e-11`, status `profile` on both.
  - `fixef:sigma:z`: `tmb = [-0.01818689, 0.43428429]`, `julia = [-0.01818691, 0.43428429]`, `|d_lo| = 1.825e-08`, `|d_hi| = 2.169e-10`, status `profile` on both.
  - `fixef:hu:w`: `tmb = [0.26057274, 0.47773446]`, `julia = [0.26057274, 0.47773446]`, `|d_lo| = 8.273e-11`, `|d_hi| = 6.950e-11`, status `profile` on both.
- `confint(method = "bootstrap", R = 99L, seed = 20260824L)` (overlap only, independent RNG streams across engines):
  - `fixef:mu:x` (`51.1 s`): `tmb = [-0.252003, -0.149017]`, `julia = [-0.251845, -0.140647]`, `overlap = TRUE`.
  - `fixef:hu:w` (`39.3 s`): `tmb = [0.277549, 0.462470]`, `julia = [0.274502, 0.466322]`, `overlap = TRUE`.
- Predictions, fitted values, residuals, and quantiles (`newdata = dat[1:10, ]`):
  - `predict(dpar = "mu", type = "response")`: max `|diff| = 7.938e-13`; `type = "link"`: `8.732e-13`.
  - `predict(dpar = "sigma", type = "response")`: max `|diff| = 9.814e-13`; `type = "link"`: `3.070e-12`.
  - `predict(dpar = "hu", type = "response")`: max `|diff| = 1.379e-14`; `type = "link"`: `1.124e-13`.
  - `fitted()`: max `|diff| = 8.906e-13`; `residuals()`: max `|diff| = 8.906e-13`.
  - `predict(type = "quantile", prob = c(0.25, 0.5, 0.75))`: max `|diff| = 0.000e+00`.

## What this does not show

- Interval coverage across repeated simulations.
- Bootstrap endpoint equality (engines use independent RNG streams, so bootstrap is checked by overlap only).
- Random effects, structured terms, or REML on `hurdle_nbinom2`.
- Closure of the `nbinom2() + hu` alias fence (handled separately from this evidence receipt).
