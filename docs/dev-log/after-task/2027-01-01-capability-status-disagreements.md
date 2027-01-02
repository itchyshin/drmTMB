# After-Task Report: Capability-Status Disagreements Audit and Ledger Projection Fixes (2027-01-01)

## 1. Goal

Audit all 13 status-word disagreements in `docs/design/capability-status-join.md` from the rehearsed dashboard preview (`drmTMB` `2fd2494a1` pinned to `DRModels.jl` `4e17c12a5`), trace each side to its authoritative ledger (`cells.tsv`, `evidence.tsv`, `inst/extdata/julia-capabilities.tsv`, `inst/extdata/julia-fences.tsv`, and `DRModels.jl` `docs/dev-log/evidence/parity-*.tsv`), fix stale `docs/design/capability-status.md` projections with TDD tests and explicit bridge `green_override` guards, and verify the disagreement count drop on Totoro without modifying scorecard actions 9 and 10 or permanent fences.

## 2. Implemented

- Classified all 13 status disagreements from `capability-status-join.md` (`45` matched rows):
  - **3 `STALE-LEDGER` status-word fixes in `drmTMB` (`13 -> 10` disagreements):**
    1. `Gaussian phylogenetic random intercept (mean)`: `scope-limited -> implemented`. Both `q1` Gaussian `mu` phylogenetic intercept cells in `cells.tsv` (`mc-0272` ML `inference_ready_with_caveats`, `ev-mc-0272-campaign-rewire`; `mc-0274` REML `interval_feasible`, `ev-mc-0274-arc2-phylo-mu-sd-profile`) are `implemented` and `location_checked = passed`; the earlier `scope-limited` word came from a family-level count that lumped in `mc-0284` (`q2` labelled slope, `rejected_by_design`) and `mc-0324` (`q4` placeholder, `not_implemented`).
    2. `REML with ordinary random effects (Gaussian mean)`: `point-fit-recovery -> implemented`. All four ordinary random-effect Gaussian REML cells (`mc-0265`, `mc-0267`, `mc-0269`, `mc-0271`) were promoted in `cells.tsv` to `evidence_tier = interval_feasible` (`location_checked = passed`), superseding the earlier prose claiming no interval receipt existed.
    3. `REML bivariate phylogenetic location-scale (q4, all axes)`: `scope-limited -> implemented`. All eight `q4` `biv_gaussian` phylogenetic REML location-scale cells across `mu1`, `mu2`, `sigma1`, and `sigma2` (block-diagonal `mc-0212..0215` and dense `mc-0216..0219`) are `implemented` at `evidence_tier = interval_feasible` (`location_checked = passed`), with `R/drmTMB.R:2605-2636` (`drm_apply_estimator_spec()`, bivariate REML validation in `R/drmTMB.R:4607-4792`) marginalising all four fixed-effect axes; the `none` cells (`mc-0220..0222`) are `q6`/`q8`/`q12`.
  - **Updated stale prose details without changing status words on legitimate `REAL-GAP` rows:**
    - `Non-Gaussian phylogenetic random intercept (mean)` (`scope-limited` vs `implemented`): updated the prose family list to move runtime-admitted `binomial` (`parity-phylo-nongaussian.tsv:3`) out of `rejected` and list `cumulative_logit` and `zero_one_beta`.
    - `Bivariate structured random effect on all four axes (q4 PLSM)` (`point-fit-recovery` vs `implemented`): named the ML provider split (`phylo` `mc-0093..0096` and `spatial` `mc-0115..0118` at `diagnostic_only` vs `animal` `mc-0137..0140` and `relmat` `mc-0159..0162` at single-target high-information `interval_feasible`) and updated the snapshot row count from `45` to `67`.
  - **Updated `tools/write-parity-matrix.R` (`Refs #544`):** synchronised `boundary` text and `rs(...)` anchors for the three updated rows, and added explicit `green_override` strings on `Gaussian phylogenetic random intercept (mean)` and `REML bivariate phylogenetic location-scale (q4, all axes)` so neither `covered` TSV row falsely turns `GREEN` while `r_bridge_status` remains `experimental`.
  - **Added TDD ledger-projection tests in `tests/testthat/test-parity-matrix.R`:** verifies all three promoted `capability-status.md` rows against `cells.tsv` alongside three negative controls (`Non-Gaussian phylogenetic random intercept (mean)` via `mc-0037`, `REML (Gaussian fixed-effect location-scale)` via `mc-0261`, and `Bivariate structured random effect on all four axes (q4 PLSM)` via `mc-0093..0096`).

