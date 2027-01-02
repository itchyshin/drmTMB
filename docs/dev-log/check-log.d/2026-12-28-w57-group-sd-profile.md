# Gaussian group SD profiles on shared R and Julia responses

On 28 December 2026 I checked [#2095](https://github.com/itchyshin/drmTMB/issues/2095)
on macOS arm64. The base was drmTMB `01818d55` with the new R file added.
I built an isolated package with R 4.6.2 and TMB 1.9.27. Julia 1.13.5 used
DRModels.jl `05c6645776d318d7c86ab35b9517b23bce32d121`. Each process used
one thread for linear algebra.

The [commands and example](../../../tools/drmjl-parity/group-sd-profile/README.md)
use six datasets with 10 or 30 groups and generating SDs of 0, 0.1 and 0.5.
The example with ten groups and SD 0.1 gave upper-tail probabilities of
1, 0.60 and 0.05 at those candidates. Each probability uses 19 draws.
This checks the calculation at the rejection threshold. It cannot measure
repeated-sample coverage.

Across 342 shared draws, the maximum absolute differences from direct Julia
were as follows.

| Quantity | Absolute difference |
| --- | ---: |
| Free log likelihood | 2.19e-11 or less |
| Fixed log likelihood | 7.11e-13 or less |
| Likelihood ratio statistic from the native fit | 4.34e-11 or less |
| Likelihood ratio statistic from the R bridge replay | 9.16e-12 or less |

All 18 upper-tail counts agreed. Julia reported 199 interior and 143 boundary
fits. The R bridge classified the latter as `not_converged`. The independent
refits placed all 143 at zero. The Julia warnings concerned singular
Hessians near the boundary. The comparison uses no Wald standard errors.

The Julia run took 50.24 seconds. Setup and work outside the case fits took
23.97 seconds after Julia started. The first case took 23.93 seconds with
compilation and the other 347 took 2.05 seconds together. Each case includes
both free fits, the reduced fit and three positive SD fits. The second run
reproduced the full table and the checked-in subset byte for byte.

`testthat::test_local(".", load_package = "installed")` with the filter below
passed 974 assertions, including 205 new ones. It reported no failures,
errors or warnings. Two live tests in `profile-targets-julia` skipped.
JuliaCall was unavailable. The replay used actual Julia bridge results.

```text
^(w57-group-sd-profile|gaussian-random-intercepts|profile-sigma-slope-1562|convergence-status-twin|profile-shape-boundary|profile-interpolation-ties|profile-arg-validators|profile-targets-julia)$
```
