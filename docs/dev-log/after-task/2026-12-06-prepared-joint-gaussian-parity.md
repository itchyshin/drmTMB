# Prepared Gaussian missing-predictor parity

## 1. Goal

Compare drmTMB's existing formula-based joint model with DRModels.jl's prepared Gaussian model on all four observation patterns.

## 2. Implemented

A regression pins the observed-data joint likelihood, fitted coefficients, row masks, and conditional estimates of missing predictors.

## 3a. Decisions and Rejected Alternatives

Use the formula-based R entry point for numerical parity. The direct prepared-design constructor and its rowwise likelihood interface are separate API questions.

## 4. Files Touched

- `tests/testthat/test-prepared-joint-gaussian-parity.R`
- `docs/dev-log/check-log.d/2026-12-06-prepared-joint-gaussian-parity.md`
- `docs/dev-log/after-task/2026-12-06-prepared-joint-gaussian-parity.md`

## 5. Checks Run

All 12 assertions passed with the installed R package. The check log gives the exact Totoro source, numerical reference, and scoped package-check result.

## 6. Tests of the Tests

The response and predictor masks intersect at exactly one row. The test checks original row IDs and the observed-response mask. The both-missing row has a known conditional estimate from the predictor model alone, so treating its held response as data changes the result.

## 7a. Issue Ledger

DRModels.jl scorecard PR #1689, row `jo_prepared_joint_model`.

## 8. Consistency Audit

The R fit reports the predictor scale as a standard deviation. The test compares its logarithm with the Julia parameter. Gaussian conditional means in Julia and modes in R coincide.

## 9. What Did Not Go Smoothly

For the direct Julia prepared wrapper, the likelihood and coefficient accessors act on its underlying `fit` field. The final reference uses that field and keeps observation masks in the wrapper metadata.

## 10. Known Residuals

The comparison covers one continuous predictor, constant response scale, and fixed design matrices. Tests of other predictors, scale formulas, and standard errors require separate fixtures.

## 11. Team Learning

Memory receipt: the drmTMB LOAD-FIRST manifest and file preflight kept the test on the existing missing-data path.

Golden Set: outside this focused joint likelihood check.

## 12. Cross-Product Coverage

Covers: Gaussian response and a Gaussian missing predictor, with complete rows, either variable missing, and both variables missing.

Does NOT cover: finite-state predictors, multiple missing predictors, random effects, or uncertainty intervals.
