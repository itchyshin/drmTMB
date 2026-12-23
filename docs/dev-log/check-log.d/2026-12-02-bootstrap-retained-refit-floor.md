# Bootstrap retained-refit floor

## Claim

`conf.status` is `"bootstrap"` only when the number of successful refits is at least `max(10, attempted %/% 2)`. Below that floor the status is `"bootstrap_unavailable"`, the native interval endpoints are missing, and `profile.message` states the used count, the attempted count, and the floor. The Julia fixed-effect bridge snippet uses the same threshold (`max(10, attempted ÷ 2)`).

## Decision

Proposed in this pull request; no owner decision is recorded yet. Twin of DRModels.jl #1650 and of `_mf_boot_status` from DRModels.jl #1051. This note uses `refs #1458` only.

Open pull requests were checked before editing. The only open pull request that mentions #1458 is #1970, which changes refit success inside `bootstrap_refit_one()` to `is_converged()`. That line was left as `refit$opt$convergence == 0L`. No open pull request already applied this floor.

## Source

- Base: `8d950ba76517d6edf189fdf96404626fcf546e21`.
- Branch: `cursor/bootstrap-retained-refit-floor-5f7e`.
- Helper: `bootstrap_retained_refit_floor()` and `bootstrap_refit_availability()` in `R/profile.R`, called from `drm_bootstrap_confint()`.
- Julia snippet: `drmTMB_drm_bridge_fixef_inference` in `R/julia-bridge.R`.

## Checks

Environment: R 4.3.3, `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `TMB::openmp(1)` after `pkgload::load_all()`. Julia is not installed on this machine, so live Julia bridge tests were not executed. The new test locks the embedded Julia source string.

Main suite, testthat summary-reporter marks (one mark per expectation). Wall clock 1243 seconds. With ggplot2 absent, 1854 passed, 1 failed, 4 skipped:

- `test-fix-1458-bootstrap-floor.R`: 35 passed.
- `test-lognormal-sigma-sd-regression.R`: 49 passed.
- `test-lognormal-sd-integration.R`: 26 passed.
- `test-zero-one-beta-sd-integration.R`: 15 passed.
- `test-zi-poisson-sd-integration.R`: 27 passed.
- `test-student-sd-integration.R`: 35 passed.
- `test-nbinom2-sd-integration.R`: 58 passed.
- `test-beta-binomial-sd-integration.R`: 17 passed.
- `test-simulate-re-form.R`: 29 passed (7 of those marks are warnings on an unsupported random-effect refit, not failures).
- `test-biv-lognormal.R`: 34 passed.
- `test-bootstrap-shards.R`: 49 passed.
- `test-bootstrap-cbind.R`: 6 passed.
- `test-bootstrap-response-mask.R`: 30 passed.
- `test-profile-parallel.R`: 26 passed, 3 skipped.
- `test-boundary-surfacing.R`: 16 passed.
- `test-phylo-gaussian.R`: 402 passed, including 17 warning marks.
- `test-simulate-re-form-phylo-interaction.R`: 13 passed. `R = 25` still meets the floor when every refit succeeds (floor 12).
- `test-profile-targets.R`: 987 passed, 1 skipped (`ordinal` is not installed), 1 failed.

The single failure was `tmbprofile bracket-overflow sentinels fail closed before extraction (#1010)`. `plot.profile.drmTMB()` stopped because ggplot2 was not installed, so the expected message `"no valid likelihood-ratio curve to plot"` was not reached. That test does not call bootstrap. After `install.packages("ggplot2")`, the same test passed 14/14 expectations in 2 seconds. With that expectation recovered, the first suite is 1855 passed, 0 failed, and 4 skipped.

A second pass, `compile = FALSE` against the shared library already in `src/`, took 6 seconds and added no failures:

- `test-phase18-sim-bootstrap.R`: 25 passed.
- `test-confint-default-sd-wald.R`: 16 passed.
- `test-confint-skew-normal-slant.R`: 5 passed. The test named for bootstrap calls profile, not `method = "bootstrap"`.
- `test-julia-bootstrap-tree.R`: 2 passed, 6 skipped (`JuliaCall` or `ape` absent).
- `test-julia-biv-confint.R`: 6 skipped (`ape` absent).

Combined: 1903 expectations passed, 0 failed. Skips are the 4 from the first suite plus 12 Julia or ape skips. Wall clock for the executed runs is 1243 + 2 + 6 = 1251 seconds. Three live Julia binomial bootstrap files whose status expectations changed were not executed, because Julia is not installed.

`git diff --check` is recorded with the commit.

## Stale wording

```sh
rg "fewer than two successful bootstrap|result\.used >= 2|n_ok < 2" --glob '!docs/dev-log/check-log.md'
```

Remaining hits are the negative assertion in `tests/testthat/test-fix-1458-bootstrap-floor.R`, the frozen source snapshot under `docs/dev-log/general-sd-regression/evidence/`, and `.scratch/` copies. Those were not edited. `inst/sim/R/sim_bootstrap.R` still says `"fewer than two finite bootstrap estimates"` and still uses `interval_status` `"ok"` / `"failed"`. That Phase 18 helper is a different status vocabulary and was left unchanged.

## Not changed

- `bootstrap_refit_one()` success predicate (pull request #1970).
- Phase 18 `inst/sim/R/sim_bootstrap.R`.
- Historical after-task notes and the frozen `docs/dev-log/check-log.md`.
- `.scratch/mine/julia-bridge.R` and `.scratch/backup/julia-bridge.R`.
