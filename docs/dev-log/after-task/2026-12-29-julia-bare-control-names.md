# After task: Julia bare optimizer control names (Refs #2276)

## Goal
Refuse unknown and conflicting repeated names in a bare `control` list on `engine = "julia"`.

## Implemented
`drm_control_julia_bare()` in `R/control.R` runs the constructor's checks but
keeps every entry the caller wrote. It first refuses a name repeated with
different values; a name repeated with identical values is kept once.

## Mathematical contract
No change to any likelihood or estimator.

## Files changed
`R/control.R`, `R/julia-bridge.R` (two call sites),
`tests/testthat/test-2276-regression.R`, `news/julia-bare-control-names.md`,
this report and the check-log shard.

## Checks run
See `docs/dev-log/check-log.d/2026-12-29-julia-bare-control-names.md`.

## Tests of the tests
The new file failed before the fix (8 pass, 6 fail, 1 error) and passes after it
(16 pass).

## Consistency audit
The all-or-nothing Julia routes and the joint missing-predictor adapter share the
second call site, so they now name the refused setting too. `engine = "tmb"`
still warns and ignores unknown names.

## What did not go smoothly
The live run segfaulted until RCall was rebuilt against the R in use.

## Team learning
On Kohaku, set `R_HOME` and build RCall in a scratch depot when using a non-system R.

## Known limitations
A `drm_control()` object is outside this change. Its constructor still drops
unknown names with a warning, and `drm_control(optimizer = )` with a repeated
`g_tol` still uses the first value on the Julia route (read from the code, not run).

## Next actions
Decide whether `drm_control()` itself should refuse repeated optimizer names.
