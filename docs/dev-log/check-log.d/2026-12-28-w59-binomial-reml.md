# Binomial tails in ML and REML, #1740

The original build at `01818d55` failed to fit the 211-row cloglog example
by either method. The 227 checks in `test-w59-binomial-reml.R` gave 17
failed assertions, two optimizer errors and six warnings. With the new
`src/drm_numeric.h`, all 227 passed without warnings.

## How to repeat the comparison

Install the package from a clean build. From the repository root, run
the following with DRModels.jl at `05c6645776d318d7c86ab35b9517b23bce32d121`.
The test uses the saved values, so ordinary R checks do not need Julia.

```sh
out=$(mktemp -d)
julia --startup-file=no --project="$DRMODELS" tools/drmjl-parity/binomial-reml/reference.jl "$out"
Rscript --vanilla -e 'library(drmTMB); testthat::test_file("tests/testthat/test-w59-binomial-reml.R", package="drmTMB", load_package="installed", stop_on_failure=TRUE)'
```

Compare the two generated CSV files with `tests/testthat/fixtures/w59-binomial-reml/`.
The binary data repeat 16 group patterns under distinct IDs. Eight of the
32 groups have two ordinary observations. Three extra outcomes, a zero at
offset -800 and two ones at 275, have effectively unit probability.
Removing these rows should leave the objective and estimates unchanged
at the precision tested.

## Results

R 4.6.2, TMB 1.9.27 and Julia 1.13.5 on macOS arm64 gave these maximum
absolute differences across logit, probit and cloglog.

| Comparison | Maximum absolute difference |
| --- | ---: |
| ML negative log likelihood at each optimum | 1.58e-11 |
| ML intercept, slope and log group SD | 2.53e-10 |
| ML standard errors for those three estimates | 5.47e-8 |
| ML and REML objectives at 12 fixed points | 8.98e-11 |
| Derivative with respect to log group SD at those points | 1.71e-10 |

For ML, `drm(..., marginal = :Laplace)` fitted the same rows in Julia.
For the fixed points, the Julia script finds the conditional mode using
DRModels' Bernoulli likelihood and ForwardDiff. It integrates the group
intercepts for ML and adds both fixed coefficients to the integral for
REML. With p integrated fixed coefficients, the negative log likelihood
retains the constant `-p * log(2*pi) / 2`. The script differentiates the
result by a five-point difference. The REML comparison uses this calculation
because DRModels lacks a native binomial REML fit.

The tests also check population predictions, REML refits with `update()`,
and the refusal of fixed-effect priors, group SD priors and both together
under REML. The change leaves those restrictions in place.
