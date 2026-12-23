# Likelihood Weights

## Purpose

`drmTMB` supports a top-level `weights =` argument, but the meaning is narrow
and explicit. In this package, `weights =` means
ordinary likelihood weights: observation-level multipliers on log-likelihood
contributions.

This is different from known sampling variances or known sampling covariance.
Those belong in `meta_V(V = V)`.

## Public Syntax

Univariate models will use one weight per observed response:

```r
drmTMB(
  drm_formula(
    y ~ x1 + x2,
    sigma ~ x1
  ),
  family = gaussian(),
  data = dat,
  weights = w
)
```

Bivariate models will initially use one weight per complete response pair:

```r
drmTMB(
  drm_formula(
    mu1 = y1 ~ x1,
    mu2 = y2 ~ x1,
    sigma1 = ~ x1,
    sigma2 = ~ x1,
    rho12 = ~ x1
  ),
  family = c(gaussian(), gaussian()),
  data = dat,
  weights = w
)
```

Response-specific bivariate weights are not part of the design. They
would need a separate likelihood and interpretation note.

## Mathematical Contract

For independent univariate rows, the unweighted negative log-likelihood is:

```text
nll = sum_i -log f(y_i | theta_i)
```

With likelihood weights:

```text
nll = sum_i w_i {-log f(y_i | theta_i)}
```

where `w_i` is supplied by `weights =`. The implementation requires all
modelled-row `w_i` to be finite and non-negative. Rows with `w_i = 0`
contribute nothing to the objective but still pass data-shape validation unless
a later decision explicitly drops them.

For complete-row bivariate Gaussian models:

```text
nll = sum_i w_i {-log f([y1_i, y2_i]' | mu1_i, mu2_i, sigma1_i, sigma2_i, rho12_i)}
```

The weight belongs to the response pair, not to `y1_i` or `y2_i` separately.

## Distinction From Known Sampling Covariance

For meta-analysis and other known-uncertainty models, `meta_V(V = V)`
changes the covariance used inside the likelihood:

```text
y ~ N(mu, diag(sigma_i^2) + V)
```

or, for bivariate row-paired models:

```text
y_stack ~ MVN(mu_stack, Omega_stack + V_stack)
```

That is not the same operation as multiplying log-likelihood contributions by
`w_i`. A known sampling variance `vi_i` should not be silently converted to
`weights = 1 / vi_i` inside `drmTMB`. Users who want inverse-variance
meta-analysis should use `meta_V(V = vi)`, because the known uncertainty then
enters the covariance model directly. Deprecated `meta_known_V(V = vi)` remains
a compatibility alias for the same additive known-covariance route.

## Related-Package Caution

Several modelling packages expose something called weights, but the convention
differs by model class. Some use frequency or prior weights. Some variance
function systems represent weights as inverse standard deviations. Because of
that ambiguity, `drmTMB` documentation should not say simply "precision
weights" unless the likelihood equation is also shown.

The first public contract should therefore be:

```text
weights = row likelihood multipliers
meta_V(V = V) = known sampling covariance
sigma ~ x = modelled extra residual or heterogeneity scale
sd(group) ~ x = modelled group-level random-effect scale
```

## Implementation Status

- `weights = NULL` is implemented in `drmTMB()`, not in `drm_formula()`.
- Weights are evaluated in the model-fitting environment and then subset by
  the same row filter as the response and model matrices.
- The processed vector is stored in `fit$model$weights` and exposed through
  `weights(fit)`.
- TMB receives weights as `DATA_VECTOR(weights)`.
- Independent-row likelihood branches multiply each row contribution by
  `weights[i]`.
- Bivariate Gaussian models without full known sampling covariance use one
  weight per complete response row.
- Gaussian tests check that constant weights double the log-likelihood,
  integer weights match row duplication, zero weights match row dropping, and
  malformed weights error clearly.
- A row with weight 0 stays in the model frame and contributes zero
  likelihood. `nobs()` counts it. `fitted()` and
  `residuals(type = "response")` report a value on that row.
  `residuals()` with `type = "pearson"` or `"quantile"` and `simulate()`
  return `NA` there (#1988).
  Positive weights multiply the log-likelihood. They are not folded into
  the Pearson denominator, and they do not rescale simulated draws.
  `stats::residuals.glm(type = "pearson")` multiplies by `sqrt(weights)`,
  so a zero weight is 0. `stats::simulate.glm()` for a Gaussian model
  divides the variance by the weight, so a zero weight is non-finite.
  drmTMB reports `NA` for these residuals and for simulated responses,
  the same reporting rule as a masked missing response. A bootstrap draws
  the weight-0 rows too, so its refits keep every row of the original fit.
- Bivariate Gaussian tests check that constant complete-row weights double the
  log-likelihood and keep parameter estimates stable.
- Full dense `meta_V(V = V)` covariance cannot yet be combined with
  non-unit `weights =`, because that path is one joint MVN likelihood block.
- Until #1459 is decided, the Gaussian `mi()` prior stays unweighted
  (`src/drmTMB.cpp:1434`, `:1475`, and the nbinom2 x Gaussian copy at
  `:4678`). Other `mi()` families already weight the prior (M1).
  `weights = 1` matches the unweighted fit. A Gaussian weight-2 row
  matches a duplicated row in the response term only. Native TMB warns
  with `drmTMB_mi_weights_prior_unweighted` on those Gaussian paths
  only. `engine = "julia"` refuses `mi()` plus non-unit weights for
  every family. Weight 0 or `NA` on a missing `mi()` covariate is
  `drmTMB_mi_zero_weight_missing` (named error, not a drop). Weight 0
  on an observed Gaussian row uses a data-level skip so `y = 1e200`
  keeps `fn` and `gr` finite. `predict()` / `simulate()` allow
  `weights = 1` and refuse non-unit `weights` on an `mi()` fit.

## Open Questions

- Should zero weights keep rows for prediction alignment or be dropped before
  fitting? Rows are kept after validation and contribute zero likelihood.
  Pearson and quantile residuals and `simulate()` report `NA` on those rows
  (#1988).
  Dropping the rows before fitting is still an open alternative.
- Should frequency weights be documented as a special case of likelihood
  weights? This is true for some independent models but needs caution once
  random effects, known covariance, or structured effects are present.
- Should response-specific bivariate weights ever be allowed? This should wait
  until mixed-response bivariate families are designed.
