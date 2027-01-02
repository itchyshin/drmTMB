# Checking Gaussian convergence without reporting standard errors

## 1. Goal

A researcher who fits the same ordinary Gaussian model twice should see the same early stop when the second fit skips standard errors. On the example in issue #1452 the optimizer returned code zero both times, although another Newton step would move a coefficient by 1.184 standard errors.

## 2. Implemented

For ordinary fixed-effect Gaussian maximum likelihood fits with `se = FALSE`, the fit now checks the final gradient before it discards the TMB object. A finite nonzero gradient needs a fresh Hessian at the last coefficients. The fit stores the size of the step and restores the selected TMB state. The existing warning names the largest gradient component.

## 3a. Decisions and Rejected Alternatives

The threshold remains 0.001 standard errors. A raw gradient would depend on the units. Newton polishing can use curvature at an earlier iterate. The owner accepted the extra cost of checking the final point on this route.

## 4. Files Touched

The changes are in `R/drmTMB.R`, `R/check.R`, `R/control.R`, the help for `drm_control`, `convergence_info` and `convergence_status`, design 278, the news fragment and `test-issue-1452-gradient-warning.R`. The check log names the tests.

## 5. Checks Run

On Totoro, eleven files passed 848 assertions in 42 seconds on one core. The control and response-rescaling files each emitted one warning. The same two warnings appeared on main at `58d51ecda`. The new test compares the fitted coefficients, objective and gradient exactly and checks the saved fit after serialization.

## 6. Tests of the Tests

Five assertions failed on main. The first patch also failed the extra check for a retained missing response. The final guard checks the stored response policy directly. Both examples now pass.

## 7a. Issue Ledger

Keep #1452 open. The early stop now gives a warning and returns `"not_converged"` on the tested route. The remaining cases include how to handle a large gradient at a parameter boundary and what information the Julia bridge sends.

## 8. Consistency Audit

Independent review checked the model restrictions, selected TMB state and help pages. A stationary fit still passes the ordinary convergence check. It still fails `is_converged(fit, include_hessian = TRUE)` when standard errors were skipped.

## 9. What Did Not Go Smoothly

The first guard looked for an `enabled` flag on the missing-response metadata. That field does not exist. A fit with a retained missing response caught the mistake.

## 10. Known Residuals

The new calculation excludes random effects, REML, sparse or aggregated designs, internal rescaling and conditioning, missing-data terms, priors and known sampling covariance. If curvature is unavailable, the step check remains unavailable. On four examples, the cost of a separate curvature calculation ranged from about one millisecond to 0.30 seconds. The largest example had 5,000 rows and 24 parameters.

## 11. Team Learning

Check both the returned status and the saved fit after reloading. A diagnostic that needs a live TMB object can disappear when a user saves a smaller fit.

## 12. Cross-Product Coverage

The native check covers Gaussian fits without standard errors as described above. It does NOT cover the Julia engine, bridge, REML, priors, missing-data models or aggregated fits.
