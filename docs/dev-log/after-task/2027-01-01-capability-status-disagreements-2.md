# After-Task Report: Capability-Status Disagreements Round 2 Audit, Ledger Accuracy, and REAL-GAP Specifications (2027-01-01)

## 1. Goal

Resolve all actionable stale ledger prose, broken harness receipts, and under-40-line defects across the 10 remaining `docs/design/capability-status-join.md` status-word disagreements from Job 36, write precise `REAL-GAP` implementation notes (files, functions, tests, rough line-count size) for every >40-line gap, rerun the three dashboard generators (`write-parity-matrix.R`, `write-parity-scoreboard.R`, `write-capability-status-join.R`) and `parity-honesty-gate.R` on a disposable combined preview on Totoro, and respect all scope boundaries (no `parity-scoreboard` citation-input edits, no scorecard actions 9 or 10, no permanent fences).

## 2. Implemented

- Audited all 10 remaining disagreements from `capability-status-join.md`:
  - **6 `DECISION` / skip rows left untouched per brief**:
    1. `REML (Gaussian fixed-effect location-scale)` (`point-fit-recovery` vs `implemented`, Scorecard Action 10).
    2. `AGHQ adaptive-quadrature marginal estimator` (`planned` vs `implemented`, owner ticket `T1`, `inst/extdata/julia-fences.tsv:5`).
    3. `Model comparison suite (LRT/anova/AICc/weights/update)` (`scope-limited` vs `implemented`, Scorecard Action 9 / ticket `T4`, `julia-fences.tsv:8`).
    4. `Heritability/repeatability/ICC accessors` (`point-fit-recovery` vs `implemented`, Scorecard Action 9 / ticket `T3`, `julia-fences.tsv:7`).
    5. `Cross-family bivariate (different families for y1 y2)` (`planned` vs `experimental`, permanent fence `D-179 #3`, `julia-fences.tsv:2`).
    6. `Missing-predictor imputation (mi())` (`implemented` vs `experimental`, permanent fence `D-181 / D-209 section 3`, `julia-fences.tsv:4`).
  - **4 non-`DECISION` `REAL-GAP` rows re-measured live on Totoro (`drmTMB 0.9.0` vs `DRModels.jl` under Julia 1.10.12) and updated in `docs/design/capability-status.md`, `tools/write-parity-matrix.R`, and `tests/testthat/test-parity-matrix.R`**:
    1. `Non-Gaussian phylogenetic random intercept (mean)` (`scope-limited` vs `implemented`): replaced the stale family list in `docs/design/capability-status.md:178-190` that grouped runtime-admitted `beta_binomial` (`R/drmTMB.R:10378`, `mc-0037`) and `tweedie` (`R/drmTMB.R:8801`, `mc-0544`) with the 6 genuinely runtime-rejected families (`student` on `mu`, `skew_normal`, `truncated_nbinom2`, `hurdle_nbinom2`, `zi_poisson`, `zi_nbinom2`), and added `rec("phylo_ng", "cell_id", "phylo_binomial")` and `rec("phylo_ng", "cell_id", "phylo_beta")` citations in `tools/write-parity-matrix.R` against the refreshed 3/3 `PARITY_PASS` `parity-phylo-nongaussian.tsv` receipt (while fixing a 1-line `ZeroOneBeta()` default `se = true` crash on the companion `DRModels.jl` branch).
    2. `Non-Gaussian phylogenetic location-scale (mu + log sigma)` (`scope-limited` vs `implemented`): corrected `tools/write-parity-matrix.R` (`"implemented for nbinom2 only"` was stale because `zero_one_beta` `mc-0593` is also `implemented` at `point_fit_recovery` alongside `nbinom2` `mc-0421` `interval_feasible`, while coupled `mu + sigma` phylo is `mc-0426` `not_implemented`), named `DRModels.jl`'s 2-of-16 coupled family scope (`NegBinomial2`, `Gamma`), and recorded the live 2027-01-01 bridge finding (`drm_bridge` `coef_labels` / `FunctionTerm` error on coupled `nbinom2`/`gamma`/`beta`).
    3. `Bivariate structured random effect on all four axes (q4 PLSM)` (`point-fit-recovery` vs `implemented`): re-confirmed on `drmTMB 0.9.0` (30 tips x 3, seed 42) that ML `phylo` `q4` still hits `false convergence (8)` with non-finite `vcov()`, and cited the exact `cells.tsv` split (`animal` `mc-0137..0140` and `relmat` `mc-0159..0162` at `interval_feasible` vs `phylo` `mc-0093..0096` and `spatial` `mc-0115..0118` at `diagnostic_only`) in `docs/design/capability-status.md` and `tools/write-parity-matrix.R`.
    4. `Missing-response handling (native, per fitted route)` (`implemented` vs `missing`): updated `tools/write-parity-matrix.R` to reflect `DRModels.jl`'s landed `miss_control(response = "include")` routes on bivariate `Gaussian`/`LogNormal`/`Student` and univariate `Gaussian` while preserving the `jsl(...)` listwise-deletion anchor for the 13 univariate non-Gaussian routes (`#49`).
  - Also re-pointed the drifted `R/drmTMB.R:1122-1152` line citation on `REML bivariate phylogenetic location-scale (q4, all axes)` in `docs/design/capability-status.md` to `R/drmTMB.R:2605-2636` (`drm_apply_estimator_spec()`, validated at `R/drmTMB.R:4607-4719`).
