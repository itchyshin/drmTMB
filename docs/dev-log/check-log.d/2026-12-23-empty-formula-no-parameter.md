# A formula without columns adds no parameter

Reader: the next reviewer of `df`, AIC or status for a `sigma ~ 0` fit.

Cause. The start builders wrote `beta[[1L]] <- value` on a zero-length vector,
which makes it length one. TMB then had a `beta_sigma` of length one against an
`n x 0` design: the coefficient did not enter the likelihood, but it was an
outer parameter, so `df` counted it. Separately, `coefficient_labels()` built
the label `"sigma:"` for an empty block (`paste0("sigma:", NULL)`), which put
an `NA` row in `vcov()` and made `convergence_status()` `"degenerate"`; this
second fault also hit `y ~ 0` and skew-normal `nu ~ 0`, whose `df` was right.

`src/drmTMB.cpp` forms every linear predictor as `X * beta` and never reads a
coefficient by index, so a zero-length coefficient vector is valid for every
family; no placeholder had to be mapped off.

Fix. `drm_start_first()` leaves an empty start empty (Gaussian, bivariate
Gaussian, Student-t `nu`, beta, beta-binomial, zero-one beta, negative
binomial, hurdle, Gamma, Tweedie). `drm_dpar_coefficient_labels()` gives no
label for an empty block. `drm_abort_if_nothing_to_estimate()` refuses a model
with no parameter (`bf(y ~ 0, sigma ~ 0)` crashed R inside `TMB::MakeADFun()`
once the placeholder was gone) and one with no outer parameter (`REML = TRUE`,
`sigma ~ 0`, no random effect). After the merge with the next batch there is
one such function and one error class, `drmTMB_nothing_to_estimate_error`;
`news/nothing-to-estimate.md` describes both refusals.

Evidence, Totoro, R 4.6.1, `n = 80`:

| fit | df before | df after | status before | status after |
| --- | --- | --- | --- | --- |
| Gaussian `c ~ x`, `sigma ~ 0` | 3 | 2 | degenerate | converged |
| Gaussian `c ~ x + (1 | g)`, `sigma ~ 0` | 4 | 3 | boundary | boundary |
| Gaussian `c ~ 0`, `sigma ~ 1` | 1 | 1 | degenerate | converged |
| Student-t `nu ~ 0` | 4 | 3 | degenerate | converged |
| skew-normal `sigma ~ 0` | 4 | 3 | degenerate | converged |
| skew-normal `nu ~ 0` | 3 | 3 | degenerate | converged |
| lognormal, Gamma, NB2, beta-binomial `sigma ~ 0` | 3 | 2 | degenerate | converged |
| Tweedie `sigma ~ 0` | 4 | 3 | degenerate | converged |
| bivariate Gaussian `sigma1 ~ 0` | 7 | 6 | degenerate | converged |
| bivariate Gaussian `rho12 ~ 0` | 7 | 6 | degenerate | converged |

Log-likelihoods are equal before and after to the printed 5 decimals in every
row. Gaussian `sigma ~ 0`: AIC 214.7335 before, 212.7335 after.

A fit with no fixed coefficient at all, such as `bf(y ~ 0 + (1 | g), sigma ~ 0)`
or `cumulative_logit()` with `y ~ 0`, was still `"degenerate"` because its
fixed-effect covariance has no rows. `drm_inference_degenerate()` and the
`standard_errors_finite` row of `check_drm()` now accept that when the Hessian
is positive definite.

Tests: `tests/testthat/test-empty-scale-formula.R`; all tests fail before the fix.

Not changed: with a formula that has columns but no intercept (`sigma ~ 0 +
z`) the start value meant for the intercept still goes to the first column.
