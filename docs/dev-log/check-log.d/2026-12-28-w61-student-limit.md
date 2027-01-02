# Student-t derivatives near the Gaussian limit

At `01818d55`, the Student-t log likelihood agreed with the Gaussian limit
even when the derivative with respect to `eta_nu` was wrong. On 48 rows
at `eta_nu = 40`, the derivative of the negative log likelihood was
`-5.098025e-17` in TMB and `-6.573304e-17` in DRModels.jl. At 710 the
TMB second derivative was `NaN`.

The new test failed 22 of 96 checks on that build. All 96 passed after
rebuilding with the revised `src/drm_response_kernels.h`. The R build used
R 4.6.2 on macOS arm64. The Julia reference used Julia 1.13.5 and DRModels.jl
at `05c6645776d318d7c86ab35b9517b23bce32d121`. Regenerating the CSV
gave identical bytes. The largest absolute differences were 3.34e-13
for the negative log likelihood, 2.48e-12 for its gradient and 1.65e-12
for the Hessian.

To repeat the comparison, run the Julia command with that checkout as
the project, install the R package from this branch and run the R test
from the package root.

```sh
julia --project=/path/to/DRModels.jl tools/drmjl-parity/student-limit/reference.jl
Rscript -e 'testthat::test_file("tests/testthat/test-w61-student-limit.R", package = "drmTMB", stop_on_failure = TRUE)'
```

The [after-task report](../after-task/2026-12-28-w61-student-limit.md)
covers the derivation, residual checks and scope of [#1464](https://github.com/itchyshin/drmTMB/issues/1464).
