# After task: correlation at the limit, and NA when the sigma limit cannot be checked (2026-12-26)

## 1. Goal
Land #2086 (random-effect correlation above 0.98 reads "boundary") and #2093 (NA with a reason when the sigma limit cannot be checked), as ruled by the maintainer on 25 December.

## 2. Implemented
Both PR heads merged with `--no-ff`. Added the news entry, the help sentence, the design-note row, the "at or close to the limit" label, regenerated help pages and the storage-control repair for #2093.

## 3a. Decisions and Rejected Alternatives
The cut-off is 0.98, the one already used for `rho12`. 0.999 was not used: it would differ from the other rules.

## 4. Files Touched
`R/check.R`, `R/methods.R`, `R/control.R`, `R/heritability.R`, four `man/` pages, `NEWS.md`, `news/residual-sigma-clamp-check.md`, `news/residual-sigma-clamp-slim-share.md`, `vignettes/convergence.Rmd`, `docs/design/278-twin-convergence-status.md`, four test files, the check-log entry and this report.

## 5. Checks Run
See `docs/dev-log/check-log.d/2026-12-26-re-cor-boundary-and-clamp-na.md`.

## 6. Tests of the Tests
The new tests fail on main's R code and pass on this branch.

## 7a. Issue Ledger
#1452 stays open until the branch is merged and checked. The body of PR #2086 names #2083 as fixed, so GitHub will close #2083 by itself when that PR is marked merged, unless the body is edited first. No issue was opened or closed by hand.

## 8. Consistency Audit
`convergence_status()` help, the check message, the vignette table and the design note say the same rule. Wald intervals already used 0.98 for correlation targets. Bootstrap refits with status "boundary" are still kept.

## 9. What Did Not Go Smoothly
An earlier session stopped mid-way; its install of the base library had failed and was redone.

## 10. Known Residuals
`engine = "julia"` fits are not read by the new rule on the R side. DRModels.jl flags the same cut but names the correlation only for its `recov` block. The C17 receipt is stale.

## 11. Team Learning
A repair that returns `NA` when a TMB object is missing must be checked against `keep_tmb_object = FALSE`.

## 12. Cross-Product Coverage
gllvmTMB was not checked.
