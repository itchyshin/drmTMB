# 2026-12-29 · Gaussian group SD at zero, #2095

The [worked example](../../../tools/drmjl-parity/balanced-sd/README.md)
checks the fit at zero against a search that permits a positive group SD.
For the four-group example, the variance score at zero is zero but the
log likelihood rises from −24.399255 to −24.367543 at SD 0.779196.

## Reproduction

Base `a16ca173`. On Totoro each process used one thread. I sourced
`R/balanced-sd.R` alongside the existing drmTMB 0.9.0 installation from
the Wave 65 experiment. Its build record says dirty, so the run establishes
agreement with that installation. I did not rebuild the package or run a
full package check. R 4.6.1 used TMB 1.9.25 and JuliaCall 0.17.6. Julia
1.12.6 loaded the same DRModels.jl 0.9.0 directory as Wave 65.

The README commands took 2 seconds for TMB, 68 seconds for direct Julia
and 79 seconds for the R bridge, including startup. The three routes
each fitted seven examples with and without the group term. Running
`reference` reproduced the committed CSV byte for byte from those outputs.

The `replay` command took 6.6 seconds with the saved
[Wave 65](https://github.com/itchyshin/drmTMB/pull/2278) responses.
It compared all 1,994 unrestricted likelihoods and 1,760 constrained
pairs at an absolute tolerance of 0.000001. Of 438 rows with estimated
SD zero, 28 were repeated observed fits, 316 were null draws and 94 were
percentile draws. All 44 corrected tail probabilities matched. Withholding
the boundary draws left 11 decisions open. Counting the verified draws
included four of those candidate SDs and excluded seven.

## Regression checks

With testthat 3.3.2, edition 3, `test_dir()` took 26 seconds for these
files. All 720 assertions passed without warnings or skips.

| Test file | Passed |
| --- | ---: |
| test-w67-balanced-sd.R | 136 |
| test-gaussian-random-intercepts.R | 429 |
| test-convergence-status-twin.R | 142 |
| test-profile-sigma-slope-1562.R | 5 |
| test-wald-boundary-guard.R | 8 |

The separate `test-julia-convergence-status-parity.R` run passed 16
assertions and failed eight. Running it again in a clean R process
without sourcing the new file gave identical failure messages. The R
bridge returned `not_converged` on the all-zero Poisson, correlation
boundary and inflated standard error examples. Its convergence flag
also disagreed on the inflated standard error example. The bridge and
status implementation are outside this change.
