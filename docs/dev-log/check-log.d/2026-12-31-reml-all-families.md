# 2026-12-31: `REML = TRUE` for every one-response family (#1742)

- **Where:** Totoro, single-threaded R, native engine, no live Julia.
- **Against glmmTMB:** 17 models in 11 families, one data set each. Log-likelihood agrees to 1e-6 relative; group SDs and mean coefficients to 1e-3 relative. `cumulative_logit()` with two levels equals binomial REML.
- **Whole suite:** 1,235 test files, 87,735 passes, 366 skips, 4 failures and 1 error in three files. `test-estimator-surface-conformance.R` held the old Poisson refusal; its table row and gate were updated and it now passes. `test-phase18-structured-workflow-registry.R` fails here because the tests ran against an installed copy. `test-reml-phylo-location.R` (optimiser code 1) fails in the same way on unchanged main on this machine.
- **Tests that read docs, news or articles:** rerun after the last document edits, all pass.
- **Package check:** `R CMD check --no-tests --no-manual --ignore-vignettes`: status OK, no errors, warnings or notes.
- **After-fit functions tried, 11 models, ML beside REML:** `vcov()`, `summary()`, `predict()`, `simulate()`, `residuals()`, `ranef()`, `check_drm()`, `AIC()`, Wald, profile and bootstrap intervals. The only differences: no Wald or profile interval for mean coefficients or cutpoints under REML, which are integrated out.
- **Pilot:** `docs/dev-log/simulation-artifacts/2026-12-31-reml-all-families/`. It is not the labelling simulation.
- **Not run:** live Julia, Windows, macOS, article builds, any coverage study.
