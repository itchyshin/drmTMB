# 2026-12-31 skew_normal bare-nu live evidence (ledger row fe_skew_normal)

Goal: measure live, against native TMB, the shape `bf(y ~ x, sigma ~ z)`, `family = skew_normal()`, `engine = "julia"` with `nu` omitted, which the row said was blocked when it was written. Refs #544.

Environment: Totoro, 1 core per run, R 4.6.1, Julia 1.12.6, drmTMB 0.9.0 sources at main `58d51ecda9`, DRModels.jl main `5c09e96f7`.

Measured on the row's draw (n = 500, seed 20260608, nu = 1.6), julia versus tmb: coef max |d| 1.854e-11 over 5 name-matched coefficients, defaulted `nu:(Intercept)` 1.579471574 on both, logLik -532.154369983720 on both, SE max |d| 5.478e-08 absolute and 1.045e-06 relative, `fitted()` and `residuals()` 2.176e-11, `predict()` for `mu`, `sigma`, `nu` at most 2.2e-11 (stored, `newdata`, response and link). The bare Julia fit equals the explicit `nu ~ 1` Julia fit exactly.

Targeted test results are in the pull request body. Claim boundary: fixed effects only; random effects (#2151, DRModels.jl #2193, #2056), gradients (#2253) and REML (#2324) are not touched; no row promotion.
