# Parity pin: cross-family bridge accessors vs DRModels.jl `mf_*`

## Claim

For the scorecard's cross-family shared-latent fits (DRModels.jl #1689 rows
`jo_mf_accessors`, `bx_xfam_gaussian_poisson`, `bx_xfam_gaussian_nbinom2`), the
`drmTMB_julia_xfam` bridge accessors `coef()`, `coef(dpar = "sigma1"/"sigma2")`,
`fit$loadings`, `rho_latent()`, `logLik()`, `AIC()`, `BIC()`, `nobs()` and
`fitted()` return the same values as the Julia accessors `mf_coef`, `loglik`,
`mf_aic`, `mf_bic(fit; nobs = 300)` and `mf_fitted` on the same 300 rows.
No production code changed.

## Source and execution

- drmTMB: `8d950ba76` (main), R 4.6.2, TMB 1.9.25, JuliaCall 0.17.6.
- DRModels.jl: `ffe6b6f33d7076e07797a1c5d5d850d9572fd11d` (main, clean), Julia 1.12.7, 4 threads.
- Data: columns `y, x, f, ypo, ynb` of scorecard `main.csv` from
  `docs/dev-log/parity-scorecard/gen_data.R` (seed 20261203) at DRModels.jl
  `claude/parity-scorecard-1202` `45c69da2`.
- Generator: `julia --project=<DRModels.jl> tools/drmjl-parity/make-reference-jo-mf-accessors.jl <DRModels.jl> <gen_data output dir>`.
- `OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1`; `TMB::openmp(1, DLL = "drmTMB")` before the R fits.

## Results

Bridge minus Julia, both pairs: coefficients (b1, b2, bsig1, bsig2), both
loadings and rho differ by exactly 0; logLik, AIC and BIC differ by 0;
fitted `mu1` differs by 0 and fitted `mu2` by at most 1.7e-16 relative (the
two languages each evaluate `exp()`). Julia's parameter count
`length(b1) + length(b2) + length(bsig1) + length(bsig2) + 2` is 9 for
Gaussian x Poisson and 10 for Gaussian x NB2; both equal `attr(logLik(fit), "df")`.

## Tests

With `NOT_CRAN=true DRMODELS_JL_PATH=<DRModels.jl> JULIA_HOME=<julia bin>
R_LD_LIBRARY_PATH=/usr/lib/R/lib`:

- `test-parity-jo-mf-accessors-1205.R`: 2 tests, 102 expectations, 0 failed, 0 skipped.
- `test-coefficient-labels.R` (with `DRM_JL_PATH` also set): 44 tests, 135 expectations, 0 failed, 0 skipped.
- `test-drmjl-parity-fixtures.R`: 22 tests, 184 expectations, 0 failed, 6 skipped (the `_re_default` integrator cases, skipped by design).
- `test-xfam-bridge.R`: 12 tests, 101 expectations, 4 failed. All four are the
  pre-existing `is_converged()` / `convergence_status()` "degenerate" report on
  every cross-family fit (open drmTMB #1688); unrelated to this change.
- Skip guards: with no engine path, or with `NOT_CRAN=false`, the new file reports 2 skipped, 0 failed.

`R_LD_LIBRARY_PATH=/usr/lib/R/lib` was a local VM workaround: R's default
library path put `/usr/lib/x86_64-linux-gnu` first, and the JuliaCall
dependency installer then segfaulted (exit status 139) inside Julia's `Pkg.add`.
