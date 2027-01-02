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

## Ordinal REML with the Gamma SD penalty (same day)

- **Whole suite, penalty code:** 1,237 test files, 87,819 results, 366 skips, the same two failures as above and no others.
- **Package check:** same options as above, status OK.
- **New test file:** `test-ordinal-sd-penalty.R`, 52 expectations. All seven of its tests failed before the change.
- **Independent review:** a plain-R calculation gave the same SDs and objective on 7 data sets. Removing the penalty, adding a Jacobian or miscounting the parameters made the tests fail; dropping one of two penalties did not, so a test for that was added. Unclear messages, a missing REML warning in `AIC()` and a needless `drm_control()` refusal were fixed.
- **Left as is:** `heritability()` on such a fit is refused with a message about confidence intervals; the real reason is that it is Gaussian only.
- **Not run:** interval coverage, two penalized intercepts in simulation, live Julia, article builds.

## Labels set by model shape (same day)

- **Rule:** a non-Gaussian REML fit prints as approximate, and also as experimental unless its shape was simulated and passed. `?drmTMB` lists the conditions.
- **Evidence:** `docs/dev-log/simulation-artifacts/2026-12-31-reml-label-plan/RESULTS.md`.
- **New tests:** two in `test-reml-all-families.R`; they failed before the change. The file now has 225 expectations.
- **Whole suite, final code:** 1,237 test files, 87,922 results, 366 skips, the same two failures as above and no others.
- **Package check:** same options as above, status OK.
- **Two independent reviews:** they found that the first rule ignored rows per group, between-group predictors, a missing intercept and the number of slopes; that `print()` of a summary saved earlier would fail; that Julia-engine Poisson REML had no label; and that one test could not fail. All were fixed.
- **Not run:** live Julia, article builds, coverage of the printed intervals.
