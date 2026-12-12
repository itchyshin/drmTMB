# After Task: Bootstrap retained-refit floor

## Goal

Make drmTMB bootstrap status use the same retained-refit floor as DRModels.jl. A row is `conf.status = "bootstrap"` only when `used >= max(10, attempted %/% 2)`. Below the floor the status is `bootstrap_unavailable`, and the message states how many refits were used, how many were attempted, and the floor.

## Implemented

`bootstrap_retained_refit_floor()` and `bootstrap_refit_availability()` in `R/profile.R` hold the rule. `drm_bootstrap_confint()` calls the helper. Below the floor, native `lower` and `upper` stay missing, which is the same shape as the old `n_ok < 2` branch. At or above the floor, the percentile interval is unchanged, and `bootstrap_at_boundary` is still applied only when the status is already `"bootstrap"`.

The Julia fixed-effect snippet in `drmTMB_drm_bridge_fixef_inference` uses `max(10, result.attempted ÷ 2)` and the same two messages, with Julia `÷` in the unavailable message. On 2 Dec 2026 this path changed status and message only and still forwarded DRM.jl's finite percentile. That gap was closed on 12 Dec 2026: below the floor the snippet now replaces the endpoints before flatten, and `drm_julia_fixef_inference_confint_row()` publishes `NA_real_`. See `docs/dev-log/after-task/2026-12-12-bootstrap-unavailable-na-endpoints.md`.

`bootstrap_refit_one()` still treats a refit as successful when `opt$convergence == 0`. Pull request #1970 owns the `is_converged()` change. This task does not overlap it.

## Mathematical Contract

For `attempted` refits and `used` finite successful estimates, the floor is `max(10, attempted %/% 2)`, matching Julia `max(10, attempted ÷ 2)`. Examples: `attempted = 10` has floor 10; `attempted = 200` has floor 100. The success message remains `"{used}/{attempted} successful refits"`. The unavailable message is `"{used}/{attempted} successful bootstrap refits; need at least {floor} (max(10, attempted %/% 2))"`.

## Files Changed

- `R/profile.R`, `R/julia-bridge.R`
- `man/confint.drmTMB.Rd`, `NEWS.md`
- `vignettes/articles/model-workflow.Rmd`
- `docs/design/12-profile-likelihood-cis.md`
- `docs/design/153-public-bootstrap-interval-closeout.md`
- `docs/dev-log/known-limitations.md`
- `tests/testthat/test-fix-1458-bootstrap-floor.R` and the existing tests listed under Checks
- this note and `docs/dev-log/check-log.d/2026-12-02-bootstrap-retained-refit-floor.md`

## Checks Run

See the check-log shard for the per-file counts. The first suite ran 1859 expectation marks in 1243 seconds: 1854 passed, 1 failed, 4 skipped. The failure was a profile plot test that requires ggplot2. After ggplot2 was installed, that test passed 14/14 in 2 seconds, so the suite is 1855 passed and 0 failed. A 6-second follow-up passed Phase 18 bootstrap (25), default SD Wald confint (16), and skew-normal slant confint (5), and recorded 2 further passes plus 12 skips in the Julia bootstrap and bivariate confint files (`JuliaCall` or `ape` absent). Combined executed expectations: 1903 passed, 0 failed, in 1251 seconds. The floor tests passed, including exact floor and one-below-floor cases for `R = 10` (floor 10) and `R = 200` (floor 100), with the refit function mocked.

Live Julia tests were not run. This machine has no Julia binary. The new test reads `R/julia-bridge.R` and checks the floor expression and the absence of `result.used >= 2`.

## Tests Of The Tests

`tests/testthat/test-fix-1458-bootstrap-floor.R` forces failures through `testthat::local_mocked_bindings()` on `bootstrap_refit_one`. It checks status `"bootstrap"` at the floor and `"bootstrap_unavailable"` one success below it, for both the small-`R` floor of 10 and the `R = 200` floor of 100. The unavailable message must contain the used count, the attempted count, and the floor. Endpoints are finite at the floor and missing below it.

