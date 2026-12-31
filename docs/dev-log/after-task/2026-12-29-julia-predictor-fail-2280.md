# After task: #2280, explicit predictor failure on the JuliaCall route

## Task goal

Make `engine = "julia"` apply `miss_control(predictor = "fail")` before it drops
incomplete rows, as `engine = "tmb"` does.

## Files created or changed

- `R/julia-bridge.R`: the check, after the joint-imputation dispatch.
- `tests/testthat/test-2280-regression.R`: new.
- `inst/extdata/env-skip-census.tsv`: two new skip sites.
- `news/julia-predictor-fail.md`, check-log shard, this report.

## Checks run and exact outcomes

See `docs/dev-log/check-log.d/2026-12-29-julia-predictor-fail-2280.md`: 65 files,
pass 3891, fail 0, error 0, skip 81. No full suite and no `R CMD check`.

## Consistency audit

The check covers the cross-family, structured and ordinary routes, which all
follow it. Joint imputation is dispatched earlier and is unchanged. The
`miss_control()` documentation already described this behaviour.

## Tests of the tests

The three rejection expectations failed before the fix. Omitted and
response-only controls assert the 22 rows handed to Julia.

## What did not go smoothly

R-to-Julia embedding segfaulted on Kohaku and Totoro (Totoro's was already
documented), so there is no live end-to-end evidence.

## Team learning and process improvements

Mocking the two Julia call sites tests bridge row handling without Julia.

## Design-doc updates

None: no grammar, likelihood or documented policy changed.

## pkgdown/documentation updates

None beyond the news fragment.

## GitHub issue maintenance

The draft PR refers to #2280; the issue stays open.

## Known limitations and next actions

The live test in `test-2280-regression.R` passed on Totoro with Julia 1.10.12 on
2026-12-31 (see the check-log). The Julia 1.12 segfault is not diagnosed.