## 3a. Decisions and Rejected Alternatives

- Added `green_override` to `Gaussian phylogenetic random intercept (mean)` and `REML bivariate phylogenetic location-scale (q4, all axes)` rather than allowing `mechanical_green` to promote them to `GREEN`: `native_R` and `native_Julia` are both `implemented` and their `julia-capabilities.tsv` rows have `claim_status = covered`, but both still carry `r_bridge_status = experimental` (`gaussian_phylo_mean` reports raw-branch-length SD on `sdpars$mu` and has an interval-solver failure rate; `biv_q4_phylo_reml` lacks fixed-effect SEs and collapses block-diagonal `q4` labels onto the dense model).
- Left the six `DECISION` rows untouched per Shinichi's scope boundaries: `REML (Gaussian fixed-effect location-scale)` (Scorecard Action 10), `AGHQ adaptive-quadrature marginal estimator` (owner ticket `T1`), `Model comparison suite (LRT/anova/AICc/weights/update)` (Scorecard Action 9, ticket `T4`), `Heritability/repeatability/ICC accessors` (Scorecard Action 9, ticket `T3`), `Cross-family bivariate` (permanent fence `D-179 #3`), and `Missing-predictor imputation (mi())` (permanent fence `D-181 / D-209 section 3`).

## 4. Files Touched

- `docs/design/capability-status.md`
- `tools/write-parity-matrix.R`
- `tests/testthat/test-parity-matrix.R`
- `docs/dev-log/check-log.d/2027-01-01-capability-status-disagreements.md`
- `docs/dev-log/after-task/2027-01-01-capability-status-disagreements.md`

## 5. Checks Run

- `testthat::test_file("tests/testthat/test-parity-matrix.R")` (Totoro, R 4.6.1): RED verified before each of commits R-1, R-2, and R-3; GREEN (`204/0` offline with `2` at-pin skips; `221/0` at-pin with `0` skips on the preview, including `16` offline `rs()` citation-anchor assertions).
- `testthat::test_file("tests/testthat/test-parity-scoreboard.R")`, `test-parity-fenced-boundaries.R`, and `test-env-skip-census.R` (Totoro, R 4.6.1): `47/0`, `22/0`, and `5/0` at-pin (`32/0`, `22/0`, and `5/0` offline).
- `Rscript --no-init-file tools/run-source-tree-tests.R --check` (Mac Studio): `53 files` in sync.
- `Rscript --no-init-file tools/write-env-skip-census.R --check` (Mac Studio): `2268 skip call sites` in sync (`0` diff).
- `python3 tools/capability_ledger.py --check` (Mac Studio): `OK (31 generated outputs)`.
- `Rscript --no-init-file ~/shinichi-brain/tools/check-after-task.R docs/dev-log/after-task/2027-01-01-capability-status-disagreements.md` and `python3 ~/shinichi-brain/tools/slop_check.py` (Mac Studio): `PASS` (`0` em dashes).

## 6. Tests of the Tests

