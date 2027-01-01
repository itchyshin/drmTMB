# 2027-01-01: fix R/drmTMB.R bivariate REML citation in capability-status.md (Job 44)

- **Branch:** `antigravity/status-disagreements-fix-0101` (built on Job 36 tip `9e8e88852`, local only until push go).
- **Fix (Job 43 review verdict on `b3499b5aa`):**
  - Corrected `docs/design/capability-status.md:227` (cited as `:226` in Job 43) and `docs/dev-log/after-task/2027-01-01-capability-status-disagreements.md:13` from `R/drmTMB.R:1122-1152` (which is skew-normal `drm_constant_slant()`) to `R/drmTMB.R:2605-2636` (`drm_apply_estimator_spec()`, marginalising `beta_mu1`/`beta_mu2`/`beta_sigma1`/`beta_sigma2`) with bivariate REML validation in `R/drmTMB.R:4607-4792` (q4 phylo admission at `:4745-4772`, extending Job 43's `:4607-4719` which ended mid-function before `phylo_mu`), and `tests/testthat/test-reml-bivariate.R:281-324`.
  - Preserved exact `441`-line count in `docs/design/capability-status.md` (zero downstream line shift).
- **Verification:**
  - Totoro (`OPENBLAS_NUM_THREADS=1`, 1 core, prebuilt `drmTMB.so`): `tests/testthat/test-parity-matrix.R` -> `180 pass, 0 fail, 0 err, 2 skip` (expected offline skips with `DRM_JL_PATH` unset).
  - Mac Studio local guards: `run-source-tree-tests.R --check` (`53` files), `write-env-skip-census.R --check` (`2268` skip sites), `capability_ledger.py --check` (`31` generated outputs) — all PASS.
