# Wave 63. Which likelihood entered the interval comparison?

For [#1740](https://github.com/itchyshin/drmTMB/issues/1740), the previous
bivariate check compared two labels from Julia. Both could be absent or
agree on REML when the pilot requested maximum likelihood (ML). The check
also passed when the R fit used a different estimator.

Both interval scripts now check the request against each fit and the Julia
bridge response before comparing intervals. The pilot keeps the original
missing responses in simulated datasets. A worker that cannot fit a model
writes its error in `fit_error` and the pilot exits unsuccessfully.

## Independent calculations

For `bf(y ~ x, sigma ~ x)`, let `X` be the intercept and slope design,
`W = diag(1 / sigma)` and `R` the triangular factor of `WX`. The check
requires full column rank `p`. It estimates the mean by least squares on
the weighted data and checks the fitted mean. With `r` the weighted
residual vector, the restricted log likelihood is

`-((n - p) log(2 pi) + r'r) / 2 - sum(log(sigma)) - sum(log(abs(diag(R))))`.

For the 96-row constant-scale example, maximising the full likelihood
gave 16.674131. Evaluating it at the restricted estimates gave 16.663567.
Integrating out the two mean coefficients gave 11.119384. The Julia
bridge reports the second value in `ml_loglik` on the REML fit.

For `bf(binary ~ x + (1 | g))`, the R test solves each standardised
group mode from its score. Write `Z` for the group design multiplied
by the fitted group standard deviation, `u` for those modes and `H` for
the Hessian of the negative joint log density with respect to the
integrated coefficients. ML uses `Z` alone and `p = 0`. Restricted fitting uses
`[X, Z]` and `p = 2`. Both calculations use

`log p(y | beta, u) - u'u / 2 + p log(2 pi) / 2 - log(det(H)) / 2`.

The restricted calculation uses a joint Laplace approximation. A Cox–Reid
adjustment to a profile likelihood is a separate calculation. Julia
refused binomial REML through both its direct and bridge calls.

The Gaussian prior tests reconstruct the marginal density with covariance
`Z Z' + sigma^2 I`. They add the negative log densities of a normal prior
on the slope and a gamma prior on the group standard deviation, separately
and together. Both R entry points reject these priors with REML.

## Paired results

The R package came from `01818d55` with R 4.6.2 and TMB 1.9.27.
Julia 1.13.5 ran DRModels.jl `05c66457`. The scripts could not read Git
metadata inside the temporary source archives. I matched all 77 tracked
R and native source files and 143 Julia source and fixture files against
their Git objects. The table gives absolute log
likelihood differences from the standalone Julia bridge and native R
fits on identical observations.

| Model | Observed rows | Method | Absolute difference |
| --- | ---: | --- | ---: |
| Constant Gaussian scale | 96 | ML | 1.42e-14 |
| Constant Gaussian scale | 96 | REML | 7.46e-14 |
| Gaussian scale varying with x | 180 | ML | 5.68e-14 |
| Gaussian scale varying with x | 180 | REML | 1.14e-13 |
| Bivariate Gaussian | 180 | ML | 4.95e-12 |
| Binomial counts | 180 | ML | 1.25e-12 |
| Binomial near separation | 40 | ML | 8.88e-15 |
| Gaussian with six missing responses | 54 | ML | 4.26e-14 |

## Reproduce the checks

Use a source checkout, a matching local installation of drmTMB and
JuliaCall. Set `DRMODELS_JL_PATH` and `DRM_JL_PATH` to the same Julia
checkout with its `test/parity/fixtures` directory. Run from the package
root.

```r
Sys.setenv(NOT_CRAN = "true", DRMTMB_JULIA_TESTS = "true")
library(drmTMB)
for (f in Sys.glob("tests/testthat/test-w63-*.R")) {
  testthat::test_file(f, package = "drmTMB", stop_on_failure = TRUE)
}
```

Keep the two qualification tables in a temporary directory.

```sh
out=$(mktemp -d)
DRMTMB_P2_OUT="$out/uni.tsv" Rscript tools/parity-p2-pilot.R --g3-qualify
DRMTMB_P2_OUT="$out/biv.tsv" Rscript tools/parity-p2-pilot.R --g3-qualify-biv
DRMTMB_WT="$PWD" Rscript tools/parity-uncited-inference.R
```

Both qualification runs passed. Across three univariate slopes, the
largest absolute endpoint differences were 7.86e-8 for Wald intervals
and 1.51e-10 for profile intervals. All three Wald comparisons crossed
the stricter 1e-9 threshold. All three profile comparisons stayed below it.
The [manifest](../evidence/julia-r-parity/p2-g3/manifest.md) specifies
this control for both methods.

The bivariate pilot returned finite profile bounds for all seven fixed
effects. For the two targets compared with R, the largest absolute
difference was 4.58e-7 for Wald intervals and 5.62e-7 for profiles.
The bootstrap intervals overlapped for all five comparisons, with
zero failed refits out of 99 per target and engine. The separate
inference script also completed its Gaussian and bivariate checks.

The new files passed 150 assertions. The same run included nine
neighbouring files on bootstrap intervals, missing responses, binomial
and Gaussian REML, penalty handling, prior inference and bivariate Julia
intervals. All 570 assertions passed with no skips. The glmmTMB build
used TMB 1.9.25 and warned about the loaded version, 1.9.27. Julia also
reported the six omitted responses and its usual caution about comparing
REML fits with different mean formulas.

The tests check objectives, predictions and refusals on fixed datasets.
Estimating bias, error and interval coverage requires repeated samples.
