# Skew-normal recovery on paired datasets, issue #1631

Both engines reported convergence on all 3,000 datasets. The log likelihood
agreed in 2,955 pairs. The comparisons of all six coefficients and all six
standard errors each also recorded 2,955 matches. The saved totals do not
show how many pairs passed all three checks together.
Of the 45 likelihood differences, 42 occurred at the Gaussian limit. Recomputing each
likelihood with `sn::dsn()` gave a maximum absolute error of 1.57e-11.
Julia found a higher likelihood in 41 pairs and TMB in four. The largest
gap was 0.666 log units in cell 4, replicate 329, seed 667745383.

## What the intervals cover

The model was `bf(y ~ x, sigma ~ z, nu ~ w)`. Here `mu` is the mean,
`sigma` the residual standard deviation and `nu` the signed slant.
The generator set `mu = 0.2 + 0.4*x`, `log(sigma) = log(0.7) + 0.2*z`
and `cor(x, w) = 0.2`. Each cell used 500 replicates.

| Slant | Rows | 95% Wald coverage of the slant intercept, TMB | Julia |
| --- | ---: | ---: | ---: |
| -2.5 + 0.35w | 720 | 94.8% | 94.8% |
| -2.5 + 0.35w | 1,440 | 94.8% | 94.8% |
| 0 | 720 | 68.4% | 68.4% |
| 0 | 1,440 | 62.2% | 62.8% |
| 2.5 + 0.35w | 720 | 95.4% | 95.4% |
| 2.5 + 0.35w | 1,440 | 94.8% | 94.8% |

At zero slant the information for shape is singular. The Monte Carlo
standard error of the coverage estimates there was 2.1 to 2.2 percentage
points. The shortfall supports the warning in `?skew_normal`.

[Recovery](../simulation-artifacts/2026-12-28-skew-normal/recovery.csv)
reports bias and root mean squared error for converged fits with finite
estimates. Coverage uses every attempt. Conditional coverage uses available
intervals on those fits.
[Agreement](../simulation-artifacts/2026-12-28-skew-normal/agreement.csv)
uses absolute tolerance 1e-4 for log likelihood and coefficients, and 1e-3
relative to the larger absolute standard error for each term.
[Reference fits](../simulation-artifacts/2026-12-28-skew-normal/comparators.csv)
compare both engines with `sn` and `glmmTMB` at constant scale and slant.
Both signs passed the 1e-6 likelihood and 1e-4 coefficient checks.
For `sn` I used its centred mean and standard deviation and its direct
slant `alpha`. I started `glmmTMB` at the generating sign, either -1 or
1, to avoid a stationary point at zero. These two fits check the common
parameterization and likelihood. They do not test discovery of the sign
from default starts.

## Reproduce

Install this branch, set `DRMODELS_JL_PATH` to a DRModels.jl checkout and
configure JuliaCall. Run each cell in a fresh R process. The final command
requires `sn` and `glmmTMB`.

```sh
for i in 1 2 3 4 5 6; do
  Rscript --vanilla tools/skew-normal-parity.R runs "$i"
done
Rscript --vanilla tools/skew-normal-parity.R runs report
```

The six processes ran together on Totoro in 276 seconds. Each had one
BLAS thread and four Julia threads. R 4.6.1 used TMB 1.9.25, JuliaCall
0.17.6, sn 2.1.3 and glmmTMB 1.1.15.2. Julia 1.13.5 ran DRModels.jl
`05c6645776d318d7c86ab35b9517b23bce32d121`. The R build used the git
archive of `01818d55ffdd94a0aa81c098c0b88c37a10ec8e4` with the edited
simulation scripts. The archive build recorded an unrelated parent checkout
in its provenance field (#2179). The archive input identifies the source.

The final eight-file test run passed 1,732 expectations, including 75 in
`test-w51-skew-normal-parity.R`, with no warnings, skips or failures.
The existing Julia family test passed 42 more expectations, including
its live source-build comparison. All nine files passed 1,774 checks.
