# When a finite slope has no Wald interval

## 1. Goal

Carry the existing separation finding through to the interval that a
reader gets from `confint()` or `summary()`.

## 2. Implemented

The native Wald calculation uses a copy of the fitted covariance. For
each mean coefficient flagged by `drm_glm_ray_screen()`, its variance in
that copy is infinite. The same finite-variance check used by the Julia
bridge then yields `NA` limits and `wald_unavailable`. The fit retains
its coefficients and covariance.

## 3a. Decisions and Rejected Alternatives

With `bf(cbind(y, failures) ~ x)`, the grouped test has 72 successes and
72 failures at zero. As the slope diverges, the intercept still has
information \(144(0.5)(0.5) = 36\), so its standard error is \(1/6\).
Dropping every interval on a degenerate fit would lose this estimate.

## 4. Files Touched

`R/wald-separation.R` supplies the check. `R/reader-contracts.R` and
`man/native_reader_contracts.Rd` explain the result. The regression file
is `tests/testthat/test-w77-wald-separation.R`. This report and the
[check log](../check-log.d/2026-12-29-w77-wald-separation.md) record the evidence.

## 5. Checks Run

All 98 focused expectations passed. The results for 10 related files
matched the base byte for byte, including 10 warnings and 7 skips.
The source package built and the reduced `R CMD check` returned `OK`.
It omitted tests, examples, vignettes and the PDF manual. Tests ran
separately. The machine lacked several suggested packages, including
`sf` and `fmesher` for two unrelated help links.

## 6. Tests of the Tests

The base failed 30 native expectations. The tests also check the
Poisson intercept against \(\log(3) \pm z / \sqrt{180}\) and a finite
binomial slope against the log odds ratio divided by 0.001.
That change of units makes the finite slope larger than the separated
slope in the issue.

## 7a. Issue Ledger

[#2286](https://github.com/itchyshin/drmTMB/issues/2286) covers the Wald
defect. [PR #2262](https://github.com/itchyshin/drmTMB/pull/2262) addresses
profile intervals separately. No GitHub state changed.

## 8. Consistency Audit

I searched the help, vignettes, NEWS, README and design notes with
`separat(ion|ed).*Wald|Wald.*separat(ion|ed)|wald_unavailable`.
The reader guide now points to the affected terms in `check_drm()`.
The formula, likelihood, exports and site navigation are unchanged.

## 9. What Did Not Go Smoothly

An initial check after interval construction let a slope through as
`wald_nonfinite` when the requested level rounded the upper probability
to one. The revised check runs before the multiplication. A regression
test uses `1 - .Machine$double.eps / 2` to reach this case.

## 10. Known Residuals

The shared Wald builder lives in a file reserved by other work.
`wald-separation.R` wraps that private builder and must load after
`profile.R`. I checked both source loading and installation. When
`profile.R` is available, the check can move into the builder.

## 11. Team Learning

Pair a separated slope with an estimable intercept. A test with
complete separation alone would accept a fix that removes both
intervals every time.

## 12. Cross-Product Coverage

The live comparisons cover Bernoulli, grouped binomial, Poisson and
NB2 fixed effects. Native tests also cover an interaction, zero weights
and an inconclusive screen. This work does NOT cover profile or bootstrap
intervals, changes to reported standard errors, or a full package test run.
