# Fixed factors after response filtering, 29 December 2026

On a16ca173 the example in [#2279](https://github.com/itchyshin/drmTMB/issues/2279)
gave a mean of 2.819335 for level `c` despite having no measured response
there. The design had four columns and rank three. Julia refused the unused
level before fitting.

The Julia Gaussian `mi()` route now checks the response and imputation formulas
after choosing rows. For ordinary fixed fits, prepare the data explicitly.
With the issue's `d` and `form`, both engines accept the following measured rows.

```r
measured <- droplevels(d[!is.na(d$y), ])
fit <- drmTMB(form, data = measured, engine = "julia")
predict(fit, newdata = data.frame(x = .4, g = c("b", "a")))
# 1.12 2.82
```

The regression file `tests/testthat/test-w75-observed-factor-data.R` passed
57 checks with JuliaCall installed and again without it. For the live comparison,
install this branch, set `DRMODELS_JL_PATH` to an instantiated checkout of
DRModels.jl and run `Rscript --vanilla tools/drmjl-parity/observed-factor-data.R`.
R 4.6.2 and Julia 1.13.5 used DRModels.jl 8928f7ed5.

| Maximum absolute difference | Result |
| --- | ---: |
| Ordinary Julia coefficients versus least squares | 3.243e-13 |
| Joint Julia versus TMB coefficients | 1.812e-11 |
| Joint covariance entries | 2.086e-08 |
| Joint log likelihoods | 3.126e-13 |
| Julia log likelihood versus direct Gaussian integration | 1.421e-14 |
| Julia imputations versus conditional means | 4.441e-16 |

The joint comparison used the original 120 rows in Julia and an independently
filtered 96-row reference in TMB. Both engines refused new predictions at
`c` for the mean and residual standard deviation.
