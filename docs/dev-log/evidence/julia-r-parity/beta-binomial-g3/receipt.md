# G3 bridge inference receipt: `fe_beta_binomial`

Reader: maintainers and users deciding whether `confint()`, `predict()`, `fitted()`, and `residuals()` work consistently through `engine = "julia"` for fixed-effect `beta_binomial()` (`fe_beta_binomial`, `inst/extdata/julia-capabilities.tsv` row 25).

Scope: evidence only. This receipt does not change runtime code and does not promote `r_bridge_status` beyond `partial`. It is a single-fixture, single-seed parity check, not an interval-coverage claim.

## Builds and environment

- `drmTMB`: `origin/main` commit `cdf52b1c5` (installed into isolated lane library on Totoro, R `4.6.1`, `TMB::openmp(1L, DLL = "drmTMB")`).
- `DRModels.jl`: `origin/main` commit `831dc4790` (`v0.9.0`, Julia `1.10.12` via JuliaCall in-process with Julia's `libunwind.so.8` preloaded).
- Hardware and limits: Totoro, single pinned core (`taskset -c 9`), `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `MKL_NUM_THREADS=1`, `OMP_THREAD_LIMIT=1`, `RCPP_PARALLEL_NUM_THREADS=1`, `JULIA_NUM_THREADS=1`.
- Measured: 2027-01-02 (`probe2_beta_binomial_g3.R`, exit status `0`, fit time `62.60 s` including Julia boot).

## Fixture

Canonical fixture from `tests/testthat/test-julia-family-beta_binomial.R` (`n = 1200`, `seed = 20260510`, `trials` in `8:24`):

```r
bf(cbind(success, failure) ~ x, sigma ~ z)
family = beta_binomial()
```

## Results

- Point fit: `estimator = "ML"` on both engines; `df = 4 / 4`; `nobs = 1200 / 1200`; `logLik = -2888.851317155955` (`tmb`) vs `-2888.851317155957` (`julia`), absolute difference `1.364e-12`.
- `confint(method = "wald")`: `4 / 4` shared rows, `only_tmb = []`, `only_julia = []`, max endpoint absolute difference `1.211e-08`, max width ratio `1.0000`.
- `profile_targets()`: all `4 / 4` fixed-effect parameters report `profile_ready = TRUE`.
- `confint(method = "profile")`:
  - `fixef:mu:x`: `tmb = [0.62457988, 0.72322739]`, `julia = [0.62457988, 0.72322739]`, `|d_lo| = 5.191e-11`, `|d_hi| = 6.772e-12`, status `profile` on both.
  - `fixef:sigma:z`: `tmb = [0.22898780, 0.36960461]`, `julia = [0.22898780, 0.36960461]`, `|d_lo| = 3.652e-10`, `|d_hi| = 5.598e-12`, status `profile` on both.
- `confint(method = "bootstrap", R = 99L, seed = 20260824L)` (overlap only, independent RNG streams across engines):
  - `fixef:mu:x` (`28.5 s`): `tmb = [0.625776, 0.716079]`, `julia = [0.626780, 0.718210]`, `overlap = TRUE`.
  - `fixef:sigma:z` (`18.4 s`): `tmb = [0.235351, 0.364836]`, `julia = [0.220597, 0.379154]`, `overlap = TRUE`.
- Predictions, fitted values, and residuals (`newdata = dat[1:10, ]`):
  - `predict(dpar = "mu", type = "response")`: max `|diff| = 4.434e-13`; `type = "link"`: `6.441e-12`.
  - `predict(dpar = "sigma", type = "response")`: max `|diff| = 1.776e-15`; `type = "link"`: `3.997e-15`.
  - `fitted()`: max `|diff| = 5.652e-13`; `residuals()`: max `|diff| = 5.652e-13`.

## What this does not show

- Interval coverage across repeated simulations.
- Bootstrap endpoint equality (engines use independent RNG streams, so bootstrap is checked by overlap only).
- Random effects, `phylo()` (refused pre-Julia on this family), or REML.
