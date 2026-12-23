# Generator fix: `bsig2` axis and loaded-tree provenance

## Claim

`tools/drmjl-parity/make-reference-jo-mf-accessors.jl` builds the `bsig2`
design-column names from the second-axis response (`r2`, `ynb` on the NB2
case) and records the DRModels commit and dirty flag from the tree Julia
loaded. A checkout argument whose `realpath` differs from that tree is an
error. No production `R/` code, fixture, tolerance, or public accessor changed.

## Source

- Branch `cursor/parity-1205-jo-mf-accessors-7c3e`, parent `298f39f40`.
- Edited file: `tools/drmjl-parity/make-reference-jo-mf-accessors.jl`.
- `bsig2` names now call `names_of(r2, rhs[2])`. `bsig1` still uses `r1`.
- Provenance uses `dirname(dirname(pathof(DRModels)))`, checks that this is
  `<repo>/src/DRModels.jl`, then requires `realpath(ARGS[1])` to equal that
  repo before `git rev-parse HEAD` and `git status --porcelain --untracked-files=no`.

The checked-in fixture was left as generated on 2026-12-05 against DRModels
`ffe6b6f33d7076e07797a1c5d5d850d9572fd11d`. Both sigma formulas are
intercept-only, so `r1` and `r2` currently share the label `(Intercept)`.
This VM has no DRModels.jl checkout at that commit, so the fixture was not
regenerated.

## Checks

Environment: Ubuntu 24.04, R 4.3.3, testthat 3.2.1, drmTMB 0.9.0 installed
from this branch into `~/R/library`, Julia 1.12.7 at
`/tmp/julia-dist/julia-1.12.7/bin/julia`. `OPENBLAS_NUM_THREADS=1` and
`OMP_NUM_THREADS=1` were set for the R test. `NOT_CRAN=true`.
`DRMODELS_JL_PATH` and `DRM_JL_PATH` were empty.

Julia parse, exit 0:

```sh
julia --startup-file=no --compile=min -e 'Meta.parseall(read(script, String); filename=script)'
```

`PARSE_OK`, expression head `toplevel`, 7518 bytes.

R test file touched by #2024, exit 0:

```sh
Rscript -e 'testthat::test_file("tests/testthat/test-parity-jo-mf-accessors-1205.R", package = "drmTMB", reporter = "summary")'
```

2 tests, 0 failed, 2 skipped, 0 errors, 0 warnings, 0 expectations evaluated.
Both skips: `DRModels.jl / DRM.jl engine not available (set DRMODELS_JL_PATH or DRM_JL_PATH)`.
Teardown line: `Julia bridge: 0 live tests ran, 2 skipped; the LIVE ENGINE was not exercised in this configuration`.

Provenance probe against a stub `DRModels` package (not the real engine), run
from `/tmp/probe-root` so the repo fixtures were not opened for writing:

- ARGS pointing at a second git checkout: exit 1, error at line 49, `Refusing to attribute reference values to a different checkout.`
- ARGS a symlink to the loaded tree: the provenance guard passed; exit 1 later at line 57 because `/tmp/no-such-data/main.csv` does not exist.
- ARGS path missing: exit 1, `DRModels checkout does not exist`.
- `find /tmp/probe-root -type f` printed nothing. `git status --short` on `tests/testthat/fixtures/drmjl-parity` was empty.

Ledger commands are mutually exclusive in `tools/capability_ledger.py`. The
combined command the task named exits 2:

```text
argument --check-c14-receipt-equivalence: not allowed with argument --check
```

Run separately, both exit 0:

- `python3 tools/capability_ledger.py --check` → `capability-ledger: OK (31 generated outputs)`
- `python3 tools/capability_ledger.py --check-c14-receipt-equivalence` → `C14 receipt equivalence: OK (3 eligible, 7 source-different retained receipts; C17 current-source compatibility PASS)`

## Consistency

No grammar, likelihood, family, or export change. The status inventory
(`README.md`, `docs/dev-log/internal-roadmap.md`, `NEWS.md`,
`docs/dev-log/known-limitations.md`, `docs/design/01-formula-grammar.md`,
`vignettes/formula-grammar.Rmd`, `_pkgdown.yml`) was not edited. `sigma` and
`rho12` wording was not part of this slice. Issue and PR comments were not
posted. The PR body was not edited.
