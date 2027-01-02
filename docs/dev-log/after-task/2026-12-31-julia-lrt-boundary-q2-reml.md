# After-task: bridge-axis cells for `lrt_boundary()`, q = 2 and REML

## Task goal

Measure `lrt_boundary()` on two `engine = "julia"` fits for a two-component test and for a REML pair, and record the evidence (ledger row `accessor_chibar_boundary`).

## Files created or changed

- `tests/testthat/test-julia-lrt-boundary-q2-reml.R`: new.
- `news/julia-lrt-boundary-q2-reml.md`: new.
- `docs/dev-log/check-log.d/2026-12-31-julia-lrt-boundary-q2-reml.md`: evidence.
- No package code changed.

## Checks run

See the check-log shard.

## Consistency audit

The helpers copy the argument style of the existing bridge-axis test in `test-lrt-boundary.R` (`do.call(bf, ...)`, the `drmTMB_backend` oracle). The ML-against-REML refusal is checked through the bridge fits.

## Tests of the tests

The oracle comparison is on the statistic and on the p value in absolute and log scale; at p near 1e-22 the log scale is the one that can see a wrong mixture.

## What did not go smoothly

Two test-code errors on the first runs, both fixed before the numbers above.

## Team learning

None new.

## Design-doc updates

None.

## pkgdown and documentation updates

None.

## GitHub issue maintenance

None.

## Known limitations and next actions

- The ledger row stays `partial`; the REML cell is q = 1 and each cell is one draw.
- A REML q = 2 pair is the missing cell if the maintainer wants `covered`.
