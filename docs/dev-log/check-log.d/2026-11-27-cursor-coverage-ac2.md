# 2026-11-27 — cursor coverage ac2 (R/[a-c]* 0% files)

- Branch `cursor/1127cov-drmTMB-ac2`; coverage measured via `covr::package_coverage(type = "tests")` with `tools/covr-source-tree-layout.sh` planted install path (`NOT_CRAN=false`).
- Added `tests/testthat/test-covr-ac2-topup.R`. It is not in `drm_cran_test_contexts()`, so the CRAN lane does not run it.
- Local: `test_file("tests/testthat/test-covr-ac2-topup.R")` passed under `NOT_CRAN=false` (~25s) and `NOT_CRAN=true` (includes `drm_o3_fit` smoke).
- Issues filed: none.