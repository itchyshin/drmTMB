# Conditional profile tests for the residual SD slope

## 1. Goal

Check the slope in `sigma ~ x` for [#1562](https://github.com/itchyshin/drmTMB/issues/1562). The original interval missed the generating slope of 0.3. Did R and Julia evaluate the same profile?

## 2. Implemented

The internal R function `drm_sigma_slope_calibration()` tests each proposed slope by rotating Gaussian residuals under that hypothesis. It also retries the constrained fit when the group SD approaches zero. The [check log](../check-log.d/2026-12-28-w53-sigma-slope.md) gives the model, example, results and reproduction commands.

## 3a. Decisions and Rejected Alternatives

I kept the ordinary profile interval and package defaults unchanged. A single missed interval cannot determine a correction factor. I chose 199 directions for the balanced example and two for a numerical check at the boundary. The latter can check likelihoods but cannot resolve a 5% tail.

## 4. Files Touched

- `R/sigma-slope-calibration.R`
- `tools/drmjl-parity/sigma-slope.R` and `tools/drmjl-parity/sigma-slope.jl`
- `tests/testthat/test-w53-sigma-slope.R`
- `tests/testthat/fixtures/drmjl-parity/sigma-slope.csv`
- `docs/dev-log/check-log.d/2026-12-28-w53-sigma-slope.md` and this report

## 5. Checks Run

The local install passed. With the installed package, testthat recorded 98 passes in the new file and 224 across `profile-sigma-slope-1562`, `profile-arg-validators`, `profile-interpolation-ties`, `profile-targets-julia` and `parity-jo-gaussian-accessors`. There were no errors, failures or warnings. Two existing live tests skipped because the R session lacked a configured Julia engine. I ran the Julia program separately.

All 806 paired rows agreed on convergence status. The largest absolute difference in the likelihood ratio statistic was 1.93e-11 or less across 800 balanced rows and 3.16e-9 or less across six boundary-example rows. Tail counts matched at all six slopes. The regenerated 18-row reference matched the committed CSV byte for byte.

## 6. Tests of the Tests

The boundary regression failed before the restart. Holding the slope at zero gave two negative log likelihoods, 425.575 and 425.230, for rotations that must give the same value. The restart recovered the lower value. A separate Cholesky calculation profiles out the mean and residual variance on the balanced data. Other tests inject a failed fit and an inconsistent likelihood and check that adjacent grid points remain usable.

## 7a. Issue Ledger

I left #1562 open for coverage work and made no remote changes. PR #2217 addresses group SD comparisons for #2095. The slope test uses a different target.

## 8. Consistency Audit

Fisher reviewed the conditioning argument and Curie checked the tests. The search `1562|sigma.slope|slope.*coverage` covered README, NEWS, the roadmap, known limitations, designs 01 and 03, the formula vignette and pkgdown configuration. The new code uses existing formulas, likelihoods and profile targets. No exports or site entries changed.

## 9. What Did Not Go Smoothly

The default R installation and TMB used different libraries. I linked the temporary build against the local R 4.6.2 framework and verified the installation. Julia warned about singular curvature at zero group variance. The comparison uses the likelihood and records the boundary status.

## 10. Known Residuals

The two simulated tail probabilities nearest 0.05 have binomial intervals spanning that cutoff. Do not infer precise confidence limits from the four grid points. I did not run the full package suite or R CMD check.

## 11. Team Learning

Memory receipt: The drmTMB current-state note identified the pinned source files. The December 27 note on named Gaussian profiles distinguished agreement on the objective from agreement on interpolated limits. That distinction led to checking both likelihoods for each draw.

Golden Set: This task used a repository regression example. It changed no memory retrieval code.

## 12. Cross-Product Coverage

The comparison covers Gaussian maximum likelihood with one group intercept and a residual log SD slope on balanced and unbalanced data. It does NOT cover repeated sampling, the group SD interval, REML, other families, random slopes or transport through JuliaCall.
