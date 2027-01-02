# After-Task Report: Wave-1 Bridge Promotion for `gaussian_random_slope_mu`

## Task goal

Move `gaussian_random_slope_mu` (`bf(y ~ x + (1 + x | g), sigma ~ 1), family = gaussian(), engine = "julia"`) from `r_bridge_status = "experimental"` to `"partial"` under the `docs/design/192` Wave-1 bar and refresh stale `DRModels.jl` REML and `corpairs` citations (`Refs #544`).

## Files created or changed

- `R/julia-bridge.R`: updated `gaussian_random_slope_mu` `r_bridge_status` (`"experimental"` to `"partial"`), `drmjl_status`, `claim_boundary`, and `next_action`.
- `inst/extdata/julia-capabilities.tsv` and `docs/dev-log/dashboard/julia-capabilities.tsv`: regenerated from `drm_julia_capability_comparison()`.
- `tests/testthat/test-julia-gaussian-rs-mu-bridge.R`: added offline status/citation lock and live unopted non-interactive `Rscript`, post-fit, profile CI, and bootstrap CI parity checks.
- `inst/extdata/env-skip-census.tsv`: regenerated via `tools/write-env-skip-census.R`.
- `news/bridge-gaussian-rs-mu-0102.md` and `docs/dev-log/check-log.d/2027-01-02-bridge-gaussian-rs-mu.md`: recorded news bullet and check-log shard.

## Checks run and exact outcomes

- TDD RED phase on Totoro against `origin/main` (`eaf5c5f59`): `test-julia-gaussian-rs-mu-bridge.R` failed `6` assertions (`0` errors).
- TDD GREEN phase on Totoro (`R 4.6.1`, Julia `1.10.12`, `OPENBLAS_NUM_THREADS=1`, 1 core): offline 5-file ledger/parity suite (`367` passed, `0` failed, `6` skipped in `1.51s`) and live `test-julia-gaussian-rs-mu-bridge.R` (`23` passed, `0` failed, `0` errors in `126.45s`) passed (`fixef` `3.792e-10`, `logLik` `7.105e-13`, SE `3.328e-07` rel, `fitted`/`residuals`/`predict` `3.067e-10`, profile CI `1.118e-08` rel, bootstrap overlap `TRUE`).
- Static guards: `tools/write-julia-capability-comparison.R` byte-equality check across both TSV copies, `tools/write-env-skip-census.R --check`, and `tools/run-source-tree-tests.R --check` all exited `0`.

## Consistency audit

Ran stale-syntax checks on touched files (`rg "meta_gaussian|tau ~|rho ~|meta_known_V" R/julia-bridge.R tests/testthat/test-julia-gaussian-rs-mu-bridge.R`) and verified both `julia-capabilities.tsv` copies remain byte-identical (`37` rows) with only `gaussian_random_slope_mu` changed.

## Tests of the tests

Verified `test-julia-gaussian-rs-mu-bridge.R` failed `6` offline assertions before editing `R/julia-bridge.R`, and verified the subprocess check runs with `DRMTMB_JULIA_TESTS`, `NOT_CRAN`, `_R_CHECK_PACKAGE_NAME_`, and `TESTTHAT_IS_CHECKING` cleared.

## What did not go smoothly

Nothing blocked execution; kept `drm_julia_reml_supported()` untouched so this evidence branch stays orthogonal to `#2318` and `#2328`.

## Team learning and process improvements

When upstream `DRModels.jl` merges engine capabilities (`#2171` AI-REML, `#2189` `corpairs`), refresh the corresponding `drmjl_status` and `claim_boundary` citations in `R/julia-bridge.R` while keeping R-side gaps (`#2328` `sdpars`/`corpars`) explicitly distinguished from engine limits.

## Design-doc updates

None required; applies existing `docs/design/192-capability-comparison-regeneration.md` rules.

## pkgdown/documentation updates

No roxygen or `_pkgdown.yml` changes required; added `news/bridge-gaussian-rs-mu-0102.md`.

## GitHub issue maintenance

Local-only hold in effect (`Refs #544`); zero GitHub writes performed.

## Known limitations and next actions

`claim_status` remains `"partial"` until `#2328` (`sdpars`/`corpars` translation for `recov_` blocks) and Wald RE SD/correlation `confint()` rows (`only_tmb = 3` on `main`) merge and `gaussian_random_slope_mu` is mapped in `inst/extdata/julia-interval-cellmap.tsv`.
