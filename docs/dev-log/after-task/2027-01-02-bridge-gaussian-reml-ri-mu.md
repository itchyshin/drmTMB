# After-Task Report: Wave-1 Bridge Promotion for `gaussian_reml_random_intercept_mu`

## Task goal

Move `gaussian_reml_random_intercept_mu` (`bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(), REML = TRUE, engine = "julia"`) from `r_bridge_status = "experimental"` and `claim_status = "experimental"` to `"partial"` / `"partial"`, matching its ML twin `gaussian_random_intercept_mu`, with live unopted non-interactive and post-fit parity verification (`Refs #1142, Refs #544`).

## Files created or changed

- `R/julia-bridge.R`: updated `gaussian_reml_random_intercept_mu` `r_bridge_status` and `claim_status` (`"experimental"` to `"partial"`), `claim_boundary`, and `next_action`.
- `inst/extdata/julia-capabilities.tsv` and `docs/dev-log/dashboard/julia-capabilities.tsv`: regenerated from `drm_julia_capability_comparison()`.
- `tests/testthat/test-julia-gaussian-reml-ri-mu-bridge.R`: added offline status/route lock and live unopted non-interactive `Rscript` REML, estimator honesty, post-fit, and bootstrap CI parity checks.
- `inst/extdata/env-skip-census.tsv`: regenerated via `tools/write-env-skip-census.R`.
- `news/bridge-gaussian-reml-ri-mu-0102.md` and `docs/dev-log/check-log.d/2027-01-02-bridge-gaussian-reml-ri-mu.md`: recorded news bullet and check-log shard.

## Checks run and exact outcomes

- TDD RED phase on Totoro against `origin/main` (`eaf5c5f59`): `test-julia-gaussian-reml-ri-mu-bridge.R` failed `7` assertions (`0` errors).
- TDD GREEN phase on Totoro (`R 4.6.1`, Julia `1.10.12`, `OPENBLAS_NUM_THREADS=1`, 1 core): offline 5-file suite (`368` passed, `0` failed, `6` skipped in `1.56s`, including `test-julia-reml-uncited.R`) and live `test-julia-gaussian-reml-ri-mu-bridge.R` (`29` passed, `0` failed, `0` errors in `110.81s`) passed (`fixef` `9.363e-11`, `logLik` `7.816e-13`, SE `3.333e-07` rel, `sdpars` `0.631237`, `fitted`/`residuals`/`predict` `2.681e-08`, bootstrap overlap `TRUE`).
- Static guards: `tools/write-julia-capability-comparison.R` byte-equality check across both TSV copies, `tools/write-env-skip-census.R --check`, and `tools/run-source-tree-tests.R --check` all exited `0`.

## Consistency audit

Verified `route == "reml"` is preserved so `tools/write-parity-matrix.R`'s plain `gaussian()` family matcher cannot absorb this REML row (`test-julia-reml-uncited.R`), and verified zero stale parameter names (`rg "meta_gaussian|tau ~|rho ~|meta_known_V" R/julia-bridge.R tests/testthat/test-julia-gaussian-reml-ri-mu-bridge.R`).

## Tests of the tests

Verified `7` RED failures prior to editing `R/julia-bridge.R`, and verified the live test asserts `as.numeric(logLik(fj_ml)) - as.numeric(logLik(fj)) > 3.0` so an ML fit mislabelled as REML cannot pass.

## What did not go smoothly

Native TMB REML places `beta_mu` in `random`, so native `confint(method = "profile")` refuses `fixef:mu:x` with `missing_tmb_parameter` while Julia profiles it; documented that exact asymmetry in `claim_boundary` rather than forcing an unsupported TMB profile check.

## Team learning and process improvements

Keep `DRModels.jl#2171` AI-REML citations synchronized in `R/julia-bridge.R` so future lanes do not re-introduce an unconditional random-slope REML refusal that conflicts with `#2318`.

## Design-doc updates

None required; `docs/design/261-reml-by-route.md` row counts are unchanged (`37` capability rows).

## pkgdown/documentation updates

No roxygen or `_pkgdown.yml` changes required; added `news/bridge-gaussian-reml-ri-mu-0102.md`.

## GitHub issue maintenance

Local-only hold in effect (`Refs #1142, Refs #544`); zero GitHub writes performed.

## Known limitations and next actions

Remains `"partial"` because native TMB REML marks `fixef:mu:*` Wald rows `wald_unavailable` (`NA`) and refuses `fixef:mu:x` profiling, and `main` still omits `sd:mu:(1 | g)` from Julia Wald `confint()`. No interval coverage claim is made.