- **Precise `REAL-GAP` Implementation Specifications (all 4 exceed the ~40-line TDD threshold)**:
  - **Gap 1: `Non-Gaussian phylogenetic random intercept (mean)` (`scope-limited` vs `implemented`, est. ~380 to 520 lines + simulation campaigns)**:
    - *Files & functions*: In `drmTMB`, `R/drmTMB.R` (`drm_build_student_spec`, `drm_build_skew_normal_spec`, `drm_build_truncated_nbinom2_ls_spec`, `validate_poisson_mu_random_terms`, `validate_nbinom2_mu_random_terms`), `src/drmTMB.cpp` (wire structured `Q` penalty for `skew_normal`, `truncated_nbinom2`, `hurdle_nbinom2`, `zi_poisson`, `zi_nbinom2`, and `student` `mu` `phylo`), `docs/design/01-formula-grammar.md`, `docs/design/03-likelihoods.md`, and `docs/dev-log/dashboard/capability-ledger/cells.tsv` (first reconcile already-landed `mc-0037` `beta_binomial`, `mc-0063` `binomial`, and `mc-0544` `tweedie` via `tools/capability_ledger.py`, then promote the remaining 6 families). In `DRModels.jl`, `src/student_structured.jl`, `src/skewnormal.jl`, `src/negbinomial.jl`, `src/poisson.jl`, and `src/sparse_laplace_glmm.jl` (add `Val` kernels for `student`, `skewnormal`, `truncated_nb2`, `zi`, and `hurdle`).
    - *Tests needed*: Per-family DGP recovery tests (`tests/testthat/test-*-phylo.R` and `DRModels.jl/test/test_*_phylo.jl`) plus same-target cells in `DRModels.jl/tools/parity_phylo_nongaussian.R`. Also note taxonomy asymmetry: `DRModels.jl`'s 5-word ladder has no `scope-limited` word, so status parity requires either all 16 families implemented in `drmTMB` or a maintainer decision adding `scope-limited` to `DRModels.jl`.
  - **Gap 2: `Non-Gaussian phylogenetic location-scale (mu + log sigma)` (`scope-limited` vs `implemented`, est. ~220 to 340 lines in `drmTMB` + C17 recertification)**:
    - *Files & functions*: `R/drmTMB.R` (`validate_count_structured_sigma_term` at `:15780`, `drm_build_nbinom2_ls_spec` at `:8270`, `drm_build_gamma_ls_spec`, and `has_cross_dpar_phylo` marshalling currently gated to Gaussian), `src/drmTMB.cpp` (`has_cross_dpar_phylo` 2x2 Cholesky correlation block at `:1472,:1532` extended to `nbinom2` and `gamma`), `R/julia-bridge.R` (`drm_julia_phylo_coef_labels` at `:5203` to emit `recov` labels for non-Gaussian `phylo_coupled` and `R/julia-family-registry.R:94` where `beta` sets `locscale_phylo = TRUE` without a `DRModels.jl` `Beta` `locscale` kernel), `docs/design/01-formula-grammar.md`, and `docs/design/03-likelihoods.md`.
    - *Tests needed*: `tests/testthat/test-phylo-locscale-nongaussian.R` (parameter recovery + FD Hessian check for `nbinom2` and `gamma` coupled `(1 | p | phylo(species, tree = tree))`), bridge round-trip test `tests/testthat/test-julia-phylo-locscale-nongaussian.R`, and promotion of `mc-0426` / `mc-0256` in `cells.tsv` (note 14 remaining non-Gaussian families would still keep `drmTMB` `scope-limited` unless fenced or implemented across all 16).
  - **Gap 3: `Bivariate structured random effect on all four axes (q4 PLSM)` (`point-fit-recovery` vs `implemented`, est. ~250 to 400 lines + `D-139` profile-CI campaigns)**:
    - *Files & functions*: `R/drmTMB.R` (`drm_build_biv_gaussian_spec` at `:14360`, adding spherical/separation `D * R * D` outer reparameterization or REML-to-ML warm-start conditioning analogous to `DRModels.jl/src/fisherz_q4.jl`) and `src/drmTMB.cpp` (`biv_gaussian` `q4` log-Cholesky block at `:897-940,:7101-7126`), plus `R/profile.R` conditioning for ML `phylo` (`mc-0093..0096`, `mc-0173..0176`) and `spatial` (`mc-0115..0118`) and a new `biv_q4_phylo_ml` row in `inst/extdata/julia-capabilities.tsv`.
    - *Tests needed*: `tests/testthat/test-biv-q4-ml-convergence.R` verifying positive-definite Hessian / finite `vcov()` across seeded 30-to-100-tip trees and `D-139` profile-CI feasibility evidence in `evidence.tsv` to promote `mc-0093..0096` and `mc-0115..0118` from `diagnostic_only` to `interval_feasible` in `cells.tsv`.
  - **Gap 4: `Missing-response handling (native, per fitted route)` (`implemented` vs `missing`, est. ~180 to 260 lines in `DRModels.jl` + `#49` owner unpark)**:
    - *Files & functions*: `DRModels.jl/src/missing_data.jl` (`_univariate_response_policy`, `_mark_included_response_rows`), all 13 univariate non-Gaussian `@drm_entry` family methods (`src/beta.jl`, `src/betabinomial.jl`, `src/binomial.jl`, `src/cumulative.jl`, `src/gamma.jl`, `src/lognormal.jl`, `src/negbinomial.jl`, `src/poisson.jl`, `src/skewnormal.jl`, `src/student.jl`, `src/truncated_poisson.jl`, `src/tweedie.jl`, `src/zeroonebeta.jl`) to accept `missing::Union{Nothing,JointMissingControl} = nothing` and mask unobserved `y` rows in `nobs`/`fitted`/`residuals`/`predict`/`loglik` rather than dropping predictor rows via `_fit_observed_response_rows`, `DRModels.jl/src/bridge.jl` (`_bridge_fit` `response_policy = "include"` forwarding), and `drmTMB/R/julia-bridge.R` (retiring gate `base_missing_response_nongaussian`).
    - *Tests needed*: `DRModels.jl/test/test_missing_response_include_nongaussian.jl` across all 13 families, updating `drmTMB/tests/testthat/test-parity-fenced-boundaries.R:93-105`, and same-target receipts in `DRModels.jl/tools/parity_fixture.R`.

