# 2026-12-25: group levels in predict() on Julia-engine fits (refs DRModels.jl#1564)

- **Goal:** refuse unknown and missing group levels in `newdata`, as `engine = "tmb"` does.
- **Where:** Totoro, R 4.6.1, single-threaded. Live fits used Julia 1.10.14 and DRModels.jl main. Julia 1.13 was not run; no Julia code changed.
- **Red then green:** `test-julia-predict-newdata.R` on main 99bb72f65 gave 15 failures and 1 error; with the change 57 passes, 0 failures.
- **Without Julia:** the 87 test files that use `predict()`, `predict_parameters()` or the native check on bridge objects: 1,475 passes, 0 failures, 140 skips (live tests skip without Julia).
- **With live Julia:** 55 test files (the bridge files that use `newdata`, and the cross-family file): 2,312 passes, 4 failures, 1 error, 16 skips. The failures and the error are in three files and are the same on main 99bb72f65 with the same Julia code: `test-julia-binomial-sd-links-bridge.R` (the bridge asks for the Laplace route with a probit link, which DRModels.jl refuses), `test-julia-binomial-sd.R:256` (`is_converged()` is `FALSE`) and `test-julia-predict-quantile.R:513` and `:535` (an outdated family list, and two stored-row differences).
- **Both engines side by side (live):** ordinary, numeric-id, `phylo()`, `relmat(K = )` and `animal(A = )` fits agree on refusal and on the population value. The one difference is a matrix level without data, refused on Julia only.
- **Docs:** only `man/predict.drmTMB_julia.Rd` was taken from roxygen2 7.3.3; other files it would rewrite were left alone. The changed article example was run on `engine = "tmb"`.
- **Not run:** the whole test suite, `R CMD check`, pkgdown.
- **C17 receipt:** `R/methods.R`, `R/drmTMB.R` and `src/drmTMB.cpp` are unchanged, so it is not made stale by this change.

## Date and date-time groups (added after review)

- **Fault:** `drm_id_labels()` called `abs()` on a `Date` or `POSIXct` column. `predict(newdata = )` then stopped at fitted days too: on main for `engine = "tmb"`, and through the new check for `engine = "julia"`.
- **Red then green:** new tests in `test-julia-predict-newdata.R`, `test-predict-random-grouping-1898.R` and `test-relmat-numeric-ids.R` gave 1, 1 and 2 errors with the old code; with the repair 71, 28 and 19 passes, 0 failures.
- **Both engines side by side (live):** daily dates, integer-stored dates, hourly times, times that include midnight, and quarter-second times. Fitted levels, training rows and a left-out column give the same population value; unseen and missing values are refused.
- **Without Julia:** 269 test files (those that name `drm_id_labels` or the group-level check, use `relmat()` or `animal()`, or predict from bridge fits): 37,165 passes, 0 failures, 209 skips.
- **With live Julia:** the three changed Julia test files and `test-julia-structured.R`: 237 passes, 0 failures. The 55-file live set was not repeated.
- **Not repaired:** `drm_julia_group_key()` has the same fault, so *fitting* `relmat()` or `animal()` with a date column still stops on `engine = "julia"` (run live). A text column works.
- **Not run:** R older than 4.6.1. Before R 4.3, `as.character()` writes a midnight time differently on its own than beside other times, so a fitted midnight could be refused there (read, not run).
