# Check-log shard: `biv_q4_phylo_reml` capability citation refresh (2027-01-02)

- Scope: Replace the stale `R/drmTMB.R:1122-1152` reference inside `biv_q4_phylo_reml` (`R/julia-bridge.R` and regenerated `docs/dev-log/dashboard/julia-capabilities.tsv` / `inst/extdata/julia-capabilities.tsv`) with `drm_apply_estimator_spec()` (`R/drmTMB.R:2589-2698`, `beta_sigma1/2` at `:2689`). Documentation and citation fix only; zero runtime or status changes.
- References: `Refs #544`.
- Checks run on Totoro (`R 4.6.1`, `taskset -c 264-271`, `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `TMB::openmp(1L)`, `drmTMB` `b1fdebcab`):
  1. TDD RED (`origin/main` `b1fdebcab`): `test-julia-biv-q4-citation.R` (`PASS=3 FAIL=4 ERR=0 SKIP=0`).
  2. TDD GREEN (`test-julia-biv-q4-citation.R` + 5 offline ledger/parity suites): `406` passed, `0` failed, `0` errors, `1` warning, `5` expected skips (`DRM_JL_PATH` unset / empty test) in `10 s` (`7/0` + `3/0/0/1` + `166/0` + `180/0/0/1/2` + `32/0/0/2` + `18/0`).
  3. Static guards: `tools/write-julia-capability-comparison.R` (`37` rows across both TSVs), `tools/write-env-skip-census.R --check` (`2288` skip sites), and `tools/run-source-tree-tests.R --check` (`53` files) all exited `0`.
