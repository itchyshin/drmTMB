# After Task: Shared Julia alias in the bootstrap helper comment

Reader: an R package contributor looking at why the Julia module-compat test failed on the retained-refit floor branch.

## Goal

`drm_julia_setup()` must register helpers that call the selected backend only through `drmTMB_backend`. A comment inside `drmTMB_drm_bridge_fixef_inference` named `DRModels.jl`, and `tests/testthat/test-julia-module-compat.R` treats `DRModels.` in a non-import setup command as a bare module reference.

## Implemented

The comment now reads `drmTMB_backend._mf_boot_status`. The floor expression is unchanged: `boot_floor = max(10, result.attempted ÷ 2)`. R comments outside setup commands, including `bootstrap_retained_refit_floor()` in `R/profile.R`, still name DRModels.jl because that text is never sent to Julia.

## Mathematical contract

No likelihood, link, or interval formula changed. The retained-refit rule is still `used >= max(10, attempted / 2)`, with integer division (`%/%` in R, `÷` in the Julia snippet).

## Files changed

- `R/julia-bridge.R`
- `docs/dev-log/check-log.d/2026-12-13-julia-bootstrap-shared-alias.md`
- `docs/dev-log/after-task/2026-12-13-julia-bootstrap-shared-alias.md`

## Checks run

See `docs/dev-log/check-log.d/2026-12-13-julia-bootstrap-shared-alias.md`. The compat file reported 72 passed, 0 failed, and 2 skipped. The retained-refit floor file reported 50 passed, 0 failed, and 0 skipped. Both ran with `OMP_NUM_THREADS=1`, `OPENBLAS_NUM_THREADS=1`, and `TMB::openmp(1)`.

## Tests of the tests

The assertion that failed in CI is unchanged: non-import setup commands must not match `\\b(DRM|DRModels)[.,]`. It passed after the comment used `drmTMB_backend`. The floor file still requires `÷ 2`, rejects `result.used >= 2`, and checks that unavailable bootstrap rows publish `NA_real_`.

## Consistency audit

No formula grammar, family, or public function changed, so the status inventory (`README.md`, `docs/dev-log/internal-roadmap.md`, `NEWS.md`, `docs/dev-log/known-limitations.md`, `docs/design/01-formula-grammar.md`, `vignettes/formula-grammar.Rmd`, `_pkgdown.yml`) was left as it stands. `sigma`, `rho12`, and `meta_V(V = V)` do not appear in this change.

## GitHub issue maintenance

Draft pull request #2015 already tracks this branch for #1458. The title, body, and draft state were left unchanged, and no issue comment was posted.

## What did not go smoothly

`TMB::openmp()` cannot be called before a TMB model is loaded. The test runner called it after `pkgload::load_all()`.

## Team learning

A Julia comment inside a `drm_julia_setup_command()` string is part of the command the compat test scans. Package names belong in R comments above that string, or the comment should use `drmTMB_backend`.

## Known limitations

Live Julia was not run. The setup commands were checked through the mocked `JuliaCall` path in `test-julia-module-compat.R`.

## Next actions

Leave #2015 in draft. A machine with the selected Julia checkout can rerun the same two files with `DRMTMB_JULIA_TESTS=true` when a live backend check is wanted.
