# q = 2 coevolution fixture

- Sources: drmTMB `8d950ba76517d6edf189fdf96404626fcf546e21` and DRModels.jl `45c69da2da2190913d841ac37da3d7a3a238399e`. Totoro Julia 1.12.6, seed 20261203.
- Fitting: ten quantities within the exact scorecard tolerance. The largest absolute difference was 2.98e-6. ML log-likelihood differed by 6.33e-9. R optimizer code 0 and positive-definite Hessian, with public status `degenerate` due to the mapped-out rho12 coefficient.
- Simulator: six deterministic covariance terms from the augmented tree and independent residuals. Maximum difference from the R construction was 1.6e-15.
- Local R: 347 expectations passed in three files. Two scratch mutations produced the six expected failures. The Julia reference replay produced byte-identical fixtures.
- [Issue #2027](https://github.com/itchyshin/drmTMB/issues/2027) records the API gaps.
