## 1. Goal

Prevent unrelated Git metadata from entering a build, correct two help topics
and compare four intervals for a small Gaussian group standard deviation (SD).

## 2. Implemented

`configure` checks the package root for a Git directory or worktree file.
`configure.win` delegates to it. Both preserve the build time and explain
missing Git fields. The help now describes the fixed spatial range and
the label check for a single variance component.

## 3a. Decisions and Rejected Alternatives

I used 39 paired draws per candidate to keep the regression test short.
The calibrated test counts ties, adds one to the count and denominator,
and bounds the decision if a refit fails. It retains each grid decision
because a single pair of endpoints could hide gaps.

## 4. Files Touched

- `configure`
- `configure.win`
- `man/heritability.Rd`
- `man/spatial.Rd`
- `tests/testthat/test-w39-drmtmb-2179-2186-2187-2095.R`
- `docs/dev-log/check-log.d/2026-12-27-w39-provenance-docs-intervals.md`
- `docs/dev-log/after-task/2026-12-27-w39-provenance-docs-intervals.md`
- `vignettes/spatial-models.Rmd`
- `/tmp/codex-w39/logs/lane3_summary.txt` outside the checkout

## 5. Checks Run

`sh -n` passed for both scripts. `tools::checkRd()` passed for both help
pages. I ran `testthat::test_file()` on the new suite (110 expectations)
and five neighbours (89). All 199 passed without warnings or skips.
The neighbours covered heritability, its confidence level, the coordinate
range, the #1562 scale slope and baked provenance. `git diff --check` passed.

## 6. Tests of the Tests

Before the fix both scripts recorded a parent SHA and dirty flag, and both
help tests failed. The fixture checks invalid labels, ties, unresolved
pairs and a constrained fit that beats unrestricted ML. Across nine SDs
the largest absolute difference between TMB and dense negative log
likelihoods was 1.97e-9 against a tolerance of 1e-6. At zero the model
drops the random intercept. At the optimum the likelihood ratio was
below 1e-7.

## 7a. Issue Ledger

Local changes cover #2179, #2186, #2187 and the R fixture for #2095.
No issue status changed. The [check log](../check-log.d/2026-12-27-w39-provenance-docs-intervals.md)
gives the four results.

## 8. Consistency Audit

Searching the help and vignettes for `estimates the range` and
`ignored (and unnecessary)` found the same Julia claim in the spatial
vignette. I corrected that paragraph too. Formula syntax, likelihoods,
package defaults and site navigation stay unchanged.

## 9. What Did Not Go Smoothly

The first Git fixture hid its parent. It now proves Git can see the parent
before checking the build. The first optimizer reported singular convergence.
The final test uses bounded variance optimization and an independent dense
Cholesky fit. The local R installations used different libraries. I loaded
the existing compiled package with Homebrew R from a checkout at the same
commit, with clean R and src trees.

## 10. Known Residuals

The blocked roxygen files can overwrite the Rd edits on regeneration.
Once those files are available, copy the two corrections into their comments
before rebuilding help. I ran the Windows wrapper under POSIX sh on macOS.
I did not run a full package check.

## 11. Team Learning

Memory receipt: The drmTMB project manifest distinguishes boundary warnings
from evidence of coverage. The fixture checks both warnings explicitly.

Golden Set: No memory retrieval change. The negative controls use the issue
reproducers directly.

## 12. Cross-Product Coverage

Covers: R and TMB, a dense Gaussian comparison and the documented Julia
coordinate convention from #2187.

Does NOT cover: Julia or bridge refits, native Windows installation,
coverage or a recommendation to change methods.