## 3a. Decisions and Rejected Alternatives

- Did not add a `julia-capabilities.tsv` or `julia-fences.tsv` entry for `Non-Gaussian phylogenetic location-scale (mu + log sigma)`: `tests/testthat/test-parity-scoreboard.R:358-361` explicitly locks that scoreboard bridge cell at `"UNCITED"`, and `parity-scoreboard` citation inputs are owned by sibling Job 41 and off-limits in this brief.
- Did not edit `docs/dev-log/dashboard/capability-ledger/cells.tsv` (`mc-0037`, `mc-0063`, `mc-0544`) without an `evidence.tsv` campaign receipt, and even promoting those three leaves 6 rejected non-Gaussian families so the row status in `docs/design/capability-status.md` remains `scope-limited`.
- Branched `antigravity/status-disagreements-2-0101` directly off `antigravity/status-disagreements-0101` (`9e8e88852`, rather than the deleted Totoro preview merge SHA `2da66541e` which bundled a `DO-NOT-PUSH` rehearsal commit `2fd2494a1`) so the branch remains clean and pushable while still verifying the combined preview (`2fd2494a1` + `antigravity/status-disagreements-2-0101`) on Totoro.

## 4. Files Touched

- `docs/design/capability-status.md`
- `tools/write-parity-matrix.R`
- `tests/testthat/test-parity-matrix.R`
- `docs/dev-log/check-log.d/2027-01-01-capability-status-disagreements-2.md`
- `docs/dev-log/after-task/2027-01-01-capability-status-disagreements-2.md`

