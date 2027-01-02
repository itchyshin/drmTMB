# After-task: Julia `boundary` and `degenerate` fits no longer set optimiser code 1

## Task goal

itchyshin/DRModels.jl#1972: the Julia bridge reported `not_converged` for fits whose stored verdict is `boundary` or `degenerate`. Separate optimiser termination from the public verdict, and keep real optimiser failure.

## Files created or changed

- `R/julia-bridge.R`: `drm_julia_opt_slot()` and its comment.
- `tests/testthat/test-julia-opt-slot-verdict.R`: new.
- `tests/testthat/test-julia-convergence-status-parity.R`: one stale expectation.
- `news/julia-boundary-optimizer-code.md`: new.
- `docs/dev-log/check-log.d/2026-12-31-julia-boundary-optimizer-code.md`: evidence.

## Checks run

See the check-log shard. Targeted tests only, on Totoro, with a red control on the base commit.

## Consistency audit

Readers of `opt$convergence` for Julia fits (`check.R`, `julia-diagnostics.R`, `methods.R`, `julia-joint-methods.R`) all treat 0 as "optimiser finished"; none treats it as "fit is fine". The twin rule in `convergence_status.drmTMB_julia()` already ranks `boundary` and `degenerate` above that code. The cross-family route (`drmTMB_julia_xfam`) shares the opt slot and benefits the same way.

## Tests of the tests

The new live test and the older parity file fail on the base commit and pass with the change.

## What did not go smoothly

The comment above `drm_julia_opt_slot()` said a boundary fit "still sends true". DRModels.jl's code comment says the same, but its code sends `is_converged(fit)`. The comment in this repository is corrected; the DRModels.jl comment is not touched here.

## Team learning

Check the producer's code, not only its comment, before reading a wire flag.

## Design-doc updates

None.

## pkgdown and documentation updates

None.

## GitHub issue maintenance

The PR uses "Refs itchyshin/DRModels.jl#1972". Nothing is closed.

## Known limitations and next actions

- DRModels.jl's comment at the `converged` key in `src/bridge.jl` still describes the older contract; fixing it is a separate DRModels.jl change.
- The Gaussian fit with standard errors disabled that R labels `degenerate` follows another path and is not changed here.
- No live fit ending `not_converged` was built.
