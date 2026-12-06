# Check-log for `jo_prepared_joint_model`

The direct prepared-model reference ran on Totoro with Julia 1.12.6 and DRModels.jl `ffe6b6f33d7076e07797a1c5d5d850d9572fd11d`. The Julia fit converged at a joint log likelihood of `42.911335149003655`, and the native R fit gave `42.91133514900367`. The missing-predictor estimates for rows 6, 17, 31 and 42 were `-0.8037253037`, `0.0298028618`, `0.3527022849` and `1.1689351783`.

The local installed-package regression passed 12 assertions with no failures, skips or warnings. The R side uses native TMB and the Julia side uses the matrix-based prepared constructor directly.

```r
devtools::check(document = FALSE,
  args = c("--no-manual", "--no-examples", "--no-tests", "--ignore-vignettes"),
  vignettes = FALSE, quiet = TRUE, error_on = "never")
```

The scoped package check reported 0 errors, 1 warning and 0 notes. The warning concerned the unavailable `checkbashisms` script and the existing top-level `news` directory.