## 5. Checks Run

- `Rscript --no-init-file tools/write-env-skip-census.R --check` (Mac Studio): `2268 skip call sites` (`0` diff).
- `Rscript --no-init-file tools/run-source-tree-tests.R --check` (Mac Studio): `53 files` in sync.
- `python3 tools/capability_ledger.py --check` (Mac Studio): `OK (31 generated outputs)`.
- `testthat::test_file("tests/testthat/test-parity-matrix.R")` (Totoro, R 4.6.1, `OPENBLAS_NUM_THREADS=1`): verified RED (`5` expected failures, `212` passes) before updating `docs/design/capability-status.md` and `tools/write-parity-matrix.R`, then GREEN at-pin (`234/0`, `0` skips) and offline (`217/0`, `2` at-pin skips), alongside `test-parity-scoreboard.R` (`47/0` at-pin, `32/0` offline), `test-parity-fenced-boundaries.R` (`22/0`), and `test-env-skip-census.R` (`5/0`) (`308/0` total at-pin, `276/0` offline).
- `tools/write-parity-matrix.R`, `tools/write-parity-scoreboard.R`, `tools/write-capability-status-join.R`, and `tools/parity-honesty-gate.R` on the disposable combined preview (`DRModels.jl` pin `f345846a1`) on Totoro: all three generators succeeded (`67` rows, `18 GREEN`, `32 of 67` `RECEIPT`, `0` contradictions, `10` status disagreements); `parity-honesty-gate.R` reported `HONESTY: green=18 fenced=9 owner_decision=4 cited_partial=2 cited_limited=11 uncited=23 defect=0` (`exit 1` from the `22` `drmTMB`-only SD rows plus `Hurdle NB2` worked by sibling Job 41; `0` `DEFECT` overall and `0` `UNCITED` across all `10` disagreement rows).
- `Rscript --no-init-file ~/shinichi-brain/tools/check-after-task.R` and `python3 ~/shinichi-brain/tools/slop_check.py` (Mac Studio): `PASS` (`0` em dashes).

## 6. Tests of the Tests

