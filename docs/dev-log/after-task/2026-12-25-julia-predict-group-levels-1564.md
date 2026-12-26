# After task: unknown group levels in predict() on Julia-engine fits (2026-12-25)

## 1. Goal
The R part of DRModels.jl#1564: `predict(newdata = )` on an `engine = "julia"` fit must stop on an unknown or missing group level, by the rule drmTMB already uses (#1898, #1991).

## 2. Implemented
`drm_julia_check_newdata_group_levels()` in `R/julia-bridge.R`, called where the new-data linear predictor is built, so `predict()`, `type = "quantile"` and `predict_parameters()` share it. It reuses the native error (class `drmTMB_newdata_group_level`) and the native exemption for a column that is also a predictor. Only the grouping terms of the requested `dpar` are checked, and the column may be left out.

`drm_id_labels()` in `R/phylo-utils.R` now reads dates and date-times by their printed label. It used to stop on them, which broke `predict(newdata = )` for such groups on both engines.

`drm_julia_predict_sd()` no longer needs the grouping column in `newdata`; each row then counts as its own group, as with `engine = "tmb"`. Without this, `predict_parameters()` on an `sd(g) ~ z` fit could not give the table for a new group: `mu` refused the new label and `sd(g)` refused a missing column. A missing predictor of the SD is now a clear error there.

## 3a. Decisions and Rejected Alternatives
An `animal()` or `relmat()` level that is in the matrix but has no data is refused on a Julia fit, although `engine = "tmb"` accepts it. The bridge sends only the matrix rows of the levels in the data, so that level is not in the Julia fit, and the ruling counts only fitted levels. `sd(g)` predictions still accept a new group on both engines, because the SD depends only on its predictors.

## 4. Files Touched
`R/julia-bridge.R`, `R/phylo-utils.R`, `man/predict.drmTMB_julia.Rd`, `NEWS.md`, `vignettes/julia-engine.Rmd`, six test files (`test-julia-predict-newdata.R`, `test-julia-gaussian-sd-parity.R`, `test-julia-conditional-components.R`, `test-julia-conditional-prediction.R`, `test-predict-random-grouping-1898.R`, `test-relmat-numeric-ids.R`), the check-log entry and this report.

## 5. Checks Run
See `docs/dev-log/check-log.d/2026-12-25-julia-predict-group-levels-1564.md`.

## 6. Tests of the Tests
The new tests were run against the package built from main 99bb72f65 first: 15 failures and 1 error. With the change there are none. The date tests were also run on the old code first: 4 errors in three files. The `sd(g)` tests gave one error in each of two files on the code before that repair, and the missing-predictor check gave one error before it was added.

## 7a. Issue Ledger
DRModels.jl#1564 stays open until its Julia part lands. No issue was opened or closed.

## 8. Consistency Audit
Three existing tests used an unseen group and expected success; they now use fitted levels, or expect the error. The Poisson random-slope example in the Julia engine article also used unseen groups and has stopped with an error on `engine = "tmb"` since #1965; it now uses fitted groups.

## 9. What Did Not Go Smoothly
Numeric group ids first broke the error message, because the shared helper expects labels. The numeric-id test found it. Date groups were missed at first and found in review, and so was the dead end for `sd(g)` fits.

## 10. Known Residuals
Fitting `relmat()` or `animal()` with a date column still stops on `engine = "julia"`, because `drm_julia_group_key()` has the same fault. It must agree with the labels DRModels.jl writes, so it needs its own change.

On `engine = "julia"`, `predict(newdata = )` for the other parameters, such as `mu`, still takes a predictor that is missing from `newdata` from the workspace when a variable of that name exists there. It is the same on main; `engine = "tmb"` stops. Not changed here.

Grouping columns of other classes stored as doubles, such as `hms` and zoo `yearmon`, are still refused by `predict(newdata = )` on `engine = "tmb"` at fitted levels, because `drm_id_labels()` writes their numbers and the fit stores the printed label. It is the same on main. Turn the column into text first.

A cross-family fit with an all-zero Poisson group reads `"converged"`, whereas the native Poisson fit of the same kind reads `"degenerate"`. Seen while checking #1892; not changed here. Three live test files fail on main as well; the check log names them.

## 11. Team Learning
Check a private library is complete before a probe: an unfinished install silently falls back to the shared, older drmTMB.

## 12. Cross-Product Coverage
gllvmTMB was not checked.
