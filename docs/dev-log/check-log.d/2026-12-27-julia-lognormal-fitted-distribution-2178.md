# 2026-12-27 Julia lognormal fitted_distribution meanlog mapping (refs #2178)

Goal: make `fitted_distribution(fit)` and `fitted_distribution(fit, newdata = d)` agree on training rows for a Julia-engine `lognormal()` fit. DRM.jl stores `dpars$mu` as the median `exp(meanlog)`. Native drmTMB `mu` is `meanlog`, and the lognormal `{d,p,q}` closures pass that column to `stats::dlnorm()` / `plnorm()` / `qlnorm()` as `meanlog`.

Change: `predict_parameters.drmTMB_julia()` now maps stored univariate lognormal `mu` with `log()` before returning the native response-scale parameter. Other stored dpars, including lognormal `sigma`, stay on the existing response-scale path.

Commands:

```sh
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 Rscript -e 'pkgload::load_all("."); TMB::openmp(1); testthat::test_file("tests/testthat/test-julia-lognormal-fitted-distribution.R")'
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 Rscript -e 'pkgload::load_all("."); TMB::openmp(1); testthat::test_file("tests/testthat/test-julia-prediction-scales.R")'
```

Results on this VM, mock Julia payloads, no live Julia engine:

- `test-julia-lognormal-fitted-distribution.R`: 20 passed, 0 failed, 0 skipped.
- `test-julia-prediction-scales.R`: 75 passed, 0 failed, 1 skipped (live Julia engine unavailable).
- Pre-fix mapping check: the same new file reported 11 failures, including training `$params$mu` equal to the stored median and `$q(0.5)` disagreeing with `newdata = d`.

`tools/wrong_close_guard.py` is not in this checkout.

Claim boundary: this records the stored-row lognormal `meanlog` mapping used by `fitted_distribution()`. Fresh-row `predict()` still refuses an `offset()` term. `fitted()` / `residuals()` with an offset remain #2177. The broader `predict_parameters()` scale table remains #2180. Leaves #2178 open.
