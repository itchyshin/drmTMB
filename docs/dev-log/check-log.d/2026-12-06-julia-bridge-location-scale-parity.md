# Check-log for `jo_drm_bridge`

The direct endpoint on Totoro used Julia 1.12.6 and DRModels.jl `ffe6b6f33d7076e07797a1c5d5d850d9572fd11d`. The log likelihood was `-30.3632202526714`. The new-row means were `(0.43959918, 0.65793972, 0.54554928)`, and the standard deviations were `(0.73385040, 0.39444721, 0.58791584)`.

The existing R entry point calls `DRModels.drm_bridge` via JuliaCall. The new test takes that route and compares the returned location and scale parameters with the native TMB fit.

The installed-package run passed all 17 live two-engine assertions with JuliaCall, with no failures, skips, or warnings. The scoped package check reported 0 errors, 1 warning and 0 notes. The warning concerned the unavailable `checkbashisms` script and the existing top-level `news` directory.

```r
devtools::check(document = FALSE,
  args = c("--no-manual", "--no-examples", "--no-tests", "--ignore-vignettes"),
  vignettes = FALSE, quiet = TRUE, error_on = "never")
```

The first draft CI run found the two new environment gates missing from the checked-in skip census. Regenerating it registered exactly those two lines. The generator's check mode confirmed 2,056 skip call sites, and all five census assertions passed in the local package test run.
