# After task for drmTMB #1792

## 1. Goal

Prevent a wrapper from silently changing how the Julia bridge handles a caller's weights.

## 2. Implemented

`drmTMB()` captures the caller's unforced weights expression with `rlang::enquo0()`, then evaluates it in the data and the caller's environment. The bridge interprets NULL as omitted and applies its existing refusal to supplied weights on this route. Evaluation errors still reach the refusal.

## 3a. Decisions and Rejected Alternatives

Weighted Julia fits require a weight payload and a public capability decision. The 3 PM decision note gives the options. Likelihood weights remain row log-likelihood multipliers on the native TMB route.

## 4. Files Touched

The wrapper is in `R/drmTMB.R`. `DESCRIPTION` declares the capture dependency. `tests/testthat/test-julia-weights-null-1450.R` covers wrapper shadowing and the NEWS fragment documents the result. The C17 manifest points to the fix-commit receipt.

## 5. Checks Run

`docs/dev-log/check-log.d/2026-12-12-1792-forwarded-weights.md` records the commands and counts. The focused live file passed 23 assertions. The 11 affected files reported 720 passes, 2 warnings and 6 skips. All 12 C17 fits reproduced every recorded value exactly.

## 6. Tests of the Tests

Against the parent, the installed-package regression raised two caller-scope failures and an error. The first live parent run returned a fit when the wrapper hid a vector and raised the weights refusal when it shadowed a NULL. On the fix the live forwarded NULL matched the omitted argument in both coefficients and log likelihood.

## 7a. Issue Ledger

Issue #1450 remains open. This change targets a draft stacked on #1792. The separate draft #1960 handles explicit NULL but carries the same caller-scope problem.

## 8. Consistency Audit

The search `rg -n 'weights = NULL|does not support.*weights|weighted.*Julia' news R/julia-bridge.R README.md _pkgdown.yml` located the bridge guard and updated NEWS fragment. The existing formula grammar and likelihood continue to describe these routes. The strict C17 check passed after the receipt refresh.

## 9. What Did Not Go Smoothly

The parent C17 receipt pinned an older R file. A new run reproduced its values before source changes. The first full live run used `DRMODELS_JL_PATH`, while a missing-engine test in that parent clears only legacy variables. The full rerun set the supported `DRM_JL_PATH` and exercised the expected missing-engine result.

## 10. Known Residuals

The ordinary Julia bridge still requires a design decision for non-NULL weights. The regression's live equivalence result covers its Gaussian fixture on the specified Julia source.

## 11. Team Learning

A wrapper can forward an argument's expression while changing which bindings the bridge sees. Test with a wrapper-local binding and a caller-local binding of the same name.

## 12. Cross-Product Coverage

The R bridge tests loaded DRModels.jl `ffe6b6f33d7076e07797a1c5d5d850d9572fd11d` under Julia 1.13.4. The focused live fit test uses the Julia default and explicit NULL calls as Gaussian comparators. This fixture does NOT cover weighted Julia fits, other families, or SD-prior fits. The source review checked caller-scope capture and the rlang version floor.
