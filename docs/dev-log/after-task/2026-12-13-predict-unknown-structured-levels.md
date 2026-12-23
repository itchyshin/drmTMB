# After task: refuse unknown spatial and phylo levels in predict()

Reader: an R package contributor who next changes `predict()` for a structured effect.

## Task goal

Issue #1991 asked `predict(fit, newdata = ...)` to stop accepting a spatial or phylogenetic grouping level that was not in the fit. Ordinary factor predictors already error. The maintainer-facing choice in the issue was to refuse those levels the same way, rather than only document that a new level gets a zero structured contribution.

## Files created or changed

- `R/methods.R`: `drm_validate_structured_grouping_newdata()` and the call from `predict.drmTMB()`.
- `man/predict.drmTMB.Rd` and the matching roxygen `@param newdata`.
- `NEWS.md` under 0.9.0.
- `tests/testthat/test-predict-unknown-structured-levels.R`.
- This report and `docs/dev-log/check-log.d/2026-12-13-predict-unknown-structured-levels.md`.

## Checks run and exact outcomes

Local R 4.3.3. The new file passed 30 expectations in 3 tests. Existing tests that still pass a grouping column, or omit it, also passed: Julia `newdata` prediction 15 passed and 1 skipped because DRModels.jl is not installed; phylogenetic conditional prediction 2 passed; fixed-effect unknown factor levels 5 passed; bivariate spatial correlation 41 passed; bivariate phylogenetic intercepts 17 passed. No failures.

## Consistency audit

The new messages say `spatial` and `phylogenetic`, and the public syntax in the docs stays `spatial()` and `phylo()`. This slice does not rename `sigma`, `rho12`, or `meta_V(V = V)`.

```sh
rg "meta_gaussian|tau ~|rho ~" R/methods.R NEWS.md tests/testthat/test-predict-unknown-structured-levels.R man/predict.drmTMB.Rd
```

That search returned no matches in the edited files. A full-repository inventory scan was not needed: formula grammar, likelihoods, and family scope did not change.

## Tests of the tests

Before the change, the issue snippet returned a finite spatial prediction (`-0.008100936`) and the ordinary factor model errored. After the change, the same `NA` site errors with "missing value", and character `"sNEW"` / factor `"sp_99"` error with "unknown spatial grouping level" or "unknown phylogenetic grouping level" and name the unseen label. A fitted level still matches the prediction that omits the grouping column.

## What did not go smoothly

The issue's `factor("sNEW", levels = levels(ds$site))` is `NA` in R, so the pasted spatial call was a missing grouping value, not the string `"sNEW"`. The ordinary-factor error for that object is "missing value", not "unknown factor level". Character `"sNEW"` is the unknown-level case. The check refuses both.

`graft` was not installed in this environment, so the code was located from `R/methods.R` and the issue's line reference.

## Team learning and process improvements

No team-process change. The useful testing detail is above: construct the unknown label as a character or as `factor("sNEW")` when the assertion is about an unseen level, and keep the issue's `levels = fitted` call as the missing-value case.

## Design-doc updates

No design-doc edit. The prediction contract for this case is the `predict()` `@param newdata` text. Likelihoods and formula grammar are unchanged.

## pkgdown and documentation updates

`man/predict.drmTMB.Rd` matches the roxygen change. The pkgdown site was not rebuilt.

## GitHub issue maintenance

#1991 stays open. The branch commit and draft pull request use `refs #1991` and do not use a closing keyword. No issue comment was posted.

## Known limitations and next actions

`animal()`, `relmat()`, and mesh `spatial()` are outside this check. `engine = "julia"` still accepts a new species label and returns the population-level prediction; `tests/testthat/test-julia-predict-newdata.R` locks that in. Omitting the grouping column on a native fit remains the way to ask for a population-level prediction.
