# Check log: objective_at Student-t nu labels (refs #2209)

## Slice

`objective_at()` refused `fixef:nu:(Intercept)` and `fixef:nu:<covariate>` on converged Student-t fits because `drm_resolve_public_start_target()` only read `names(spec$start$beta_nu)`, which were missing for Student/skew-normal nu starts.

## Change

- Name `beta_nu` at build time in `student_nu_start()` and `skew_normal_nu_start()`.
- Fall back to `colnames(spec$X[[dpar]])` in the `fixef:` branch when start names are absent.

## Tests (targeted)

Command (pending environment install completion):

```sh
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
export R_LIBS_USER=$HOME/R/library
Rscript -e 'TMB::openmp(1)'
Rscript -e 'pkgload::load_all(); testthat::test_file("tests/testthat/test-objective-at-student-nu-2209.R"); testthat::test_file("tests/testthat/test-objective-at.R"); testthat::test_file("tests/testthat/test-cov-1125x7-postfit-objective-heritability.R"); testthat::test_file("tests/testthat/test-cov-1125x4-objective-at-guards.R"); testthat::test_file("tests/testthat/test-cov-1125x13-objective-at-validate.R")'
```

## Guard

`tools/wrong_close_guard.py` — not present in repository at time of slice.