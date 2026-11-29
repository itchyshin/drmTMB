# 2026-11-29 drm_control parallel validation (#1859)

- **Issue:** refs #1859
- **Change:** `drm_match_control_parallel()` gives a `cli` abort for invalid `parallel` (e.g. logical `FALSE`) instead of raw `match.arg()`.
- **Test:** `tests/testthat/test-drm-control-parallel-1859.R`
- **Local:** `testthat::test_file("tests/testthat/test-drm-control-parallel-1859.R")` — PASS