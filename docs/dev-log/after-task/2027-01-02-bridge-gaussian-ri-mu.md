# After-Task Report: Wave-1 Bridge Promotion for `gaussian_random_intercept_mu`

## Task goal

Move `gaussian_random_intercept_mu` (`bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(), engine = "julia"`) from `r_bridge_status = "experimental"` to `"partial"` under the `docs/design/192` Wave-1 bar using evidence-only verification (`Refs #544`).

## Files created or changed

- `R/julia-bridge.R`: updated `gaussian_random_intercept_mu` `r_bridge_status` (`"experimental"` to `"partial"`), `claim_boundary`, and `next_action`.
- `inst/extdata/julia-capabilities.tsv` and `docs/dev-log/dashboard/julia-capabilities.tsv`: regenerated from `drm_julia_capability_comparison()`.
- `tests/testthat/test-julia-gaussian-ri-mu-bridge.R`: added offline status lock and live unopted non-interactive `Rscript`, post-fit, profile CI, and bootstrap CI parity checks.
- `inst/extdata/env-skip-census.tsv`: regenerated via `tools/write-env-skip-census.R`.
- `news/bridge-gaussian-ri-mu-0102.md` and `docs/dev-log/check-log.d/2027-01-02-bridge-gaussian-ri-mu.md`: recorded news bullet and check-log shard.

## Checks run and exact outcomes

- TDD RED phase on Totoro against `origin/main` (`eaf5c5f59`): `test-julia-gaussian-ri-mu-bridge.R` failed `4` assertions (`r_bridge_status` `"experimental"` vs `"partial"`, `0` errors).
- TDD GREEN phase on Totoro (`R 4.6.1`, Julia `1.10.12`, `OPENBLAS_NUM_THREADS=1`, 1 core): offline 5-file ledger/parity suite (`366` passed, `0` failed, `6` skipped in `1.52s`) and live `test-julia-gaussian-ri-mu-bridge.R` (`23` passed, `0` failed, `0` errors in `109.66s`) passed (`fixef` `1.321e-11`, `logLik` `8.242e-13`, SE `3.333e-07` rel, `fitted`/`residuals`/`predict` `3.075e-11`, profile CI `1.733e-11` rel, bootstrap overlap `TRUE`).
- Static guards: `tools/write-julia-capability-comparison.R` byte-equality check across both TSV copies, `tools/write-env-skip-census.R --check`, and `tools/run-source-tree-tests.R --check` all exited `0`.

## Consistency audit

Ran stale-syntax checks on touched files:
- `rg "meta_gaussian|tau ~|rho ~|meta_known_V" R/julia-bridge.R tests/testthat/test-julia-gaussian-ri-mu-bridge.R` (`0` stale matches in new text).
- Verified both `julia-capabilities.tsv` copies remain byte-identical with `37` rows and only `gaussian_random_intercept_mu` changed.

## Tests of the tests

Confirmed the offline assertions fail (`4` failures) before editing `R/julia-bridge.R` and `inst/extdata/julia-capabilities.tsv`, and confirmed the subprocess test strips `DRMTMB_JULIA_TESTS`, `NOT_CRAN`, `_R_CHECK_PACKAGE_NAME_`, and `TESTTHAT_IS_CHECKING`.

## What did not go smoothly

Standalone `testthat::test_file(..., load_helpers = FALSE)` requires sourcing `tests/testthat/helper-*.R` first so `drm_skip_live_julia()` resolves outside `test_local()`.

## Team learning and process improvements

Keep Wave-1 (`r_bridge_status = "partial"`) promotions decoupled from `inst/extdata/julia-interval-cellmap.tsv` edits until the matching `DRModels.jl` `parity-intervals.tsv` rows land on `DRModels.jl` `main` and `source-pins.json` is repinned.

## Design-doc updates

None required; this slice applies the existing `docs/design/192-capability-comparison-regeneration.md` Wave-1 rule without changing formula grammar or likelihoods.

## pkgdown/documentation updates

No exported function signatures or roxygen blocks changed; added fragment `news/bridge-gaussian-ri-mu-0102.md`.

## GitHub issue maintenance

Local-only hold in effect (`Refs #544`); zero GitHub writes performed.

## Known limitations and next actions

`claim_status` remains `"partial"` on `main` until `confint(method = "wald")` emits `sd:mu:(1 | g)` (`only_tmb = 1` on `main`) and `gaussian_random_intercept_mu` is mapped in `inst/extdata/julia-interval-cellmap.tsv`. `ranef()` has no `drmTMB_julia` method. No interval coverage claim is made.
