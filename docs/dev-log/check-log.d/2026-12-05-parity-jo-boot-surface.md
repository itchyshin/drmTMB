# 2026-12-05 Gaussian bootstrap point estimates and likelihood surface parity

R base `8d950ba76517d6edf189fdf96404626fcf546e21`, Julia reference `45c69da2da2190913d841ac37da3d7a3a238399e`. The input is the 300-row scorecard data at seed 20261203, restricted to `y,x,z,f` (SHA-256 `2e78266ab56dd175219f2908f04947dc07a9f314355d3c8173d1ec9cb3960aeb`). [Scorecard PR](https://github.com/itchyshin/DRModels.jl/pull/1689) · [drmTMB issue #2029](https://github.com/itchyshin/drmTMB/issues/2029)

| Quantity | Cells | Maximum absolute error | Test threshold |
|---|---:|---:|---:|
| Original-fit coefficient | 5 | 6.1e-12 | 1e-5 |
| Profiled log-likelihood | 9 | 4.4e-11 | 1e-6 |
| Profile deviance | 9 | 8.8e-11 | 1e-6 |

Julia 1.12.6 on Totoro reproduced the scorecard MethodError and returned the same summary by direct call and from the result object with the same seed. It evaluated the default 25 by 25 likelihood grid. The fixture stores rows and columns 1, 13, and 25. R 4.6.0 on Apple silicon passed both new tests (23 expectations). The three adjacent files passed with six existing deprecation warnings and ten existing skips. `pkgdown::check_pkgdown()` reported no problems, with Pandoc warnings for deprecated `--mathjax` syntax.

At the nine matched coordinates, omitting the nuisance optimization raised the maximum absolute log-likelihood error to 4.78. An independent sum of Gaussian log densities at the R nuisance optima matched the R objective within 1.2e-12.

The source tarball contained the new test and all three CSVs. The local package structure check (`R CMD build --no-build-vignettes --no-manual`, then `R CMD check --no-manual --no-vignettes --no-examples --no-tests`) finished with zero errors, two warnings about omitted vignette outputs, and zero notes. The focused test run above supplied the test evidence.
