# Residual SD slope in Gaussian random-intercept models

On the dataset in [#1562](https://github.com/itchyshin/drmTMB/issues/1562), the fitted slope was 0.52348. The ordinary 95% profile interval was [0.37925, 0.66859]. The conditional test also rejected the generating slope of 0.3 on this dataset. Repeated-sample coverage remains unmeasured for the new test.

## What the test conditions on

For `bf(y ~ x + (1 | g), sigma ~ x)`, the mean is a straight line plus a group intercept. The residual standard deviation is `sigma = exp(a + b*x)`. To test a value of `b`, multiply the response, group indicators and `x` by `exp(-b*x)`. The transformed errors have common variance. Project the transformed response onto the transformed indicators and predictor. Hold that projection and the residual length fixed. Under the Gaussian null, the remaining direction is uniform on a sphere for every value of the nuisance parameters.

For each proposed slope, the R and Julia programs project the same independent normal draws using separate QR decompositions. Each program refits the full model and all free parameters of the constrained model. The constrained likelihood must stay constant across directions. The test counts likelihood ratios at least as large as the observed one, including ties within 1e-10.

```r
# d has numeric y and x, and group labels g. Use the installed candidate.
set.seed(1562)
answer <- drmTMB:::drm_sigma_slope_calibration(
  d, slopes = c(0.30, 0.38, 0.52, 0.67), B = 199L
)
answer$grid
subset(answer$refits, status != "converged")
```

The internal function uses unweighted maximum likelihood. Each row is a separate test. It leaves untested slopes open. The rank p-value is `(1 + hits) / (B + 1)`. If a draw fails, `p_min` and `p_max` count all failed draws first as misses and then as hits. A failed observed fit or inconsistent constrained likelihood leaves that slope unresolved.

| Slope | Observed likelihood ratio statistic | Hits out of 199 | Rank p | 95% interval for the simulated tail probability |
|---:|---:|---:|---:|---:|
| 0.30 | 9.23078 | 1 | 0.010 | 0.0001 to 0.0277 |
| 0.38 | 3.80142 | 6 | 0.035 | 0.0111 to 0.0645 |
| 0.52 | 0.00222 | 191 | 0.960 | 0.9223 to 0.9825 |
| 0.67 | 3.91605 | 7 | 0.040 | 0.0143 to 0.0711 |

The last column uses exact binomial limits for simulation uncertainty. At 0.38 and 0.67 these limits straddle 0.05. The four points cannot locate confidence limits precisely.

## Why the group SD matters

In a second example with 293 rows and no simulated group effect, the full fit reached a variance boundary. At a fixed slope of zero, the first constrained fit stopped at a negative log likelihood of 425.57498. The variance score at zero was positive. Restarting the group SD at the residual SD at mean x divided by the square root of average group size gave 425.23025, matching Julia. At slope -0.4 the boundary solution remained preferable. Julia warned about singular curvature for the group SD. The comparison uses no Wald standard error.

## Reproduction

Use R 4.6.2 with TMB 1.9.27 and Julia 1.13.5 with DRModels.jl at `05c6645776d318d7c86ab35b9517b23bce32d121`. The candidate builds on drmTMB `01818d55`. From the package root, after installing the candidate, run

```sh
Rscript tools/drmjl-parity/sigma-slope.R /path/to/DRModels.jl /path/to/output
cmp /path/to/output/sigma-slope.csv tests/testthat/fixtures/drmjl-parity/sigma-slope.csv
Rscript -e 'testthat::test_file("tests/testthat/test-w53-sigma-slope.R", package = "drmTMB", stop_on_failure = TRUE)'
```

The comparison checks the slope and draw identifiers, convergence labels, estimates, both negative log likelihoods and their doubled difference. It requires absolute differences below 1e-6 and identical tail counts. The Julia program separately checks the ML label, slope, status and likelihood returned by `drm_bridge`. The small CSV retains the observed response and first two rotations per slope for offline regression tests.
