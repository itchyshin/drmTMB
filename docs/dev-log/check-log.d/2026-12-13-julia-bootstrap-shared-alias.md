# Julia bootstrap helper shared-alias comment

## Claim

The fixed-effect bootstrap helper registered by `drm_julia_setup()` names the retained-refit twin through `drmTMB_backend`, the same module variable as the other Julia commands in `R/julia-bridge.R`. The comment no longer contains a bare `DRModels.` token, which `tests/testthat/test-julia-module-compat.R` rejects in non-import setup commands.

## Checks

Environment: R 4.3.3, TMB 1.9.10, testthat 3.2.1, withr 2.5.0, JuliaCall 0.17.6. `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`. `TMB::openmp(1)` after `pkgload::load_all()`. Julia itself is not installed. The compat file mocks `JuliaCall`, so the setup commands are inspected without a live backend.

JuliaCall 0.17.6 was installed in the user library, and `R_LIBS_USER` pointed there.

```sh
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 R_LIBS_USER="$HOME/R/library" \
  Rscript -e 'pkgload::load_all("."); TMB::openmp(1); testthat::test_file("tests/testthat/test-julia-module-compat.R", reporter = "summary"); testthat::test_file("tests/testthat/test-fix-1458-bootstrap-floor.R", reporter = "summary")'
```

`tests/testthat/test-julia-module-compat.R`: 72 passed, 0 failed, 2 skipped (74 results). The skips are the pre-existing live-checkout test (`DRMTMB_JULIA_TESTS` is not `"true"`) and the boot-log test (`On CRAN`). `setup activates before importing and registers only shared-alias helpers` ran for both `DRModels` and `DRM` and passed, including `expect_false(any(grepl("\\b(DRM|DRModels)[.,]", helpers)))`.

`tests/testthat/test-fix-1458-bootstrap-floor.R`: 50 passed, 0 failed, 0 skipped. `TMB::openmp()` was 1 at the start of the session and 1 after both files.
