# After Task: jo_mf accessor generator provenance

## Goal

Readers: package contributors who regenerate
`tests/testthat/fixtures/drmjl-parity/reference-jo-mf-accessors.csv`, and
reviewers of draft PR #2024. The generator must label the NB2 dispersion
design from the NB2 response, and the provenance file must name the DRModels
tree Julia loaded.

## Implemented

`tools/drmjl-parity/make-reference-jo-mf-accessors.jl` builds `bsig2` column
names with `names_of(r2, rhs[2])`. On the NB2 case, `r2` is `:ynb`. `bsig1`
still uses `r1` (`:y`). Commit and dirty status come from
`dirname(dirname(pathof(DRModels)))` after checking that path is
`<repo>/src/DRModels.jl`. The script errors when `realpath` of the checkout
argument differs from that repo, and when the checkout path does not exist.

The checked-in reference CSV and `PROVENANCE-jo-mf-accessors` are unchanged.
Both sigma formulas are intercept-only, so the recorded `bsig2[1]` label
remains `(Intercept)`, the same label an `r2` intercept design yields. This
VM has no checkout of DRModels `ffe6b6f33d7076e07797a1c5d5d850d9572fd11d`, so
the fixture was not regenerated.

## Mathematical Contract

No likelihood, link, or coefficient definition changed. `bsig2` is the
second-axis log-sigma coefficient block (NB2 size = 1/sigma^2, as the test
file already states). Its design columns belong to the second response.
`rho12` is not involved. Location formulas `y ~ x + f` and `ynb ~ x + f` are
unchanged.

## Files Changed

- `tools/drmjl-parity/make-reference-jo-mf-accessors.jl`
- `docs/dev-log/check-log.d/2026-12-12-parity-jo-mf-accessors-provenance.md`
- `docs/dev-log/after-task/2026-12-12-parity-jo-mf-accessors-provenance.md`
- `docs/dev-log/team-improvements.md` (process note only)

No file under `R/`, `src/`, `NAMESPACE`, `man/`, `tests/`, or
`tests/testthat/fixtures/` changed.

## Checks Run

Exact commands and counts are in the check-log shard. Short version: Julia
1.12.7 `Meta.parseall` returned `PARSE_OK`. The R file
`tests/testthat/test-parity-jo-mf-accessors-1205.R` under `NOT_CRAN=true`,
`OPENBLAS_NUM_THREADS=1`, and `OMP_NUM_THREADS=1` reported 2 skipped, 0
failed, because no DRModels engine path was set. A stub-package probe refused
a mismatched checkout (exit 1, no fixture write), accepted a symlink to the
loaded tree, and refused a missing checkout path. Ledger `--check` and
`--check-c14-receipt-equivalence` each exited 0. The combined invocation exits
2 because those flags are mutually exclusive.

## Tests Of The Tests

The R test still asserts `design_name` for `bsig2[1]` is `(Intercept)`. That
expectation was already true for an intercept-only design on either response,
so this run does not show the expectation failing on the old generator. The
new failure path is the provenance guard: a second git checkout in `ARGS[1]`
stops the script at the `realpath` check, before `main.csv` is read and before
either fixture file is opened.

## Consistency Audit

No design-doc, vignette, pkgdown, NEWS, or roadmap edit. Public terms `sigma`,
`rho12`, and the Julia block name `bsig2` are unchanged. The 2026-12-05
after-task report stays as the record of the original pin. This report covers
the generator correction only.

Stale-wording search was limited to the generator and its test, because the
slice does not change family scope or formula grammar:

```sh
rg "names_of\\(r1, rhs\\[2\\]\\).*bsig2|git -C \\$drmjl_path" tools/drmjl-parity/make-reference-jo-mf-accessors.jl
```

That pattern has no match in the edited generator. The same `git -C` path
argument remains in `tools/drmjl-parity/make-reference.jl`.

## GitHub Issue Maintenance

No issue was opened, closed, or commented. The work stays on draft PR #2024,
which already carries the #1689 scorecard context. The PR body was not edited.

## What Did Not Go Smoothly

This VM started without R or Julia. R 4.3.3 came from Ubuntu packages and
Julia 1.12.7 from the official linux tarball. The live bridge assertions did
not run: `DRMODELS_JL_PATH` was unset, and JuliaCall plus a real DRModels
project were not installed. The ledger script rejects
`--check --check-c14-receipt-equivalence` as a single command, so the two
checks were run separately.

## Team Learning

Record generator provenance from the package Julia loaded, and refuse a
checkout argument that resolves elsewhere. The note is in
`docs/dev-log/team-improvements.md` under 2026-12-12.

## Known Limitations

The R test cannot tell an `r1` intercept label from an `r2` intercept label.
A later regeneration on a non-intercept sigma formula would be the first
fixture in which those labels can differ. `make-reference.jl` still takes its
commit from the path argument. That sibling was left unchanged.

## Next Actions

Regenerate `reference-jo-mf-accessors.csv` only on the DRModels commit named
in `PROVENANCE-jo-mf-accessors`, with `--project` and the checkout argument
pointing at that same tree. Apply the same loaded-tree check to
`make-reference.jl` in a separate change.
