# 2026-12-31: `REML = TRUE` for every one-response family (#1742)

- **Where:** Totoro, single-threaded R, native engine, no live Julia.
- **Against glmmTMB:** 19 models in 10 families, one data set each. Log-likelihood agrees to 1e-6 relative; group SDs and mean coefficients to 1e-3 relative. `cumulative_logit()` with two levels equals binomial REML.
- **Whole suite, final code:** 1,235 test files, 87,765 results, 366 skips, one failure in each of two files. `test-phase18-structured-workflow-registry.R` fails here because the tests ran against an installed copy. `test-reml-phylo-location.R` (optimiser code 1) fails in the same way on unchanged main on this machine. An earlier run also stopped in `test-estimator-surface-conformance.R`, which held the old Poisson refusal; its table row and gate were updated.
- **Tests that read docs, news or articles:** rerun after the last document edits, all pass.
- **Package check:** `R CMD check --no-tests --no-manual --ignore-vignettes`: status OK, no errors, warnings or notes.
- **After-fit functions tried, 11 models, ML beside REML:** `vcov()`, `summary()`, `predict()`, `simulate()`, `residuals()`, `ranef()`, `check_drm()`, `AIC()`, Wald, profile and bootstrap intervals. The only differences: no Wald or profile interval for mean coefficients or cutpoints under REML, which are integrated out.
- **Pilot:** `docs/dev-log/simulation-artifacts/2026-12-31-reml-all-families/`. It is not the labelling simulation.
- **Not run:** live Julia, Windows, macOS, article builds, any coverage study.
- **Independent review:** no wrong coefficient set and no wrong label found. It showed that ordinal REML is not glmmTMB's, that `truncated_poisson()` can never use REML, and that an aliased ordinal predictor failed unclearly. The text, two errors and the tests were changed for these.
