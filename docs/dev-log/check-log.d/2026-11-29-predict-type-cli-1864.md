# 2026-11-29 predict invalid type cli (#1864)

- **Issue:** refs #1864
- **Change:** `predict.drmTMB()` wraps `match.arg(type)` with a `cli` abort listing supported `type` values.
- **Test:** `tests/testthat/test-predict-type-invalid-1864.R`
- **Local:** `testthat::test_file("tests/testthat/test-predict-type-invalid-1864.R")` — PASS