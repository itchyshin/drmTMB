# After-Task: post-#2318 Gaussian structured-mean REML SE and in-process bridge receipt

## Task goal

Close the verification gaps noted in
`docs/dev-log/evidence/julia-r-parity/reml/reml-structured-mean-receipt.md` by
measuring fixed-effect SEs, in-process JuliaCall handover, `fitted()` /
`residuals()`, and `confint()` behaviour across all 9 Gaussian REML models
opened by `#2318` (`0271ce06b`).

## Files created or changed

- `tests/testthat/test-julia-reml-structured-se-bridge.R` (new standalone
  offline and live test file).
- `docs/dev-log/evidence/julia-r-parity/reml/reml-structured-mean-se-receipt.md`
  (new receipt covering all 9 models).
- `docs/dev-log/check-log.d/2027-01-02-reml-structured-se-bridge.md` (new
  shard).
- `docs/dev-log/after-task/2027-01-02-reml-structured-se-bridge.md` (this
  file).
- `inst/extdata/env-skip-census.tsv` (regenerated in this isolated worktree).

No production `R/` or `src/` file was changed.

## Checks run and exact outcomes

All live runs executed on Totoro (`R 4.6.1`, `Julia 1.10.12`, `drmTMB cdf52b1c5`,
`DRModels.jl 831dc4790` / `0.9.0`, `taskset -c 10`, single-thread env vars,
`TMB::openmp(1L, DLL = "drmTMB")`).

- Probe `probe3_reml_structured_se.R`: exit `0`; all 9/9 models matched in-process
  with `|d_logLik| <= 4.206e-12`, `ml_gap` `1.322..2.657`, `max|d_coef| <= 8.111e-08`,
  and fixed-effect `max rel SE` `2.324e-07..2.176e-06`.
- Static guards: `write-env-skip-census.R --check` passed (`2296` sites, `+2` rows for `test-julia-reml-structured-se-bridge.R`); `run-source-tree-tests.R --check` passed.
- `tests/testthat/test-julia-reml-structured-se-bridge.R`: offline `2/0/0/0/1` (`pass/fail/err/warn/skip`), live Julia `1.10.12` `52/0/0/0/0` (`2` offline + `50` live assertions; wrapper `sprintf` threw after testthat finished because `df$error` was omitted from `as.data.frame()` summary columns, zero test failures or skips).

## Consistency audit

This branch adds a companion receipt alongside `#2318`'s existing
`reml-structured-mean-receipt.md` without modifying `#2318`'s original files.

## Tests of the tests

The offline test verifies all 9 formulas construct cleanly. The live test
enforces `|d_logLik| < 1e-6`, `ml_gap > 1`, fixed-effect `max rel SE < 1e-4`,
conditional `fitted()`/`residuals()` parity on `slope` and `crossed`, and the
`phylo_bar` 2-field bootstrap refusal.

## What did not go smoothly

- All 7 structured-term models return population-level `fitted()`/`residuals()`
  from `engine = "julia"` versus conditional values from `engine = "tmb"`
  (differences `0.670..1.083`).
- `DRModels.jl` emits a warning on all 9 REML fits that `confint(method = "profile")`
  profiles the ML likelihood measured from the REML estimate.
- `confint(method = "bootstrap")` on `phylo_bar` fails with a clear message
  that 2-field marginal simulation is unimplemented.

## Team learning and process improvements

Running SE and `fitted()` checks immediately after a REML widening PR catches
population-vs-conditional mismatches and ML-profile warnings before downstream
docs assume full inference parity.

## Design-doc updates

None needed; evidence only.

## pkgdown/documentation updates

None needed; no exported API changed.

## GitHub issue maintenance

Refs #544, #2318. No GitHub write was performed in this local-only job.

## Known limitations and next actions

- Single fixture (`n = 80`); not an interval-coverage claim.
- `(1 + x | id)` still returns empty `sdpars` from `engine = "julia"`.
- Random-effect SD/correlation Wald rows remain `tmb`-only on these REML routes.
