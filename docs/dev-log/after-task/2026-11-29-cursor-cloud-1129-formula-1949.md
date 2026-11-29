# After task: formula coercion on #1964

Reader: an R package contributor checking pull request #1964 after Shinichi approved option B on 28 Nov.

## Task goal

Keep option B. `stats::as.formula()` on a `drm_formula` returns the primary location formula so `stats::model.frame()` can use it. Do not add `formula.drmTMB()`. `formula()` on a fitted model stays as it was.

## Files created or changed

- `R/fit-formula-accessors.R`: `formula.drm_formula()` returns the `mu` or `mu1` formula with the response on the left-hand side. `as.formula.drm_formula()` calls that method.
- `NAMESPACE`: `S3method(formula, drm_formula)` next to the existing `S3method(as.formula, drm_formula)`.
- `docs/dev-log/check-log.d/2026-11-29-cursor-cloud-1129-formula-1949.md`
- this report.

`tests/testthat/test-fit-formula-accessors-1949.R` was not edited.

## Checks run and exact outcomes

Local R 4.3.3, `pkgload::load_all()` then `testthat::test_file("tests/testthat/test-fit-formula-accessors-1949.R")`: `[ FAIL 0 | WARN 0 | SKIP 0 | PASS 4 ]`.

No merge commit: the branch already contained `2c76be050`. `devtools::document()` and `devtools::check()` were not run. The NAMESPACE line was added by hand so a full roxygen pass would not rewrite unrelated Rd files.

## Consistency audit

There is no `formula.drmTMB` method in `R/` or `NAMESPACE`. Searched the diff for conflict markers and found none. Inventory files were not edited. This does not change `sigma`, `rho12`, or the location-scale likelihood.

## Tests of the tests

The existing test builds `bf(y ~ x, sigma ~ z)`, passes it to `stats::as.formula()`, and checks that the result is a formula, is not a `drm_formula`, and that `model.frame()` returns `nrow(dat)` rows. That is the approved option B behaviour. On R 4.3.3, `stats::as.formula()` calls `formula()`, so the method that has to exist is `formula.drm_formula()`.

## What did not go smoothly

Option B had removed `formula.drm_formula()` and left `as.formula.drm_formula()`. `stats::as.formula()` never dispatches that method, so `formula.default()` stopped with `invalid formula`.

## Team learning and process improvements

Before exporting `as.formula.*`, print `stats::as.formula` on the oldest supported R. On R 4.3 it is a plain function that calls `formula()`.

## Design-doc updates

None. The formula grammar is unchanged. This is a coercion for `model.frame()`, not a new distributional parameter.

## pkgdown/documentation updates

The roxygen block on `formula.drm_formula()` states that there is no `formula.drmTMB()` method. No Rd file was generated in this commit. The previous `as.formula` export on the branch also had no Rd diff.

## GitHub issue maintenance

No new issue. Comment appended on #1964. refs #1949. The issue stays open.

## Known limitations and next actions

A `drm_formula` with no `mu` or `mu1` entry still aborts in `formula.drm_formula()` with "No location formula found". The touched test does not cover that path. `formula()` on a fitted `drmTMB` object is unchanged because no `formula.drmTMB()` method was added.
