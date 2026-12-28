# After-task: objective_at Student-t nu fixed-effect labels (refs #2209)

## Goal

Restore `objective_at()` and shared `fixef:` start resolution for Student-t `nu` coefficients on the link scale `log(df - 2)`.

## Files changed

- `R/drmTMB.R`: nu start naming; `drm_resolve_public_start_target()` colnames fallback.
- `tests/testthat/test-objective-at-student-nu-2209.R`: regression tests from issue reproduction.
- `docs/dev-log/check-log.d/2026-12-28-objective-at-student-nu-2209.md`.

## Checks

Targeted testthat files only (`OMP_NUM_THREADS=1`, `OPENBLAS_NUM_THREADS=1`, `TMB::openmp(1)`). Full `R CMD check` not run in this slice.

## Consistency

`objective_at()` reuses `drm_resolve_public_start_target()`; no separate label path. `mu`/`sigma` already named starts from `gaussian_ls_start()`; nu now matches.

## Known limitations

Skew-normal nu labels benefit from the same resolver fallback; not separately asserted beyond Student-t tests here.

## Next actions

None for this slice; leaves #2209 open until owner merges.