- Each new assertion block in `tests/testthat/test-parity-matrix.R` was executed on Totoro before editing `docs/design/capability-status.md` and failed with the expected mismatch (`"scope-limited"` vs `"implemented"` on R-1 and R-3; `"point-fit-recovery"` vs `"implemented"` on R-2). The initial R-3 RED run also caught a column-name typo (`q4_reml$axis` vs `q4_reml$dpar`), corrected before making R-3 green.
- Included three negative controls asserting that rows with unpromoted or rejected `cells.tsv` members (`mc-0037`, `mc-0261`, `mc-0093..0096`) remain `scope-limited` or `point-fit-recovery`.

## 7a. Issue Ledger

- Local-only freeze active (Shinichi, 2027-01-01): no GitHub issue comments, labels, or PR writes were performed. Commit messages cite `Refs #544` and `Refs #1113`.

## 8. Consistency Audit

- Scanned status-inventory and parity files with `rg -n "Gaussian phylogenetic random intercept \(mean\)|REML with ordinary random effects \(Gaussian mean\)|REML bivariate phylogenetic location-scale \(q4, all axes\)|no single verified claim that a REML correction" docs R tests tools vignettes README.md` and `rg -n "meta_gaussian|tau ~|rho ~|meta_known_V\([^V]" docs/design/capability-status.md tools/write-parity-matrix.R`: zero stale citation anchors or deprecated parameter spellings remain.
- Verified `README.md`, `docs/dev-log/internal-roadmap.md`, `docs/dev-log/known-limitations.md`, `docs/design/01-formula-grammar.md`, `vignettes/formula-grammar.Rmd`, and `_pkgdown.yml` require no changes because no R user-facing syntax, formula grammar, or exported function changed.

## 9. What Did Not Go Smoothly

- Mac Studio's base R installation does not include `pkgload` or `testthat`, so TDD RED/GREEN test cycles were streamed directly to the per-lane Totoro folder (`~/grokbot-lanes/drm-local-36-0101`), where each `test_file()` run completed in ~3 seconds.

## 10. Known Residuals

- Ten status disagreements remain in `capability-status-join.md` by design: four genuine `REAL-GAP` capability differences (`Non-Gaussian phylogenetic random intercept (mean)`, `Non-Gaussian phylogenetic location-scale (mu + log sigma)`, `Bivariate structured random effect on all four axes (q4 PLSM)`, and `Missing-response handling (native, per fitted route)`) and six `DECISION` / fenced rows owned by Shinichi.
- Regenerating the committed `docs/design/parity-matrix.md`, `docs/design/parity-scoreboard.md`, and `docs/design/capability-status-join.md` on `main` belongs to the final post-wave dashboard re-pin (`redo 56d8054c4 last`) so this branch merges with zero conflicts against `antigravity/parity-dashboard-repin-0101`.

## 11. Team Learning

- When promoting a `native_R` row in `docs/design/capability-status.md` whose `julia-capabilities.tsv` counterpart already has `claim_status = covered` and `r_bridge_status = experimental`, always inspect `mechanical_green` in `tools/write-parity-matrix.R` and attach an explicit `green_override` when bridge SEs, scale conventions, or layout fences still hold `r_bridge_status` below `supported`.

## 12. Cross-Product Coverage

- Covered: `docs/design/capability-status.md` native-R status projection and `tools/write-parity-matrix.R` boundary/override wiring for `Gaussian phylogenetic random intercept (mean)` (`mc-0272`, `mc-0274`), `REML with ordinary random effects (Gaussian mean)` (`mc-0265`, `mc-0267`, `mc-0269`, `mc-0271`), and `REML bivariate phylogenetic location-scale (q4, all axes)` (`mc-0212..0219`).
- This slice does NOT cover native ML `q4` phylogenetic/spatial optimizer convergence (`mc-0093..0096`, `mc-0115..0118`), coupled non-Gaussian `mu + sigma` phylogenetic random effects in TMB (`mc-0426`), block-diagonal `q4` REML label marshalling across `engine = "julia"`, `r_bridge_status` promotion in `inst/extdata/julia-capabilities.tsv`, or Shinichi-owned decisions in scorecard actions 9 and 10 and permanent fences (`D-179 #3`, `D-181`).