## Changed Existing Expectations

These changes are the floor itself. Tolerances were not weakened and no test was skipped.

Status `"bootstrap"` to `"bootstrap_unavailable"` where `R` is 2 or 3, so the floor is 10:

- `test-profile-targets.R`: worker split, ordinary location-scale random effects, scalar phylogenetic SD targets, structured location-scale dependencies, and bivariate phylogenetic q2 targets. The q2 test also expects missing endpoints and the floor phrase in `profile.message`. `bootstrap.n` stays 2.
- `test-phylo-gaussian.R`: `ci_mu` and `ci_sigma`. Accounting expectations stay at 2 successful refits.
- `test-lognormal-sigma-sd-regression.R`: status only. `bootstrap.n` stays 3 and `draw_used` stays true.
- `test-zero-one-beta-sd-integration.R`, `test-zi-poisson-sd-integration.R`, `test-student-sd-integration.R` (two calls), `test-nbinom2-sd-integration.R` (two calls), `test-lognormal-sd-integration.R`, `test-beta-binomial-sd-integration.R`: a finite-interval assertion at `R = 2` became unavailable status, a missing interval matrix, and the floor phrase.
- `test-julia-binomial-nonlogit-intercept-slope-sd-bridge.R` (`R = 2`), `test-julia-binomial-phylo-sd.R` (`R = 3`), and `test-julia-binomial-sd.R` (`R = 3`): status only. Those three files were not executed here.

`test-simulate-re-form.R` is not a floor-status change. At `R = 7` both endpoint vectors are missing, so the old `lower` inequality could not show that `bootstrap_re_form` changes the refits. The test now compares `bootstrap.diagnostics$estimate` between the marginal and conditional paths.

`test-profile-parallel.R` was not edited. At `R = 3` both serial and cluster endpoints are missing, so `identical()` still holds. That numeric match is now vacuous. The parallel label checks remain.

## Consistency Audit

User-facing text that described the old two-refit floor was updated in the `confint()` roxygen and Rd, `NEWS.md`, the model-workflow article, design notes 12 and 153, and `docs/dev-log/known-limitations.md`.

```sh
rg "fewer than two successful bootstrap|result\.used >= 2|n_ok < 2" --glob '!docs/dev-log/check-log.md'
```

Remaining hits are historical evidence, `.scratch/` copies, and the negative assertion in the new test. `inst/sim/R/sim_bootstrap.R` keeps its own `"ok"` / `"failed"` vocabulary and the sentence `"fewer than two finite bootstrap estimates"`. Roadmap row 172 was left as the historical closeout of the earlier bootstrap metadata work.

## GitHub Issue Maintenance

No issue comment, label, reviewer, or close. The pull request title and commit use `refs #1458` only. Pull request #1970 remains the separate `is_converged()` change.

## What Did Not Go Smoothly

The first profile-targets run failed one plot expectation because ggplot2 was not installed. That failure is unrelated to the floor. `test_file(filter = ...)` is not the argument in testthat 3.3.2; `desc` is an exact description match.

`pkgload::load_all(compile = TRUE)` rebuilt the debug shared library on each new R process. Later runs used `compile = FALSE` against the shared library already in `src/`.

## Team Learning

Put a numeric availability floor in one helper and make the Julia snippet name the same expression. A source-string test is the check that can run when Julia itself is absent.

## Known Limitations

On 2 Dec 2026 the Julia bridge did not blank numeric bounds when status was `bootstrap_unavailable`. Native `confint()` did. That bridge gap was closed on 12 Dec 2026. Phase 18 simulation bootstrap is a separate reporter and was not moved onto this floor. Live Julia tests of the new status were not run on this machine.

## Next Actions

Review against DRModels.jl #1650 when that pull request merges. Keep pull request #1970's `is_converged()` edit out of this branch.
