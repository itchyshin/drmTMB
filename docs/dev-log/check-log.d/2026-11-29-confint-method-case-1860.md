# 2026-11-29 confint method case folding (#1860)

- **Issue:** refs #1860
- **Change:** `validate_interval_method()` lowercases `method` before `pmatch()`, so `confint(..., method = "Wald")` works.
- **Test:** `tests/testthat/test-confint-method-case-1860.R`
- **Local:** `testthat::test_file("tests/testthat/test-confint-method-case-1860.R")` — PASS