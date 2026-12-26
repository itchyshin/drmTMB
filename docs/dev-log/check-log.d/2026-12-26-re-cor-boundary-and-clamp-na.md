# 2026-12-26: random-effect correlation at the limit; NA when the sigma limit cannot be checked (refs #2083, #2086, #2093, #1452)

- **Goal:** merge #2086 (cut-off 0.98) and #2093, with the news line, the help sentence and the twin design note that #2086 lacked.
- **Added to the two PRs:** the check label says "at or close to the limit"; `convergence_status()` help; row 2b of `docs/design/278-twin-convergence-status.md`; four help pages regenerated with roxygen2 7.3.2 (only the changed passages taken for `summary.drmTMB.Rd`); and the earlier commit that records the clamp state before the TMB object is dropped. Without that commit, #2093 alone makes `keep_tmb_object = FALSE` fits with a random effect on `sigma` return `NA` even though nothing was wrong.
- **Where:** Totoro, R 4.6.1, single-threaded, no live Julia.
- **Red then green:** the two new test files and `test-check-drm.R` on main's R code gave 17, 8 and 4 failures (and 1 error); with the two PR heads alone, `keep_tmb_object` expectations and the "at or close to the limit" label still failed; on this branch they pass.
- **Tests:** 270 test files that name a changed function, the status or boundary fields, storage control or the q4 diagnostic: 36,735 passes, 0 failures, 0 errors, 154 skips.
- **Docs tests, on the final news and design files:** 99 test files that read docs, news, help or vignettes, with the direct tests: 29,068 passes, 0 failures, 41 skips (these overlap the 270 above).
- **How often (drmTMB, 300 data sets per setting, `y ~ x + (1 + x | g)`, 8 rows per group):** flagged by the new rule: true correlation 0.3, 1 (20 groups) and 0 (60 groups); 0.8, 48 and 4; 0.95, 165 and 119. All flagged fits at 0.8 and 0.95 read "converged" on main.
- **C17 receipt:** `R/methods.R` changes, so the receipt is stale and needs renewing. `R/drmTMB.R` and `src/drmTMB.cpp` are unchanged.
- **Not run:** the whole test suite, `R CMD check`, pkgdown, Windows, macOS.
