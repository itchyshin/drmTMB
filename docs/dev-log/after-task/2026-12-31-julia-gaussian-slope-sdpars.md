# After-task: `sdpars` and `corpars` for a Gaussian `(1 + x | g)` on `engine = "julia"`

## Task goal

Make the Julia bridge report the SDs and the correlation of a Gaussian correlated intercept-slope block on `mu` under the native names (ledger row `gaussian_random_slope_mu`, next action (a), Refs #544).

## Files created or changed

- `R/julia-bridge.R`: new `drm_julia_ordinary_gaussian_slope_block()`, called from `drm_julia_structured_parameters()`.
- `tests/testthat/test-julia-gaussian-slope-sdpars.R`: new.
- `news/julia-gaussian-slope-sdpars.md`: new.
- `docs/dev-log/check-log.d/2026-12-31-julia-gaussian-slope-sdpars.md`: evidence.

## Checks run

See the check-log shard. Targeted tests only, on Totoro.

## Consistency audit

With L = [[exp(L11), 0], [L21, exp(L22)]] and Sigma = L L', the intercept SD is exp(L11), the slope SD is sqrt(L21^2 + exp(L22)^2) and the correlation is L21 / slope SD. This is the convention the phylogenetic mu and sigma pair in the same function already uses. The translation only fires for one unlabelled `(1 + x | g)` on `mu`, no structured term, and exactly this group's three coordinates.

## Tests of the tests

The live test failed on the first version of the change (empty `sdpars`), which showed a real fault that the offline test had missed.

## What did not go smoothly

An earlier block in the same function reassigns `recov` without its prefix. The new call reads the coefficients again instead of reusing it.

## Team learning

When a function reassigns a variable inside a branch, check what a later block receives.

## Design-doc updates

None. No formula grammar or likelihood changed.

## pkgdown and documentation updates

None; no exported function changed.

## GitHub issue maintenance

None. The PR uses "Refs #544".

## Known limitations and next actions

- Ledger row `gaussian_random_slope_mu` still needs its claim boundary updated by the maintainer; next action (b), a random-slope predicate in `drm_julia_reml_supported()`, is untouched and may overlap with open PR #2318.
- One draw, ML only, no interval coverage.
