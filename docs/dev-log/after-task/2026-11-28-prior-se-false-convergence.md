# After-task: prior convergence with skipped standard errors

The prior-table integration now respects skipped `sdreport()` calls for ordinary and experimental MSPL fits. For an active prior, convergence diagnostics calculate the marginal Hessian directly, matching the calculation used by TMB, while the reported standard errors remain skipped. Ordinary fits with skipped uncertainty leave Hessian status unknown rather than treating it as non-positive definite.

The isolated regression failed before the change and passed afterward. The existing prior-convergence contract also passed, including its prior fit with skipped standard errors. The regression compares the mixed-effects prior covariance to the normal `sdreport()` result and verifies that the tracing check detects a standard-error-enabled fit. Full-suite and pull-request checks are tracked separately.