- Ran the new `test_that("non-Gaussian phylo capability ledger and parity-matrix prose reflect cells.tsv and runtime routes", ...)` block on Totoro before editing `docs/design/capability-status.md` or `tools/write-parity-matrix.R` and verified all 5 prose/citation assertions failed while all 8 `cells.tsv` assertions passed (`[ FAIL 5 | WARN 1 | SKIP 2 | PASS 212 ]`).
- Verified zero `skip*` calls were added so `inst/extdata/env-skip-census.tsv` stayed untouched.

## 7a. Issue Ledger

- Local-only freeze active (Shinichi, 2027-01-01): no GitHub pushes, PRs, or issue comments were performed. Commit messages cite `Refs #544` and `Refs #1113`.

## 8. Consistency Audit

- Verified `git merge-tree --write-tree` between `antigravity/status-disagreements-2-0101` and `2fd2494a1` (`antigravity/dress-rehearsal-drmtmb-0101`) merges cleanly with zero conflicts.
- Checked `docs/design/capability-status.md` and `tools/write-parity-matrix.R` for deprecated spellings (`meta_gaussian`, `tau ~`, `rho ~`, uncontextualised `meta_known_V`) and em dashes: zero violations.

## 9. What Did Not Go Smoothly

- The brief's base SHAs `2da66541e` (`drmTMB`) and `e56d24f44` (`DRModels.jl`) did not exist in any Mac Studio repository reflog because Job 36 created them as ephemeral merge commits on Totoro (`2fd2494a1` + `9e8e88852` and `4e17c12a5` + `39e1eb207`) before deleting its Totoro workspace. Building directly on Job 36's actual local branch tips (`9e8e88852` and `39e1eb207`) and re-creating the disposable combined preview merge on Totoro preserved clean fast-forward branch history without bundling `DO-NOT-PUSH` rehearsal commits.

## 10. Known Residuals

- All 10 remaining disagreements in `docs/design/capability-status-join.md` are accounted for and documented: 6 Shinichi-owned `DECISION` / permanently fenced rows and 4 >40-line `REAL-GAP` / taxonomy rows (`Non-Gaussian phylogenetic random intercept (mean)`, `Non-Gaussian phylogenetic location-scale (mu + log sigma)`, `Bivariate structured random effect on all four axes (q4 PLSM)`, and `Missing-response handling (native, per fitted route)`).
- Committed `docs/design/parity-matrix.md`, `docs/design/parity-scoreboard.md`, and `docs/design/capability-status-join.md` are intentionally left for the final post-wave dashboard re-pin (`56d8054c4` redo) after `DRModels.jl` merges and `inst/extdata/source-pins.json` advances.

## 11. Team Learning

- When a capability row summarizes 16 families from both `cells.tsv` and newer runtime builders (`R/drmTMB.R`), explicitly distinguish runtime-admitted families whose `cells.tsv` entries still lag at `rejected_by_design` (`mc-0037`, `mc-0063`, `mc-0544`) from genuinely runtime-refused families; otherwise downstream parity prose invents false cross-engine gaps (`LogNormal` or `Tweedie` "R-only", `BetaBinomial` "Julia-only") that live fits immediately refute.

## 12. Cross-Product Coverage

- Covered: live two-engine verification, ledger prose accuracy, generator boundary citations, and exact `REAL-GAP` engineering specs for the 4 non-`DECISION` disagreement rows (`Non-Gaussian phylogenetic random intercept (mean)`, `Non-Gaussian phylogenetic location-scale (mu + log sigma)`, `Bivariate structured random effect on all four axes (q4 PLSM)`, and `Missing-response handling (native, per fitted route)`).
- This slice does NOT cover C++/R implementation of coupled non-Gaussian `mu + sigma` phylo (`mc-0426`), ML `q4` `phylo`/`spatial` optimizer reparameterization (`mc-0093..0096`, `mc-0115..0118`), `cells.tsv` promotion of `mc-0037`/`mc-0063`/`mc-0544`, `parity-scoreboard` citation inputs (Job 41), or the 6 Shinichi-owned `DECISION` / permanently fenced capabilities.
