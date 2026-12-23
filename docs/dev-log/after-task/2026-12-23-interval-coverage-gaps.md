# After task: interval coverage gaps (2026-12-23)

## 1. Goal
Find drmTMB interval routes with unmeasured or partial coverage and measure the most important ones.

## 2. Implemented
A pre-registered ADEMP campaign (36 cells, 845,000 rows) for `sigma` intercepts at small n, the `(1 | g)` SD with few groups, and bootstrap with 199 refits. No package code changed.

## 3a. Decisions and Rejected Alternatives
Gaps 4 (`rho12`) and 5 (`meta_V`) deferred. Blocks B and C moved from rorqual to Totoro for speed, after a cross-host check. Three changes were made after the pilot and recorded as amendments; pass bands were not changed.

## 4. Files Touched
`docs/dev-log/2026-12-23-interval-coverage-gaps-campaign-plan.md`, `-results.md`, `simulation-artifacts/2026-12-23-interval-coverage-gaps/` (runner, sbatch scripts, Totoro runner, summariser, table script, summaries), this report, `LOOP/lanes/coverage-gaps/`.

## 5. Checks Run
Completeness: 340 files, full replicate counts, 0 duplicate keys, 0 non-converged, 10 missing bounds. Cross-host: bounds agree to 1.3e-10. Smoke test against the pilot passed. No `devtools::test()` or `check()`: no package code changed. D-43 review of the results: not done.

## 6. Tests of the Tests
The cross-host comparison failed on its first run (old package loaded), which shows it can detect a wrong install. The summariser bug (cells with no grouping factor silently dropped) was found by counting rows.

## 7a. Issue Ledger
No issues opened. Candidates: `REML = TRUE` with `sigma ~ z` gives no `mu` intervals; default Wald `sigma` intervals fail at n <= 50; basic bootstrap bounds explode at 10 groups.

## 8. Consistency Audit
The confint documentation says basic bootstrap coverage is unmeasured; it now is, but no doc was edited (claims wait for D-43).

## 9. What Did Not Go Smoothly
Totoro's `~/.Renviron` overrides `R_LIBS_USER`: the first cross-check ran drmTMB 0.7.0, and a TMB 1.9.27 install went into the shared `~/R/lib` (restored to 1.9.25). Rorqual ran only about 9 tasks at once. My summariser first dropped a whole block.

## 10. Known Residuals
Branch `claude/lane-coverage-gaps` is not pushed and has no PR. The updated `after-phase` and capability ledger are untouched.

## 11. Team Learning
On Totoro set `R_ENVIRON_USER=/dev/null` with `R_LIBS`, and check `find.package()` before trusting a private library.

## 12. Cross-Product Coverage
Not checked in DRModels.jl or gllvmTMB.
