# Bivariate lognormal location intercepts

## 1. Goal

Support the matched labelled location intercepts from scorecard row
`bx_biv_lognormal_re`. Assess the Student-t row for a separate first slice.

## 2. Implemented

The native lognormal specification admits the same `(1 | p | group)` term
in `mu1` and `mu2` and shares the Gaussian covariance and random-effect
extraction code. `sigma1`, `sigma2`, and `rho12` remain constant. The Gaussian
likelihood evaluated on the log responses gives the lognormal likelihood
once `-sum(log(y1) + log(y2))` is added. The correction is independent of the
group effects and therefore also holds after integrating them out.

## 3a. Decisions and Rejected Alternatives

The first slice covers one ordinary location-intercept block and maximum
likelihood. A seeded simulation with 80 groups tests recovery. In the
300-pair scorecard fixture, group labels are generated independently of the
responses and both R fits hit a variance boundary. Student-t needs a
separate check of the Laplace approximation against groupwise integration.

## 4. Files Touched

- `R/drmTMB.R`, `R/family.R`, `man/biv_lognormal.Rd`, and `NEWS.md`.
- `tests/testthat/test-biv-lognormal-labelled-intercepts.R`.
- `docs/design/{01-formula-grammar,02-family-registry,03-likelihoods}.md`.
- `docs/dev-log/{internal-roadmap,known-limitations}.md`.
- `vignettes/{distribution-families,formula-grammar}.Rmd`.
- This report and `docs/dev-log/check-log.d/2026-12-05-biv-lognormal-labelled-intercepts.md`.

## 5. Checks Run

The five focused test files passed 1,119 expectations with four existing
Gaussian deprecation warnings, and one existing live Julia engine skip.
The interior fit matched Gaussian fixed effects, random-effect SDs,
correlations, and group effects exactly on this machine. The absolute
Jacobian error was `8.50e-12` with a `1e-8` threshold. Roxygen generated the
family reference page. `pkgdown::check_pkgdown()` passed. Pandoc rendered
the new formula-grammar row with copyable R bar syntax. The separate
package build and check returned zero errors, warnings, and notes using
`--no-tests --no-examples --no-manual --ignore-vignettes`.

## 6. Tests of the Tests

The new regression test hit the original fixed-effect-only refusal before
the code changed. Its negative tests check mismatched intercept labels,
location slopes, and scale-side intercepts. It also checks that the Julia
bridge still refuses the matched block.

## 7a. Issue Ledger

Filed [drmTMB #2031](https://github.com/itchyshin/drmTMB/issues/2031) with
both formulas and the pinned scorecard preparation. The two rows originate
in [DRModels.jl #1689](https://github.com/itchyshin/DRModels.jl/pull/1689).

## 8. Consistency Audit

Searched `rg -ni 'biv_lognormal|bivariate lognormal'` across `README.md`,
`NEWS.md`, `R/family.R`, `_pkgdown.yml`, the formula, registry, and likelihood
design documents, the roadmap and limits, and the family, formula, and Julia
vignettes. The reference page and formula vignette document the same labelled
block. The README and Julia guide describe the fixed-effect bridge route.

## 9. What Did Not Go Smoothly

Roxygen regenerated two unrelated pages. Their generated edits were removed
from this slice. The scorecard draw hit a boundary even when the fit was
expressed directly as a Gaussian model on the log responses.

## 10. Known Residuals

`bx_biv_lognormal_re` still has a Julia refusal and a boundary fit on the
original R fixture. `bx_biv_student_re` still has both refusals. The candidate
has no interval calibration for the newly admitted block.

## 11. Team Learning

Memory receipt: the drmTMB route manifest and preflight guided the source and
ownership checks. Testing the likelihood identity on the scorecard draw and
an interior simulation distinguishes formula admission from group covariance
recovery.

Golden Set: existing numerical gates and scorecard receipts were preserved.

## 12. Cross-Product Coverage

This check covers native maximum-likelihood fits and point estimates for one
matched labelled location-intercept block with complete positive pairs and
constant log-scale residual SDs and correlation. It does NOT cover Julia
parity, Student-t group effects, structured covariance, REML, or interval
calibration.
