# Checking inputs to joint Julia fits

## 1. Goal

The R caller should report a malformed joint request before it starts Julia or evaluates weights.

## 2. Implemented

The bridge checks the names on the list it sends to Julia and requires a nonempty schema string. Both `REML` and `weights_missing` must be single logical values. Explicit imputation settings still select joint fitting when the formula has no entries.

## 3a. Decisions and Rejected Alternatives

R checks the shape of the request. Julia decides whether it recognises the schema version. Keeping these responsibilities separate avoids duplicating a list of supported versions.

## 4. Files Touched

The changes cover `R/julia-joint-call.R`, `test-w24b-julia-joint-call-contract.R` and `test-julia-joint-call.R`. The news file and check log describe the checks.

## 5. Checks Run

On Totoro, five test files passed 126 assertions with no warnings or skips. The dispatch test supplied both supported schema names and verified the order of setup, capability check and call.

## 6. Tests of the Tests

The new tests raised three errors on main. The original dispatch test then failed on the draft because its mock request had no schema. The repaired test checks that both examples arrive unchanged.

## 7a. Issue Ledger

This change concerns the bridge input contract. The tests do not establish whether predictions preserve ordered factor contrasts.

## 8. Consistency Audit

Review confirmed that current callers supply both flags and a schema. The test checks both one and two missing predictors. Formula grammar and likelihoods are unchanged. The news entry records the validation change.

## 9. What Did Not Go Smoothly

The old mock used a list containing only a test label. A valid mock lets the test reach the capability check while the separate invalid-input tests still check refusal.

## 10. Known Residuals

The dispatch test uses a mock Julia call. Unsupported schema versions remain a Julia error.

## 11. Team Learning

Use the same required fields as the real producer when checking call order.

## 12. Cross-Product Coverage

The check covers R validation and dispatch. It does NOT cover live Julia fits, ordered prediction or numerical agreement between engines.
